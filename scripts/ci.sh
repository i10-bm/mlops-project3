#!/usr/bin/env bash
# One function per Jenkins stage. Usage: scripts/ci.sh <stage>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PY="${PY:-$ROOT/ml_pipeline/venv/bin/python}"
TAG="${IMAGE_TAG:-1.0}"
NS=mlops-project3

setup() {
  [ -x "$PY" ] || python3 -m venv "$ROOT/ml_pipeline/venv"
  "$PY" -m pip install -q -r "$ROOT/ml_pipeline/requirements.txt"
}
terraform_check() {
  cd "$ROOT/terraform"
  terraform fmt -check
  terraform init -backend=false -input=false
  terraform validate
}
train() { cd "$ROOT/ml_pipeline"; "$PY" train.py; }
pipeline() {
  cd "$ROOT/ml_pipeline"
  "$PY" pipeline.py
  "$PY" run_pipeline.py
}
promote() { cd "$ROOT/ml_pipeline"; "$PY" promote.py; }
build() {
  docker build -t "mlops-iris-model:$TAG" "$ROOT/serving"
  # Streamed because `minikube image load` can report success without loading
  docker save --platform linux/amd64 "mlops-iris-model:$TAG" |
    docker exec -i minikube ctr -n k8s.io images import -
  docker exec minikube crictl inspecti -q "docker.io/library/mlops-iris-model:$TAG" >/dev/null
}
deploy() {
  kubectl kustomize "$ROOT/k8s" |
    sed "s#mlops-iris-model:1.0#mlops-iris-model:$TAG#" |
    kubectl apply -f -
  kubectl rollout status deploy/mlops-model-deployment -n $NS --timeout=300s
  kubectl rollout status deploy/nginx-loadbalancer -n $NS --timeout=120s
}
smoke_test() {
  local port url body
  port=$(kubectl get svc nginx-loadbalancer -n $NS -o jsonpath='{.spec.ports[0].nodePort}')
  url="http://$(minikube ip):$port/invocations"
  body='{"inputs": [[5.1,3.5,1.4,0.2],[6.0,2.9,4.5,1.5],[6.9,3.1,5.4,2.1]]}'
  local out
  out=$(curl -fsS -m 20 -H 'Content-Type: application/json' -d "$body" "$url")
  echo "$out"
  [ "$(echo "$out" | tr -d ' ')" = '{"predictions":[0,1,2]}' ] || { echo "Unexpected prediction"; exit 1; }
  # Cluster DNS caches pod IPs for up to 30s, so a new pod may take a moment to appear
  local spread attempt
  for attempt in $(seq 6); do
    spread=$(for _ in $(seq 30); do
      curl -fsS -m 20 -o /dev/null -D - -H 'Content-Type: application/json' -d "$body" "$url" |
        tr -d '\r' | awk 'tolower($1)=="x-served-by:"{print $2}'
    done | sort | uniq -c)
    if [ "$(echo "$spread" | wc -l)" -ge 3 ]; then
      echo "Requests answered per pod (30 sent):"; echo "$spread"
      return
    fi
    sleep 10
  done
  echo "Traffic did not reach all 3 pods:"; echo "$spread"; exit 1
}

case "${1:-}" in
  setup|terraform_check|train|pipeline|promote|build|deploy|smoke_test) "$1" ;;
  *) echo "Usage: $0 {setup|terraform_check|train|pipeline|promote|build|deploy|smoke_test}"; exit 2 ;;
esac
