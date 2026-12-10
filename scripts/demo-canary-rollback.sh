#!/usr/bin/env bash
set -euo pipefail
KUBECTL_CONTEXT="${KUBE_CONTEXT:-kind-platform}"
KUBECTL=(kubectl --context "$KUBECTL_CONTEXT")
APP_IMAGE="${APP_IMAGE:-platform-api:1.0.0}"
FAILURE_IMAGE="${FAILURE_IMAGE:-platform-api:2.0.0}"
"${KUBECTL[@]}" get nodes >/dev/null
"${KUBECTL[@]}" port-forward svc/platform-api-metrics 18000:8000 -n demo >/tmp/platform-api-port-forward.log 2>&1 &
PORT_FORWARD_PID=$!
LOAD_PID=""
ROOT_SELF_HEAL_DISABLED=false
WORKLOAD_SELF_HEAL_DISABLED=false
cleanup() {
  local exit_code=$?
  local cleanup_failed=0
  trap - EXIT
  if [[ -n "$LOAD_PID" ]]; then
    kill "$LOAD_PID" 2>/dev/null || true
    wait "$LOAD_PID" 2>/dev/null || true
  fi
  kill "$PORT_FORWARD_PID" 2>/dev/null || true
  wait "$PORT_FORWARD_PID" 2>/dev/null || true
  if [[ "$WORKLOAD_SELF_HEAL_DISABLED" == true ]]; then
    if "${KUBECTL[@]}" patch rollout platform-api -n demo --type=json \
      -p="[{\"op\":\"replace\",\"path\":\"/spec/template/spec/containers/0/image\",\"value\":\"$APP_IMAGE\"}]"; then
      "${KUBECTL[@]}" wait --for=jsonpath='{.status.phase}'=Healthy rollout/platform-api \
        -n demo --timeout=300s || cleanup_failed=1
    else
      cleanup_failed=1
    fi
    "${KUBECTL[@]}" patch application platform-workloads -n argocd --type=merge \
      -p='{"spec":{"syncPolicy":{"automated":{"selfHeal":true}}}}' >/dev/null || cleanup_failed=1
  fi
  if [[ "$ROOT_SELF_HEAL_DISABLED" == true ]]; then
    "${KUBECTL[@]}" patch application platform-root -n argocd --type=merge \
      -p='{"spec":{"syncPolicy":{"automated":{"selfHeal":true}}}}' >/dev/null || cleanup_failed=1
  fi
  if [[ "$cleanup_failed" == 1 ]]; then
    echo "ERROR: cleanup could not fully restore the healthy rollout and GitOps self-healing." >&2
    [[ "$exit_code" -ne 0 ]] || exit_code=1
  fi
  exit "$exit_code"
}
trap cleanup EXIT
sleep 2
python -c 'import urllib.request; urllib.request.urlopen("http://127.0.0.1:18000/healthz", timeout=5).read()'
"${KUBECTL[@]}" patch application platform-root -n argocd --type=merge \
  -p='{"spec":{"syncPolicy":{"automated":{"selfHeal":false}}}}'
ROOT_SELF_HEAL_DISABLED=true
"${KUBECTL[@]}" patch application platform-workloads -n argocd --type=merge \
  -p='{"spec":{"syncPolicy":{"automated":{"selfHeal":false}}}}'
WORKLOAD_SELF_HEAL_DISABLED=true
"${KUBECTL[@]}" patch rollout platform-api -n demo --type=json \
  -p="[{\"op\":\"replace\",\"path\":\"/spec/template/spec/containers/0/image\",\"value\":\"$FAILURE_IMAGE\"}]"
python -c 'import time, urllib.error, urllib.request
end=time.time()+180
while time.time()<end:
    try:
        urllib.request.urlopen("http://127.0.0.1:18000/work", timeout=2).read()
    except (urllib.error.HTTPError, urllib.error.URLError):
        pass
    time.sleep(0.1)' &
LOAD_PID=$!
"${KUBECTL[@]}" wait --for=jsonpath='{.status.phase}'=Degraded rollout/platform-api -n demo --timeout=300s
kill "$LOAD_PID" 2>/dev/null || true
wait "$LOAD_PID" || true
LOAD_PID=""
"${KUBECTL[@]}" patch rollout platform-api -n demo --type=json \
  -p="[{\"op\":\"replace\",\"path\":\"/spec/template/spec/containers/0/image\",\"value\":\"$APP_IMAGE\"}]"
"${KUBECTL[@]}" wait --for=jsonpath='{.status.phase}'=Healthy rollout/platform-api -n demo --timeout=300s
echo "Inspect the rollout: kubectl describe rollout platform-api -n demo"
echo "The known-good image is restored; GitOps desired state remains unchanged."
