# MLOps Project 3: K8s Cluster Deployment, Terraform, MLflow & Kubeflow

Trains an Iris classifier, registers it in MLflow, and serves it from 3 Kubernetes
pods behind an Nginx load balancer, in the `mlops-project3` namespace on Minikube.

## Workflow
`Terraform -> Minikube -> Jenkins -> MLflow -> Kubernetes (3 replicas) -> Nginx load balancer`

## Project structure
- `terraform/` - creates the `mlops-project3` namespace on the Minikube cluster
- `ml_pipeline/train.py` - trains the model and registers `IrisProject3Model` in MLflow
- `ml_pipeline/promote.py` - moves the model Staging -> accuracy check -> Production, then exports it
- `ml_pipeline/pipeline.py` - Kubeflow pipeline: preprocess -> train -> evaluate -> package
- `ml_pipeline/run_pipeline.py` - executes that pipeline with the Kubeflow local runner
- `serving/Dockerfile` - MLflow scoring server containing the Production model
- `k8s/` - model Deployment (3 replicas), Services, and the Nginx load balancer
- `scripts/ci.sh` - one function per Jenkins stage; `Jenkinsfile` calls it

## Run it
Needs Python 3.14, Docker, Minikube, kubectl and Terraform.

```bash
minikube start
(cd terraform && terraform init && terraform apply)
scripts/ci.sh setup
scripts/ci.sh train
scripts/ci.sh pipeline
scripts/ci.sh promote
scripts/ci.sh build
scripts/ci.sh deploy
scripts/ci.sh smoke_test
```

## Get a prediction
```bash
kubectl port-forward -n mlops-project3 svc/nginx-loadbalancer 8088:80
curl -i -H 'Content-Type: application/json' \
  -d '{"inputs": [[5.1, 3.5, 1.4, 0.2]]}' http://localhost:8088/invocations
```
The `X-Served-By` response header shows which pod answered.

## Notes
- The pipeline runs with the Kubeflow **local runner**. To run it on a Kubeflow server,
  upload `ml_pipeline/iris_pipeline.yaml` there.
- On Minikube the load balancer's external IP stays `<pending>` unless `minikube tunnel` is running.
