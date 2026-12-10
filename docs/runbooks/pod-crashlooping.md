# Runbook: PodCrashLooping

**Alert:** `PodCrashLooping` — a demo namespace container has restarted for five
minutes.

1. Identify the pod: `kubectl -n demo get pods`.
2. Read current and previous logs: `kubectl -n demo logs <pod> --previous`.
3. Inspect the termination reason and events: `kubectl -n demo describe pod <pod>`.
4. Check readiness/liveness/startup probes, image pull status, resource limits,
   and recent Git changes.
5. Revert the triggering GitOps change if recovery is not safe to perform
   forward; Argo CD will reconcile the revert.
