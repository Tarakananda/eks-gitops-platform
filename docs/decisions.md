# Architecture decision records (short form)

## ADR-1: GitOps (Argo CD app-of-apps) instead of CI-applied kubectl
CI builds/scans/pushes and commits a tag bump; Argo CD reconciles cluster to Git.
Why: auditable desired state, self-healing drift correction, rollback by revert,
CI needs no cluster credentials. Trade-off: eventual consistency, extra moving part.

## ADR-2: IRSA per workload instead of node IAM role
Each service account maps to one IAM role with resource-scoped policy.
Why: blast radius of a compromised pod is one secret, not the node's permissions.
Trade-off: more roles to manage; mitigated by the reusable `modules/irsa`.

## ADR-3: Canary with metric analysis instead of rolling update only
Argo Rollouts steps 10/50/100 with Prometheus success-rate analysis >= 99%.
Why: bad releases abort automatically before full exposure. Trade-off: needs
traffic/metrics maturity; rolling update remains the chart default.

## ADR-4: Immutable SHA tags + Trivy gate in CI
No `latest` in deployed manifests; fixable HIGH/CRITICAL findings fail the build.
Why: reproducible deploys, known-vulnerable images never reach ECR.
Trade-off: base-image CVEs can block releases until the base is bumped — intended.

## ADR-5: Single NAT in dev, NAT-per-AZ in prod
Dev optimises cost; the module flag flips to HA egress without code change.
