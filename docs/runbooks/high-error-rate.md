# Runbook: HighErrorRate

**Alert:** `HighErrorRate` — 5xx responses exceed 5% for two minutes.

1. Inspect service and rollout: `kubectl -n demo get pods,svc,rollouts`.
2. Compare stable/canary versions and requests: `kubectl describe rollout platform-api -n demo`.
3. If the canary is responsible, Argo Rollouts should abort after failed
   analysis. Confirm the stable service has ready endpoints.
4. Check Grafana request/error panels and Prometheus `app_http_requests_total`.
5. For an unexpected stable-version regression, revert the Git image promotion
   commit and allow Argo CD to reconcile.

Escalate if the error rate persists after the stable ReplicaSet is healthy.
