# Terraform interfaces

`terraform/` provisions the local kind cluster using the kind CLI through a
Terraform-managed lifecycle. `make up` remains the recommended full bootstrap
because it additionally builds and loads the demo images and installs Argo CD.

The `cloud/` directory documents the input/output contract for replacing local
kind with managed EKS or AKS modules. Keep workload configuration and promotion
GitOps-based; authenticate CI to cloud with OIDC rather than static credentials.
