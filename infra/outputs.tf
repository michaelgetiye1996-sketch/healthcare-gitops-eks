output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_version" {
  value = module.eks.cluster_version
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "configure_kubectl" {
  value = "aws eks update-kubeconfig --region us-east-1 --name ${module.eks.cluster_name}"
}

output "ecr_registry" {
  value = "${local.account_id}.dkr.ecr.us-east-1.amazonaws.com"
}

output "docs_bucket" {
  value = aws_s3_bucket.docs.bucket
}

output "db_endpoint" {
  value = aws_db_instance.db.address
}
