#!/usr/bin/env bash
# One function per Jenkins stage. Usage: scripts/ci.sh <stage>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TAG="${IMAGE_TAG:-1.0}"
CLUSTER=mlops-project3
NS=mlops-project3
KFP_PORT="${KFP_PORT:-18888}"
export PYTHONUNBUFFERED=1 PYTHONWARNINGS=ignore
# Jenkins workspaces reuse the virtualenv, Terraform providers and MLflow registry of
# the main checkout, so every build registers a new version of the same model.
MAIN=~/mlops-project-3
PY="${PY:-$ROOT/ml_pipeline/venv/bin/python}"
if [ "$ROOT" != "$MAIN" ] && [ -x "$MAIN/ml_pipeline/venv/bin/python" ]; then
  PY="$MAIN/ml_pipeline/venv/bin/python"
  export MLFLOW_TRACKING_URI="${MLFLOW_TRACKING_URI:-sqlite:///$MAIN/ml_pipeline/mlflow.db}"
  if [ -d "$MAIN/terraform/.terraform" ]; then export TF_DATA_DIR="$MAIN/terraform/.terraform"; fi
fi

k() { kubectl --context "$CLUSTER" "$@"; }

setup() {
  [ -x "$PY" ] || python3 -m venv "$ROOT/ml_pipeline/venv"
  "$PY" -m pip install -q -r "$ROOT/ml_pipeline/requirements.txt"
}
# Start the cluster if it already exists but is stopped (for example after a reboot)
start_cluster() {
  if ! minikube status -p "$CLUSTER" >/dev/null 2>&1; then
    minikube start -p "$CLUSTER"
  fi
  k wait --for=condition=Ready node --all --timeout=120s
}
# After the first download, keep the providers in Terraform's local plugin folder,
# so later runs work without internet
tf_init() {
  terraform init -input=false "$@"
  local downloaded="${TF_DATA_DIR:-.terraform}/providers" mirror=~/.terraform.d/plugins
  if [ ! -d "$mirror" ] && [ -d "$downloaded" ]; then
    mkdir -p "$mirror"
    cp -rlL "$downloaded/." "$mirror/"
  fi
}
# Create the cluster and namespace with Terraform (does nothing if they exist)
cluster() {
  if minikube profile list -o json 2>/dev/null | grep -q "\"Name\":\"$CLUSTER\""; then start_cluster; fi
  cd "$ROOT/terraform"
  tf_init
  # The cluster has to exist before the kubernetes provider can connect to it
  terraform apply -input=false -auto-approve -target=minikube_cluster.project3
  terraform apply -input=false -auto-approve
}
terraform_check() {
  cd "$ROOT/terraform"
  terraform fmt -check
  tf_init -backend=false
  terraform validate
}
kubeflow() {
  k apply --server-side -f "$ROOT/k8s/kubeflow/crds.yaml" >/dev/null
  k wait --for condition=established --timeout=60s crd/workflows.argoproj.io crd/applications.app.k8s.io
  k apply --server-side -k "$ROOT/k8s/kubeflow" >/dev/null
  k wait --for=condition=Available deploy --all -n kubeflow --timeout=600s
}
train() { cd "$ROOT/ml_pipeline"; "$PY" train.py; }
pipeline() {
  cd "$ROOT/ml_pipeline"
  "$PY" pipeline.py
  # Not k(): killing a backgrounded function would leave kubectl running
  kubectl --context "$CLUSTER" port-forward -n kubeflow svc/ml-pipeline "$KFP_PORT:8888" >/dev/null &
  local forward=$!
  trap "kill $forward 2>/dev/null || true" EXIT
  curl -fsS -o /dev/null --retry 30 --retry-delay 2 --retry-all-errors "http://localhost:$KFP_PORT/apis/v2beta1/healthz" 2>/dev/null ||
    { echo "The Kubeflow API did not answer"; exit 1; }
  KFP_HOST="http://localhost:$KFP_PORT" "$PY" run_pipeline.py
}
pipeline_local() {
  cd "$ROOT/ml_pipeline"
  "$PY" pipeline.py
  "$PY" run_pipeline.py --local
}
promote() { cd "$ROOT/ml_pipeline"; "$PY" promote.py; }
# Image loads fill Linux's file cache. Under WSL, Windows then enlarges its page file, which
# can fill C:. Hand the cache back, and stop early if C: is nearly full.
free_cache() {
  docker exec "$CLUSTER" sh -c 'sync; echo 3 > /proc/sys/vm/drop_caches' || true
}
check_space() {
  [ -d /mnt/c/Windows ] || return 0
  local free
  free=$(df -m /mnt/c | awk 'END{print $4}')
  if [ "$free" -lt 1500 ]; then
    echo "Only $free MB free on C:. Free at least 1500 MB, then run this again."
    exit 1
  fi
}
# Copy an image into the cluster, unless this exact build is already there
load_image() {
  local id marker
  id=$(docker image inspect -f '{{.Id}}' "$1")
  marker="/var/lib/project3-images/${1//:/_}"
  if [ "$(docker exec "$CLUSTER" cat "$marker" 2>/dev/null)" = "$id" ] &&
    docker exec "$CLUSTER" crictl inspecti -q "docker.io/library/$1" >/dev/null 2>&1; then
    echo "$1 is already in the cluster"
    return
  fi
  docker save --platform linux/amd64 "$1" | docker exec -i "$CLUSTER" ctr -n k8s.io images import - >/dev/null
  docker exec "$CLUSTER" crictl inspecti -q "docker.io/library/$1" >/dev/null
  free_cache
  docker exec "$CLUSTER" sh -c "mkdir -p /var/lib/project3-images && echo $id > $marker"
  echo "$1 loaded into the cluster"
}
build() {
  free_cache
  check_space
  # Same file permissions everywhere (a Windows Jenkins workspace shows 777), otherwise
  # Docker ignores its cache and installs 900 MB of packages again for every build
  local context
  context=$(mktemp -d)
  cp -r "$ROOT/serving/." "$context/"
  find "$context" -type d -exec chmod 755 {} +
  find "$context" -type f -exec chmod 644 {} +
  docker build -q --target runtime -t mlops-iris-runtime:1.0 "$context"
  docker build -q -t "mlops-iris-model:$TAG" "$context"
  rm -r "$context"
  docker build -q -t mlops-iris-pipeline:1.0 "$ROOT/ml_pipeline"
  load_image "mlops-iris-model:$TAG"
  load_image mlops-iris-pipeline:1.0
}
deploy() {
  k kustomize "$ROOT/k8s" |
    sed "s#mlops-iris-model:1.0#mlops-iris-model:$TAG#" |
    k apply -f -
  k rollout status deploy/mlops-model-deployment -n $NS --timeout=300s
  k rollout status deploy/nginx-loadbalancer -n $NS --timeout=120s
  k get pods,svc -n $NS -o wide
}
smoke_test() {
  local url body out expected spread attempt
  url="http://$(minikube ip -p "$CLUSTER"):$(k get svc nginx-loadbalancer -n $NS -o jsonpath='{.spec.ports[0].nodePort}')/invocations"
  body='{"inputs": [[5.1,3.5,1.4,0.2],[6.0,2.9,4.5,1.5],[6.9,3.1,5.4,2.1]]}'
  # Addresses of the current pods. Just after a rollout the replaced pods still answer
  # for up to 40s, so wait until only the current ones do.
  expected=$(k get pods -n $NS -l app=mlops-model -o go-template='{{range .items}}{{if not .metadata.deletionTimestamp}}{{.status.podIP}}:8080{{"\n"}}{{end}}{{end}}' | sort)
  [ "$(echo "$expected" | wc -l)" -ge 3 ] || { echo "Fewer than 3 model pods"; exit 1; }
  for attempt in $(seq 8); do
    spread=$(for _ in $(seq 30); do
      curl -fsS -m 20 -o /dev/null -D - -H 'Content-Type: application/json' -d "$body" "$url" |
        tr -d '\r' | awk 'tolower($1)=="x-served-by:"{print $2}'
    done | sort | uniq -c)
    if [ "$(echo "$spread" | awk '{print $2}')" = "$expected" ]; then
      out=$(curl -fsS -m 20 -H 'Content-Type: application/json' -d "$body" "$url")
      echo "$out"
      [ "$(echo "$out" | tr -d ' ')" = '{"predictions":[0,1,2]}' ] || { echo "Unexpected prediction"; exit 1; }
      echo "Requests answered per pod (30 sent):"; echo "$spread"
      return
    fi
    sleep 8
  done
  echo "Traffic did not settle on the current pods:"; echo "$spread"; exit 1
}

