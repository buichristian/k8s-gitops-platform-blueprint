#!/usr/bin/env bash
set -euo pipefail
APP_IMAGE="${APP_IMAGE:-platform-api:1.0.0}"
FAILURE_IMAGE="${FAILURE_IMAGE:-platform-api:2.0.0}"
kubectl port-forward svc/platform-api-metrics 18000:8000 -n demo >/tmp/platform-api-port-forward.log 2>&1 &
PORT_FORWARD_PID=$!
LOAD_PID=""
cleanup() {
  kill "$PORT_FORWARD_PID" 2>/dev/null || true
  if [[ -n "$LOAD_PID" ]]; then kill "$LOAD_PID" 2>/dev/null || true; fi
  kubectl patch application platform-root -n argocd --type=merge \
    -p='{"spec":{"syncPolicy":{"automated":{"selfHeal":true}}}}' >/dev/null 2>&1 || true
}
trap cleanup EXIT
sleep 2
python -c 'import urllib.request; urllib.request.urlopen("http://127.0.0.1:18000/healthz", timeout=5).read()'
kubectl patch application platform-root -n argocd --type=merge \
  -p='{"spec":{"syncPolicy":{"automated":{"selfHeal":false}}}}'
kubectl patch rollout platform-api -n demo --type=json \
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
kubectl wait --for=jsonpath='{.status.phase}'=Degraded rollout/platform-api -n demo --timeout=300s
kill "$LOAD_PID" 2>/dev/null || true
wait "$LOAD_PID" || true
LOAD_PID=""
kubectl patch rollout platform-api -n demo --type=json \
  -p="[{\"op\":\"replace\",\"path\":\"/spec/template/spec/containers/0/image\",\"value\":\"$APP_IMAGE\"}]"
kubectl wait --for=jsonpath='{.status.phase}'=Healthy rollout/platform-api -n demo --timeout=300s
echo "Inspect the rollout: kubectl describe rollout platform-api -n demo"
echo "The known-good image is restored; GitOps desired state remains unchanged."
