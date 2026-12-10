# k8s-gitops-platform-blueprint

An end-to-end, local-first Internal Developer Platform blueprint: kind,
Terraform, Argo CD App-of-Apps, Kyverno admission controls, Argo Rollouts
progressive delivery, Prometheus/Grafana, and pull-request-only image promotion.
The local cluster uses no cloud account or paid services.

## Architecture

```mermaid
flowchart LR
  PR[Developer pull request] --> CI[Validation, policy tests, Trivy]
  CI --> Git[(GitOps overlays)]
  Git --> Argo[Argo CD]
  Argo --> Kyverno[Kyverno admission]
  Argo --> Rollouts[Argo Rollouts]
  Rollouts --> API[FastAPI stable and canary]
  API --> Prom[Prometheus]
  Prom -->|5xx analysis| Rollouts
  Prom --> Grafana[Golden Signals dashboard]
  CI -->|GitHub OIDC| Cloud[AWS or Azure identity]
```

See [docs/architecture.md](docs/architecture.md) for trust boundaries and the
promotion flow, and [docs/adr/](docs/adr/) for design decisions.

## Local quickstart

### Host prerequisites

- Docker Engine/Desktop with Linux containers and enough memory for three kind
  nodes plus Argo CD, Kyverno, Rollouts, and Prometheus (recommend 8 GB free).
- kind, kubectl, GNU Make, Bash, Python 3.12+, OpenSSL, curl, and Git.
- Helm 3+ for chart inspection and managed-cluster workflows (the local
  bootstrap delegates chart installation to Argo CD).
- A GitHub repository with an `origin` remote. Argo CD must be able to clone
  it: public repositories work without extra setup; private repositories can
  use a fine-grained GitHub token with read-only Contents access. Local Helm
  charts and the pinned Argo CD install manifest are fetched from upstream.
- Terraform 1.6+ for the optional local IaC lifecycle and CI checks.
- Kustomize 5.5+, kubeconform, Kyverno CLI 1.13+, Trivy, and pytest for
  `make test-ci` (CI installs these tools).

On Windows, run from Git Bash/WSL with Docker Desktop Linux containers and GNU
Make installed. Commands and scripts assume a POSIX shell.

1. Make sure `git remote get-url origin` prints the GitHub URL for this
   blueprint. For a private repository, from the repository root provide a
   read-only token and run the bootstrap. In PowerShell:

   ```powershell
   $secureToken = Read-Host "GitHub token (Contents: Read)" -AsSecureString
   $env:ARGOCD_GIT_TOKEN = [System.Net.NetworkCredential]::new("", $secureToken).Password
   try { make up } finally { Remove-Item Env:ARGOCD_GIT_TOKEN }
   ```

   The token is stored only in a Kubernetes Secret in the local cluster, not
   in Git. Public repositories do not need this token.
2. For a public repository, from the repository root run:

   ```sh
   make up
   ```

   This creates one control-plane and two worker nodes, builds and loads both
   local API images, installs Argo CD, and applies the root App-of-Apps.
   Argo CD installs the platform services, including Headlamp, from pinned
   Helm chart versions. The bootstrap derives the root
   Application's Git URL from `origin` without editing tracked files.
   If a previous bootstrap left `argocd-server` in the `default` namespace,
   reset the disposable kind cluster with `make down` before running `make up`
   again.

   If `make up` exits with an error, the cluster is not automatically removed.
   Inspect the remaining pods and the controller's previous crash log with:

   ```sh
   kubectl --context kind-platform get pods -n argocd -o wide
   kubectl --context kind-platform describe pod -n argocd argocd-application-controller-0
   kubectl --context kind-platform logs -n argocd pod/argocd-application-controller-0 --previous --tail=80
   kubectl --context kind-platform get events -n argocd --sort-by=.metadata.creationTimestamp
   ```

   `make down` is only needed when you intentionally want to delete and recreate
   the local cluster.
