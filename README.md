# EKS GitOps Platform

A production-grade personal platform project: Amazon EKS provisioned with Terraform modules, workloads delivered by Argo CD (app-of-apps), a Helm-packaged microservice with progressive delivery, Prometheus/Grafana observability, External Secrets via IRSA, and a CI pipeline that scans every image with Trivy before it can be promoted.

> Personal project, built December 2026. It is designed to production standards (private subnets, IRSA least privilege, network policies, PDBs, HPA, SLO alerts) but runs a single small workload to keep lab cost low. It is not employer production infrastructure.

## Architecture

```
GitHub Actions (CI)                Argo CD (CD, app-of-apps)
  test -> docker build -> Trivy      |- platform-api (Helm, canary via Argo Rollouts)
  -> push ECR (commit SHA tag)       |- kube-prometheus-stack (Prometheus + Grafana)
  -> bump image tag in gitops/       |- external-secrets (AWS Secrets Manager via IRSA)
                                     '- platform-api alerts (PrometheusRule)

Terraform (terraform/envs/dev)
  modules/vpc   2 AZs, public/private subnets, NAT, flow logs
  modules/eks   EKS, managed node group, OIDC provider, add-ons, KMS encryption
  modules/irsa  least-privilege IAM roles bound to Kubernetes service accounts
  ECR repository (scan-on-push, immutable tags, lifecycle policy)
```

## Repository layout

| Path | What it contains |
|---|---|
| `app/` | Sample microservice (Python stdlib only): `/healthz`, `/readyz`, `/metrics` (Prometheus format), structured JSON logs |
| `helm/platform-api/` | Helm chart: Deployment/Rollout, Service, HPA, PDB, NetworkPolicy, ServiceMonitor, optional Ingress + ExternalSecret |
| `gitops/` | Argo CD AppProject + app-of-apps + child Applications |
| `monitoring/` | Grafana dashboard JSON + Prometheus alert rules (SLO burn-rate style) |
| `terraform/` | Reusable modules (`vpc`, `eks`, `irsa`) and `envs/dev` composition with S3 remote state + locking |
| `.github/workflows/ci.yml` | Tests, Terraform fmt/validate, Helm lint/template, manifest schema check, Docker build + Trivy gate |

## Design decisions

- **GitOps over push deploys:** CI never touches the cluster. It publishes an immutable image (commit-SHA tag) and commits the tag bump; Argo CD reconciles. Rollback = `git revert`.
- **IRSA, not node credentials:** the app and External Secrets each get a dedicated IAM role scoped to one service account and specific secret ARNs. Nodes carry no application permissions.
- **Private by default:** worker nodes in private subnets, egress via NAT, Kubernetes NetworkPolicy default-deny with explicit allows, non-root container, read-only root filesystem, dropped capabilities.
- **Progressive delivery:** Argo Rollouts canary (10% -> 50% -> 100%) with Prometheus analysis on error rate; automatic abort + rollback on SLO breach.
- **Supply-chain gate:** Trivy fails CI on fixable HIGH/CRITICAL findings; ECR scan-on-push and immutable tags as defence in depth.
- **Observability first:** RED metrics (rate/errors/duration) exported by the app, ServiceMonitor scraping, Grafana dashboard, multi-window burn-rate alerts.

## Run it locally (no AWS needed)

```bash
make test          # unit tests for the sample service
make run           # run the service on :8080, then curl localhost:8080/healthz
make helm-template # render the chart and eyeball the manifests
make validate      # YAML + Terraform format checks used by CI
```

## Deploy to AWS (dev)

Prerequisites: AWS account, Terraform >= 1.6, kubectl, Helm, Argo CD installed in-cluster.

```bash
cd terraform/envs/dev
cp terraform.tfvars.example terraform.tfvars   # set region, cluster name, image repo
terraform init && terraform plan && terraform apply
aws eks update-kubeconfig --name <cluster_name> --region <region>
kubectl apply -f ../../../gitops/bootstrap/root-app.yaml
```

Argo CD then syncs the platform-api, monitoring and external-secrets applications from this repo.

## Cost note

Dev defaults (1 small managed node, single NAT) keep the lab cheap; production values in `helm/platform-api/values.yaml` comments show what to scale (replicas, multi-AZ node group, ALB ingress, RDS). Destroy with `terraform destroy` when not practising.
