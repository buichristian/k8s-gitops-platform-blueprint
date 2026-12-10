#!/usr/bin/env bash
set -euo pipefail
python -m pip install -q -r app/requirements.txt pytest httpx
(cd app && python -m pytest -q)
kustomize build . >/dev/null
for overlay in local staging prod; do
  rendered="$(mktemp)"
  trap 'rm -f "$rendered"' EXIT
  { kustomize build "gitops/apps/overlays/$overlay"; cat tests/policy-compliant/valid-pod.yaml; } > "$rendered"
  kubeconform -strict -ignore-missing-schemas -summary "$rendered"
  for policy in policies/require-*.yaml; do
    kyverno apply "$policy" --resource "$rendered"
  done
  rm "$rendered"
done
for policy in policies/require-*.yaml; do
  kyverno apply "$policy" --resource tests/policy-exemptions/local-path-pod.yaml
done
kyverno test policies/tests
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false -input=false
terraform -chdir=terraform validate
trivy config --skip-dirs tests/policy-violations,tests/policy-compliant,tests/policy-exemptions --severity HIGH,CRITICAL .
docker build --build-arg APP_VERSION=1.0.0 -t platform-api:ci app
trivy image --severity HIGH,CRITICAL --exit-code 1 platform-api:ci
