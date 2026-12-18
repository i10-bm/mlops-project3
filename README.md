# MLOps Project 3: K8s Cluster Deployment, Terraform, MLflow & Kubeflow

End-to-end MLOps workflow deployed in an isolated Kubernetes namespace (`mlops-project3`) on Minikube.

## Workflow
`Terraform -> Minikube -> Jenkins -> MLflow -> Kubernetes (3 Replicas + Nginx LoadBalancer)`

## Project Structure
- `terraform/` — Kubernetes namespace provisioning (`providers.tf`, `variables.tf`, `main.tf`)
- `k8s/` — Kubernetes Deployment (ReplicaSet = 3), ClusterIP Service, Nginx LoadBalancer Service, and `kustomization.yaml`
- `ml_pipeline/` — Iris scikit-learn training (`train.py`), MLflow Model Registry (`IrisProject3Model` v1), and Kubeflow pipeline (`pipeline.py` -> `iris_pipeline.yaml`)
- `Jenkinsfile` — CI/CD pipeline stages

## Verification Summary
- **Terraform:** `mlops-project3` namespace created and active (`Terraform v1.9.8`)
- **Kubernetes:** 3/3 pods `Running`, ReplicaSet `3/3`, `nginx-loadbalancer` active
- **ML Pipeline & MLflow:** Accuracy `1.0000`, registered `IrisProject3Model` v1, compiled `iris_pipeline.yaml`
