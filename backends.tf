terraform {
  backend "s3" {
    bucket       = "chuks-bucket-new"
    key          = "terraform.tfstate"
    region       = "eu-north-1"
    use_lockfile = true
    encrypt      = true
  }
  required_version = "~> 1.14"
  required_providers {
    aws = {
      version = "~> 6.1"
      source  = "hashicorp/aws"
    }
  }
}