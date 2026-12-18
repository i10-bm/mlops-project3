variable "kubeconfig_path" {
  description = "Path to kubeconfig file for Minikube"
  type        = string
  default     = "~/.kube/config"
}

variable "namespace_name" {
  description = "Dedicated namespace for Project 3 so previous work is untouched"
  type        = string
  default     = "mlops-project3"
}
