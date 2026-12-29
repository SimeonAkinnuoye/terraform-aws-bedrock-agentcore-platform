terraform {
  required_version = ">= 1.10"
}

provider "aws" {
  region = "us-east-1"
}

module "agentcore" {
  source = "../.."

  project_name   = "example-agentcore-platform"
  aws_region     = "us-east-1"
  deploy_runtime = false
}

output "gateway_endpoint" {
  value = module.agentcore.gateway_endpoint
}
