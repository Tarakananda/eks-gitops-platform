terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
    tls = { source = "hashicorp/tls", version = "~> 4.0" }
  }
  # S3 remote state with DynamoDB locking (create bucket/table once, out of band).
  backend "s3" {
    bucket         = "REPLACE-terraform-state"
    key            = "eks-gitops-platform/dev/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "REPLACE-terraform-locks"
    encrypt        = true
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "eks-gitops-platform", Environment = "dev", ManagedBy = "terraform" }
  }
}

variable "region" {
  type    = string
  default = "ap-south-1"
}
variable "cluster_name" {
  type    = string
  default = "platform-dev"
}
variable "azs" {
  type    = list(string)
  default = ["ap-south-1a", "ap-south-1b"]
}

module "vpc" {
  source       = "../../modules/vpc"
  name         = "platform-dev"
  azs          = var.azs
  cluster_name = var.cluster_name
  single_nat   = true # dev cost control; set false for HA egress
}

module "eks" {
  source       = "../../modules/eks"
  cluster_name = var.cluster_name
  vpc_id       = module.vpc.vpc_id
  subnet_ids   = module.vpc.private_subnet_ids
  node_desired = 2
}

resource "aws_ecr_repository" "platform_api" {
  name                 = "platform-api"
  image_tag_mutability = "IMMUTABLE"
  image_scanning_configuration { scan_on_push = true }
  encryption_configuration { encryption_type = "AES256" }
}
resource "aws_ecr_lifecycle_policy" "platform_api" {
  repository = aws_ecr_repository.platform_api.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 20 images"
      selection    = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = 20 }
      action       = { type = "expire" }
    }]
  })
}

# App secret + IRSA role scoped to exactly that secret.
resource "aws_secretsmanager_secret" "platform_api" {
  name = "platform-api/dev"
}
module "irsa_external_secrets" {
  source            = "../../modules/irsa"
  role_name         = "platform-dev-external-secrets"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer       = module.eks.oidc_issuer
  namespace         = "external-secrets"
  service_account   = "external-secrets"
  policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource = aws_secretsmanager_secret.platform_api.arn
    }]
  })
}

output "cluster_name" { value = module.eks.cluster_name }
output "ecr_repository_url" { value = aws_ecr_repository.platform_api.repository_url }
output "external_secrets_role_arn" { value = module.irsa_external_secrets.role_arn }
