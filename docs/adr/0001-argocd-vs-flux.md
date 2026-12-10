# ADR 0001: Argo CD for GitOps

- Status: Accepted
- Decision: Use Argo CD with an App-of-Apps root.
- Context: This blueprint needs a visible developer-facing deployment status,
  built-in sync health, and a clean separation between platform components and
  workload overlays.
- Consequences: The root and child Applications are explicit repository
  resources. Production installations should scope Projects and repository
  permissions beyond the local demonstration defaults.
