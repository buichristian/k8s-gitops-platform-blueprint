# ADR 0003: kind for local parity

- Status: Accepted
- Decision: Use a three-node kind cluster for the reproducible local path and
  preserve environment overlays for managed clusters.
- Context: Developers need an inexpensive and repeatable workflow that exercises
  admission, reconciliation, and rollout behavior without cloud accounts.
- Consequences: kind does not reproduce managed load balancers, storage classes,
  cloud identity, or provider-specific networking. Those integration points
  belong to the documented EKS/AKS Terraform module contract.
