#!/usr/bin/env bash
set -euo pipefail
KUBECTL_CONTEXT="${KUBE_CONTEXT:-kind-platform}"
KUBECTL=(kubectl --context "$KUBECTL_CONTEXT")
"${KUBECTL[@]}" get nodes >/dev/null
if OUTPUT="$("${KUBECTL[@]}" apply -f tests/policy-violations/bad-pod.yaml 2>&1)"; then
  "${KUBECTL[@]}" delete -f tests/policy-violations/bad-pod.yaml --ignore-not-found
  echo "ERROR: policy violation was unexpectedly admitted" >&2
  exit 1
fi
if [[ "$OUTPUT" != *"admission webhook"* ]]; then
  printf '%s\n' "$OUTPUT" >&2
  echo "ERROR: the manifest was rejected for a reason other than a Kyverno policy violation" >&2
  exit 1
fi
printf '%s\n' "$OUTPUT"
echo "PASS: Kyverno rejected the intentionally non-compliant pod"