3. Wait for Argo applications and workload readiness:

   ```sh
   kubectl get applications -n argocd
   kubectl get pods -A
   kubectl get rollouts -n demo
   ```

   [Headlamp](https://headlamp.dev/) provides a read-only cluster UI for nodes,
   namespaces, pods, workloads, events, GitOps resources, and policy reports.
   It is exposed only as a ClusterIP service. Start this in a terminal and keep
   it running:

   ```sh
   make headlamp-ui
   ```

   Open `http://localhost:8081`, select the `platform-local` cluster, then
   generate a short-lived read-only login token in another terminal and paste
   it into Headlamp:

   ```sh
   kubectl --context kind-platform -n headlamp create token headlamp --duration=1h
   ```

   Its RBAC does not allow changing resources or reading Kubernetes Secrets.
   Treat the printed token as a credential; do not share or commit it. Do not
   expose Headlamp through an ingress without configuring user authentication
   first.

   Argo CD shows GitOps sync and application health at `https://localhost:8080`;
   start its local tunnel with `make argocd-ui`. Sign in as `admin`; retrieve
   the initial password locally with:

   ```sh
   kubectl --context kind-platform -n argocd get secret argocd-initial-admin-secret \
     -o jsonpath='{.data.password}' | base64 -d
   ```

   Grafana shows metrics, alerts, and dashboards at `http://localhost:3000`;
   start its local tunnel with `make grafana-ui`.

   The Grafana password is stored in a Kubernetes Secret and is not printed.
   Retrieve it locally with:

   ```sh
   kubectl --context kind-platform -n monitoring get secret grafana-admin \
     -o jsonpath='{.data.admin-password}' | base64 -d
   ```

   Each `make up` run generates a new password. Prometheus is available with
   `kubectl --context kind-platform port-forward -n monitoring svc/observability-kube-prometheus-prometheus 9090:9090`.
   To access the API, use `kubectl port-forward -n demo svc/platform-api 8080:80`
   and query `http://localhost:8080/version`.

4. Run both guardrail and recovery scenarios:

   ```sh
   make demo-policy-block
   make demo-canary-rollback
   ```

   The first command must be rejected by Kyverno. The second swaps in a
   deliberately failing image, drives `/work` traffic while Prometheus measures
   the canary, waits for Argo Rollouts to abort it after the 5xx threshold is
   exceeded, then restores the known-good image. The script temporarily pauses
   root and workload-app self-healing to prevent Argo CD from undoing the
   injected failure before analysis completes; its exit handler restores the
   known-good image and re-enables self-healing.
5. Remove the local cluster and its data:

   ```sh
   make down
   ```

### Terraform lifecycle

`terraform/` uses the kind CLI through a Terraform-managed lifecycle:

```sh
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform apply
terraform -chdir=terraform destroy
```

`make up` is the complete experience; Terraform only creates/deletes the
cluster. For a managed cluster, register the cluster with Argo CD using your
organization's short-lived workload identity, set the root and child
Application destinations to that cluster, and change
`gitops/platform/applications/workloads.yaml` from the local workload path to
the selected `staging` or `prod` overlay. The `terraform/cloud/` contract
documents EKS/AKS module inputs and outputs without creating billable
resources.

### GitHub repository

This blueprint is published at
[`buichristian/k8s-gitops-platform-blueprint`](https://github.com/buichristian/k8s-gitops-platform-blueprint).
The bootstrap reads the Git URL from the local `origin` remote, so forks should
set `origin` to their own repository. Public repositories need no Argo CD Git
credentials; private forks can provide a read-only GitHub token with
`ARGOCD_GIT_TOKEN`.

## Repository map

- `app/`: instrumented FastAPI service, unit tests, non-root image.
- `terraform/`: local kind lifecycle and cloud module interface.
- `gitops/bootstrap/`: Argo CD root Application.
- `gitops/platform/`: pinned platform chart Applications, read-only Headlamp
  access, and Grafana dashboard.
- `gitops/apps/`: Rollout, services, PDB, NetworkPolicy, alerts, and
  `local`/`staging`/`prod` overlays.
- `policies/`: enforced Kyverno policies and CLI test definitions.
- `tests/policy-violations/`: intentionally invalid admission fixture.
- `tests/policy-exemptions/`: fixture for the kind system namespace exemption.
- `.github/workflows/`: PR validation and OIDC GitOps promotion example.
- `docs/runbooks/`: actionable alert response instructions.

## CI and promotion

`pr-validation.yml` formats and validates Terraform, renders all overlays,
checks Kubernetes schemas (CRD schemas are intentionally skipped unless
installed), runs Kyverno policy tests/checks, and scans configuration and the
application image with Trivy.
The image gate fails on HIGH/CRITICAL findings with an available fix; Debian
base-image findings without an upstream fix do not block the build.

`deploy-oidc-example.yml` is a manually dispatched reference. Configure the
AWS/Azure repository variables for a federated GitHub identity and provide an
already published immutable image tag. It opens a staging-overlay pull request;
it never runs `kubectl apply`. Review and merge the PR to let Argo CD reconcile.
For private Git repositories, configure Argo CD repository credentials through
your organization-approved secret manager before enabling automation.

## Security and production adaptation

The demo includes non-root containers, seccomp, dropped capabilities, read-only
root filesystem, resource requests/limits, probes, a PDB, workload network
policy, pinned chart/image versions, and admission checks. ClusterPolicies apply
to workload Pods by default and exclude the platform and Kubernetes system
namespaces, including kind's `local-path-storage` support namespace; review
those exclusions when adding operators. Tighten the default Argo CD
AppProject/repository scope,
externalize Grafana credentials, add image-signature verification, and
configure ingress/storage/networking before production use.

The local Grafana secret is generated at bootstrap and is not committed. The
cloud workflow uses short-lived OIDC identity; it contains no cloud access
keys. The sample chart versions and application version are intentionally
explicit and should be upgraded through reviewed changes.

## License

This project is released under the [MIT License](LICENSE).
