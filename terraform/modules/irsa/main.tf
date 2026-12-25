# Least-privilege IAM role for one Kubernetes service account (IRSA).
variable "role_name" { type = string }
variable "oidc_provider_arn" { type = string }
variable "oidc_issuer" { type = string } # https://oidc.eks.<region>.amazonaws.com/id/<id>
variable "namespace" { type = string }
variable "service_account" { type = string }
variable "policy_json" { type = string }

locals {
  issuer_host = replace(var.oidc_issuer, "https://", "")
}

resource "aws_iam_role" "this" {
  name = var.role_name
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = var.oidc_provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${local.issuer_host}:sub" = "system:serviceaccount:${var.namespace}:${var.service_account}"
          "${local.issuer_host}:aud" = "sts.amazonaws.com"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "this" {
  name   = "${var.role_name}-policy"
  role   = aws_iam_role.this.id
  policy = var.policy_json
}

output "role_arn" { value = aws_iam_role.this.arn }
