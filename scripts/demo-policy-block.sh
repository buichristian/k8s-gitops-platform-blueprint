#!/usr/bin/env bash
set -euo pipefail
if kubectl apply -f tests/policy-violations/bad-pod.yaml; then
  kubectl delete -f tests/policy-violations/bad-pod.yaml --ignore-not-found
  echo "ERROR: policy violation was unexpectedly admitted" >&2
  exit 1
fi
echo "PASS: Kyverno rejected the intentionally non-compliant pod"
