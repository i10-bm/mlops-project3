# MLOps Project 3: K8s Cluster Deployment, Terraform, MLflow & Kubeflow

Trains an Iris classifier, registers it in MLflow, and serves it from 3 Kubernetes
pods behind an Nginx load balancer, in the `mlops-project3` namespace on Minikube.

## Workflow
`Terraform -> Minikube -> Jenkins -> MLflow -> Kubernetes (3 replicas) -> Nginx load balancer`

## Project structure
- `terraform/` - creates the Minikube cluster `mlops-project3` and the `mlops-project3` namespace
- `ml_pipeline/train.py` - trains the model and registers `IrisProject3Model` in MLflow
- `ml_pipeline/promote.py` - moves the model Staging -> accuracy check -> Production, then exports it
- `ml_pipeline/pipeline.py` - Kubeflow pipeline: preprocess -> train -> evaluate -> package
- `ml_pipeline/run_pipeline.py` - uploads the pipeline to Kubeflow, creates the experiment and runs it
- `serving/Dockerfile` - MLflow scoring server containing the Production model
- `k8s/` - model Deployment (3 replicas), Services, and the Nginx load balancer
- `k8s/kubeflow/` - Kubeflow Pipelines 2.18.3, trimmed to fit a laptop
- `scripts/ci.sh` - one function per stage; `Jenkinsfile` calls it

## Run it
Needs Python 3.14, Docker, Minikube, kubectl and Terraform, about 6 GB of free memory
and 12 GB of free disk space for the first run.

```bash
scripts/ci.sh setup     # first time only
scripts/ci.sh train     # first time only: train and register the model
scripts/ci.sh promote   # first time only: Staging -> Production
scripts/ci.sh all       # cluster, images, Kubeflow, pipeline, deploy, test
```

## Open the Kubeflow UI
```bash
kubectl --context mlops-project3 port-forward -n kubeflow svc/ml-pipeline-ui 8089:80
```
Then open http://localhost:8089 and look under Experiments -> `iris-project3`.

## Get a prediction
```bash
kubectl --context mlops-project3 port-forward -n mlops-project3 svc/nginx-loadbalancer 8088:80
curl -i -H 'Content-Type: application/json' \
  -d '{"inputs": [[5.1, 3.5, 1.4, 0.2]]}' http://localhost:8088/invocations
```
The `X-Served-By` response header shows which pod answered.

## Notes
- `scripts/ci.sh pipeline_local` runs the pipeline without a Kubeflow server.
- On Minikube the load balancer's external IP stays `<pending>` unless `minikube tunnel` is running.
