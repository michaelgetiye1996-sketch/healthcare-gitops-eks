# Pick 2 AZs that EKS supports (use1-az3 is not supported for EKS)
data "aws_availability_zones" "available" {
  state            = "available"
  exclude_zone_ids = ["use1-az3"]

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  name = "proj2"
  azs  = slice(data.aws_availability_zones.available.names, 0, 2)
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "${local.name}-vpc"

  cidr = "10.0.0.0/16"
  azs  = local.azs

  public_subnets   = ["10.0.0.0/24", "10.0.1.0/24"]   # load balancer
  private_subnets  = ["10.0.10.0/24", "10.0.11.0/24"] # EKS worker nodes
  database_subnets = ["10.0.20.0/24", "10.0.21.0/24"] # RDS (S2), no internet route

  enable_nat_gateway   = true
  single_nat_gateway   = true # cost trade-off: 1 NAT instead of 1 per AZ
  enable_dns_hostnames = true

  # Tags the AWS Load Balancer Controller uses to discover subnets
  public_subnet_tags = {
    "kubernetes.io/role/elb" = 1
  }
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = 1
  }
}

# Free, private path to S3 (avoids NAT data charges)
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = module.vpc.vpc_id
  service_name      = "com.amazonaws.us-east-1.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = module.vpc.private_route_table_ids

  tags = { Name = "${local.name}-s3-endpoint" }
}
