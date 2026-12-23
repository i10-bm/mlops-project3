variable "cluster_name" {
  description = "Minikube profile (and kubeconfig context) for Project 3"
  type        = string
  default     = "mlops-project3"
}

variable "kubernetes_version" {
  description = "Kubernetes version of the cluster"
  type        = string
  default     = "v1.30.0"
}

variable "cluster_cpus" {
  description = "CPUs for the cluster node"
  type        = number
  default     = 3
}

variable "cluster_memory" {
  description = "Memory for the cluster node (Kubeflow Pipelines needs about 2 GB of it)"
  type        = string
  default     = "4608mb"
}

variable "kubeconfig_path" {
  description = "Path to the kubeconfig file"
  type        = string
  default     = "~/.kube/config"
}

variable "namespace_name" {
  description = "Dedicated namespace for Project 3"
  type        = string
  default     = "mlops-project3"
}
