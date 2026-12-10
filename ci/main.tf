data "aws_caller_identity" "current" {}

locals {
  account_id  = data.aws_caller_identity.current.account_id
  services    = ["patients", "appointments", "billing"]
  github_repo = "michaelgetiye1996-sketch/healthcare-gitops-eks"
}

# ---------- ECR (long-lived: images survive the daily infra destroy) ----------
resource "aws_ecr_repository" "svc" {
  for_each             = toset(local.services)
  name                 = each.key
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true
  image_scanning_configuration {
    scan_on_push = true
  }
}

# ---------- Amazon Inspector: enhanced (continuous) vulnerability scanning for ECR ----------
resource "aws_inspector2_enabler" "ecr" {
  account_ids    = [local.account_id]
  resource_types = ["ECR"]
}

# ---------- GitHub <-> AWS link (must be approved once in the console) ----------
resource "aws_codestarconnections_connection" "github" {
  name          = "proj2-github"
  provider_type = "GitHub"
}

# ---------- Pipeline artifact bucket ----------
resource "aws_s3_bucket" "artifacts" {
  bucket        = "proj2-pipeline-artifacts-${local.account_id}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "artifacts" {
  bucket                  = aws_s3_bucket.artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

data "aws_secretsmanager_secret" "github" {
  name = "proj2/github-token"
}

output "ecr_registry" {
  value = "${local.account_id}.dkr.ecr.us-east-1.amazonaws.com"
}

output "github_connection_status" {
  value = aws_codestarconnections_connection.github.connection_status
}
