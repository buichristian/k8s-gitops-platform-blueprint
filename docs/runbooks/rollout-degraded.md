# Runbook: RolloutDegraded

**Alert:** `RolloutDegraded` — Argo Rollouts reports a degraded rollout.

1. Inspect details: `kubectl describe rollout platform-api -n demo`.
2. Review analysis history: `kubectl get analysisruns -n demo`.
3. Verify Prometheus targets and the `http-5xx-ratio` query. Distinguish an
   application failure from missing metrics or a broken analysis provider.
4. Confirm the stable ReplicaSet remains available and inspect pod events/logs.
5. Revert the image promotion in Git; do not force-promote a failed canary.
