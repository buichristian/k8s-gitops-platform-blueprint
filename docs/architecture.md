# Architecture and operating model

## Planes and trust boundaries

- **Control plane:** kind locally or a managed EKS/AKS control plane; Argo CD
  reconciles Git state. Kyverno admission policies gate Pod creation.
- **Platform services:** Kyverno, Argo Rollouts, Prometheus, Grafana, and
  Headlamp are installed from pinned Helm chart versions through Argo CD
  Applications. Headlamp is local-only by default and authenticates users with
  short-lived Kubernetes tokens constrained by read-only RBAC.
- **Sync ordering:** the root App-of-Apps installs chart-based CRDs first,
  then applies policy and dashboard Applications, and finally the workload
  Application. This prevents custom resources from syncing before their CRDs.
- **Data plane:** the versioned FastAPI service runs as a non-root workload with
  resource bounds, probes, a disruption budget, and a default-restrictive
  workload NetworkPolicy.
- **CI boundary:** pull requests render and validate manifests, run policy
  fixtures, and scan configuration/images. The OIDC example creates a GitOps
  promotion pull request; it never runs `kubectl apply`.

```mermaid
flowchart LR
  Dev[Developer PR] --> CI[CI: fmt, schemas, policies, scans]
  CI -->|merge| Git[(Git: overlays)]
  Git --> Argo[Argo CD App-of-Apps]
  Argo --> Policy[Kyverno admission]
  Argo --> Rollouts[Argo Rollouts]
  Argo --> Headlamp[Headlamp cluster UI]
  Headlamp -->|short-lived read-only token| KubeAPI[Kubernetes API]
  Rollouts --> API[Stable + canary API]
  API --> Prom[Prometheus]
  Prom -->|error-rate analysis| Rollouts
  Prom --> Grafana[Grafana / alerts / runbooks]
  Cloud[GitHub Actions OIDC] -->|short-lived identity| CI
```

## Promotion and recovery

Build an immutable application image and open a PR updating the staging
Kustomize image tag. After review and merge, Argo CD applies the desired state.
Argo Rollouts shifts traffic in controlled increments and queries Prometheus for
the 5xx ratio. A failed analysis aborts the rollout and retains the stable
ReplicaSet. Promote staging to production by a reviewed production-overlay PR.
Do not grant CI direct workload-cluster mutation permissions.

The local demo loads two image variants into kind. The second version returns
simulated 5xx responses from `/work`; the demo generates traffic while the
analysis runs so rollback is observable without a cloud load balancer.
