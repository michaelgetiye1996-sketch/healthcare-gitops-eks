data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  services   = ["patients", "appointments", "billing"]
}

# ---------- ECR: one private image repository per microservice ----------
resource "aws_ecr_repository" "svc" {
  for_each             = toset(local.services)
  name                 = each.key
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

# ---------- S3: patient documents (synthetic) ----------
resource "aws_s3_bucket" "docs" {
  bucket        = "proj2-patient-docs-${local.account_id}"
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "docs" {
  bucket = aws_s3_bucket.docs.id
  versioning_configuration {
    status = "Enabled"

  }
}

resource "aws_s3_bucket_public_access_block" "docs" {
  bucket                  = aws_s3_bucket.docs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ---------- RDS PostgreSQL ----------
resource "aws_security_group" "rds" {
  name        = "proj2-rds-sg"
  description = "PostgreSQL reachable only from EKS worker nodes"
  vpc_id      = module.vpc.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_nodes" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = module.eks.node_security_group_id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

resource "aws_db_instance" "db" {
  identifier        = "proj2-db"
  engine            = "postgres"
  engine_version    = "17"
  instance_class    = "db.t4g.micro"
  allocated_storage = 20

  storage_type                = "gp3"
  storage_encrypted           = true
  db_name                     = "healthcare"
  username                    = "appadmin"
  manage_master_user_password = true
  db_subnet_group_name        = module.vpc.database_subnet_group_name
  vpc_security_group_ids      = [aws_security_group.rds.id]
  publicly_accessible         = false
  multi_az                    = false
  backup_retention_period     = 1
  skip_final_snapshot         = true
  deletion_protection         = false
  apply_immediately           = true
}

# ---------- Pod Identity: AWS permissions for the patients pods ----------
data "aws_iam_policy_document" "pod_trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "patients" {
  name               = "proj2-patients-pod-role"
  assume_role_policy = data.aws_iam_policy_document.pod_trust.json
}

data "aws_iam_policy_document" "patients" {

  statement {
    sid       = "ListDocs"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.docs.arn]
  }
  statement {
    sid       = "ReadWriteDocs"
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["${aws_s3_bucket.docs.arn}/*"]
  }
  statement {
    sid       = "FindDatabase"
    actions   = ["rds:DescribeDBInstances"]
    resources = [aws_db_instance.db.arn]
  }
  statement {
    sid       = "ReadDbSecret"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_db_instance.db.master_user_secret[0].secret_arn]
  }
}

resource "aws_iam_role_policy" "patients" {
  name   = "proj2-patients-least-privilege"
  role   = aws_iam_role.patients.id
  policy = data.aws_iam_policy_document.patients.json
}

resource "aws_eks_pod_identity_association" "patients" {
  cluster_name    = module.eks.cluster_name
  namespace       = "healthcare"
  service_account = "patients"

  role_arn = aws_iam_role.patients.arn
}
