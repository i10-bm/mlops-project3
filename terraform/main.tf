# Kubernetes cluster (control plane and worker on one Minikube node)
resource "minikube_cluster" "project3" {
  cluster_name       = var.cluster_name
  driver             = "docker"
  container_runtime  = "containerd"
  kubernetes_version = var.kubernetes_version
  cpus               = var.cluster_cpus
  memory             = var.cluster_memory
  addons             = ["default-storageclass", "storage-provisioner"]

  # Never let a config change silently delete the cluster
  lifecycle {
    prevent_destroy = true
    # Restarting Minikube rewrites details such as the base image name, which would
    # otherwise make Terraform replace the cluster
    ignore_changes = all
  }
}

resource "kubernetes_namespace" "project3" {
  metadata {
    name = var.namespace_name
  }
  depends_on = [minikube_cluster.project3]
}
