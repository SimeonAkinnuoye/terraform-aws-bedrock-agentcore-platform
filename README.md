# terraform-aws-bedrock-agentcore-platform

Terraform module that provisions a serverless Amazon Bedrock AgentCore Runtime V2 platform on AWS without wiring Cognito, Secrets Manager, DynamoDB, and IAM by hand.

Includes Cognito M2M OAuth2 (`client_credentials`), an MCP `aws_bedrockagentcore_gateway` with dynamic `for_each` Lambda targets, `aws_bedrockagentcore_memory`, DynamoDB session state (with TTL), optional `aws:SourceVpc` resource policy restriction, and a toggle between AWS CloudWatch ADOT tracing and external OTLP collectors.

## Usage

```hcl
module "agentcore" {
  source  = "SimeonAkinnuoye/bedrock-agentcore-platform/aws"
  version = "~> 0.1"

  project_name               = "acme-support-agent"
  aws_region                 = "us-east-1"
  model_id                   = "amazon.nova-lite-v1:0"
  deploy_runtime             = false # push arm64 image to ECR first, then set true
  disable_adot_observability = "false"

  gateway_targets = {
    orders = {
      lambda_arn  = aws_lambda_function.orders.arn
      tool_name   = "get_order"
      description = "Fetch read-only order status by ID."
      properties = [
        { name = "order_id", type = "string", description = "Order identifier", required = true }
      ]
    }
  }
}
```

## Two-Stage Runtime Deployment

AWS rejects `aws_bedrockagentcore_agent_runtime` creation before a `linux/arm64` container image exists in ECR:
1. Run `terraform apply -var="deploy_runtime=false"` to create ECR, Cognito, Gateway, Memory, and DynamoDB.
2. Build and push your `linux/arm64` agent container to the outputted `ecr_repository_url`.
3. Run `terraform apply -var="deploy_runtime=true"` to launch the Runtime.

## Full Reference Stack

For dual Strands and LangGraph MCP agents, a 13-case security test matrix, local OpenTelemetry (`v0.167.0`) Docker Compose stack, and Grafana FinOps dashboards, see:
https://github.com/SimeonAkinnuoye/agentcore-otel-finops-pack

## License

Apache-2.0
