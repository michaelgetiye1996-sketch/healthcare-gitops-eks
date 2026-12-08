terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Remote state: Terraform's "memory" lives in S3, not on this VM
  backend "s3" {
    bucket       = "proj2-tfstate-937170778824"
    key          = "infra/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true # S3-native state locking
  }
}

provider "aws" {
  region = "us-east-1"

  # Every resource gets these tags (cost allocation)
  default_tags {
    tags = {
      Project   = "proj2"
      ManagedBy = "terraform"
    }
  }

}
