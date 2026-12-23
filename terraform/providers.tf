terraform {
  required_providers {
    minikube = {
      source  = "scott-the-programmer/minikube"
      version = "~> 0.8.1"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
  }
}

provider "minikube" {}

# Minikube writes a kubeconfig context with the same name as the cluster
provider "kubernetes" {
  config_path    = var.kubeconfig_path
  config_context = var.cluster_name
}