all() {
  for stage in cluster promote build kubeflow pipeline deploy smoke_test; do
    echo; echo "=== $stage ==="
    "$ROOT/scripts/ci.sh" "$stage"
  done
  echo; echo "ALL STEPS PASSED"
}
# Open the web pages. This also keeps Ubuntu awake: WSL stops it when nothing is running.
page_up() { curl -fsS -m 5 -o /dev/null "http://localhost:$1" 2>/dev/null; }
open_pages() {
  trap 'kill $(jobs -p) 2>/dev/null || true' EXIT
  # Pages that another window already keeps open are reused
  if ! page_up 8089; then
    kubectl --context "$CLUSTER" port-forward -n kubeflow svc/ml-pipeline-ui 8089:80 >/dev/null &
  fi
  if ! page_up 8088/ping; then
    kubectl --context "$CLUSTER" port-forward -n $NS svc/nginx-loadbalancer 8088:80 >/dev/null &
  fi
  cd "$ROOT/ml_pipeline"
  # MLflow 3 also starts about 1.8 GB of background job workers, which are not used here
  if ! page_up 5003; then
    MLFLOW_SERVER_ENABLE_JOB_EXECUTION=false "$PY" -m mlflow ui --backend-store-uri "${MLFLOW_TRACKING_URI:-sqlite:///mlflow.db}" --port 5003 --workers 1 >/dev/null 2>&1 &
  fi
  curl -fsS -o /dev/null --retry 40 --retry-delay 2 --retry-all-errors http://localhost:8089 2>/dev/null
  curl -fsS -o /dev/null --retry 40 --retry-delay 2 --retry-all-errors http://localhost:5003 2>/dev/null
  echo
  echo "Kubeflow:    http://localhost:8089"
  echo "MLflow:      http://localhost:5003"
  echo "Model (Nginx load balancer): http://localhost:8088/ping"
  echo "Keep this window open. Press Ctrl+C when you are finished."
  wait
}
demo() { all; open_pages; }

case "${1:-}" in
  setup|cluster|start_cluster|terraform_check|train|promote|build|kubeflow|pipeline|pipeline_local|deploy|smoke_test|all|open_pages|demo) "$1" ;;
  *) echo "Usage: $0 {demo|all|open_pages|setup|cluster|start_cluster|terraform_check|train|promote|build|kubeflow|pipeline|pipeline_local|deploy|smoke_test}"; exit 2 ;;
esac
