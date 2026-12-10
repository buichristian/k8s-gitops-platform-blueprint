# Managed cluster module contract

Implement a provider-specific module that accepts `cluster_name`, `region` (AWS)
or `location` (Azure), Kubernetes version, private networking inputs, and
OIDC-enabled workload identity settings. Return the Kubernetes API endpoint,
CA bundle, and OIDC issuer. Consume the AWS EKS or Azure AKS Terraform module
maintained by your organization; do not copy credentials into Terraform state
or repository variables. The example deployment workflow demonstrates
short-lived GitHub Actions OIDC authentication. This reference intentionally
does not create billable cloud resources.
