resource "kubernetes_namespace" "project3" {
  metadata {
    name = var.namespace_name
  }
}
