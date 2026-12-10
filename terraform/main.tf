variable "cluster_name" {
  description = "Name of the local kind cluster."
  type        = string
  default     = "platform"
}

variable "kind_config" {
  description = "Absolute or repository-relative path to the kind cluster config."
  type        = string
  default     = "../kind-config.yaml"
}

resource "null_resource" "kind_cluster" {
  triggers = {
    cluster_name = var.cluster_name
    config_hash  = filesha256("${path.module}/${var.kind_config}")
  }

  provisioner "local-exec" {
    command = "kind create cluster --name ${var.cluster_name} --config ${path.module}/${var.kind_config}"
  }

  provisioner "local-exec" {
    when       = destroy
    on_failure = fail
    command    = "kind delete cluster --name ${self.triggers.cluster_name}"
  }
}
