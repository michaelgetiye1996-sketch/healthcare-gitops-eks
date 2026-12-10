terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  # Separate state from infra/ : CI tooling lives all week, infra is rebuilt daily
  backend "s3" {
    bucket       = "proj2-tfstate-937170778824"
    key          = "ci/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true

  }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = {
      Project   = "proj2"
      ManagedBy = "terraform"
      Stack     = "ci"
    }
  }
}
