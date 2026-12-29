terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.68.0, < 7.0.0"
    }
  }

  # Uncomment to use S3 state backend with native locking (no DynamoDB lock table required).
  # backend "s3" {
  #   bucket       = "your-tf-state-bucket"
  #   key          = "agentcore-otel-finops-pack/terraform.tfstate"
  #   region       = "us-east-1"
  #   use_lockfile = true
  # }
}
