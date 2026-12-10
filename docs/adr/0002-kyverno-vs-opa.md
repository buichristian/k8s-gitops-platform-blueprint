# ADR 0002: Kyverno for admission policy

- Status: Accepted
- Decision: Use Kyverno ClusterPolicies in enforce mode.
- Context: The required guardrails are Kubernetes object validation and should
  remain readable as native YAML while supporting CLI fixture tests.
- Consequences: Policies are installed after the Kyverno chart. Extend tests
  alongside policy changes and evaluate exclusions carefully before production.
