variable "project_name" {
  description = "Base name for all resources. Used as-is for ECR (hyphens allowed); underscored for AgentCore runtime and memory names."
  type        = string
}

variable "aws_region" {
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

variable "model_id" {
  description = "Bedrock model ID passed to the AgentCore Runtime as MODEL_ID env var. Override for paid accounts."
  type        = string
  default     = "amazon.nova-lite-v1:0"
}

variable "deploy_runtime" {
  description = "Set to true only after the ECR image exists. AWS rejects Runtime creation against an empty repository."
  type        = bool
  default     = false
}

variable "ecr_force_delete" {
  description = "Allow terraform destroy to delete the ECR repository even when images are present."
  type        = bool
  default     = true
}

variable "gateway_targets" {
  description = "Map of Lambda MCP targets to register on the AgentCore Gateway."
  type = map(object({
    lambda_arn  = string
    tool_name   = string
    description = string
    properties = list(object({
      name        = string
      type        = string
      description = string
      required    = optional(bool, false)
    }))
  }))
  default = {}
}

variable "restrict_to_vpc_id" {
  description = "When non-empty, adds an aws:SourceVpc condition to the AgentCore resource policy."
  type        = string
  default     = ""
}

variable "enable_alarms" {
  description = "Create CloudWatch alarms for Lambda errors, Runtime health, and DynamoDB throttles."
  type        = bool
  default     = false
}

variable "alarm_sns_topic_arn" {
  description = "SNS topic ARN for alarm notifications. No alarm actions are attached when this is empty."
  type        = string
  default     = ""
}

variable "alarm_lambda_function_names" {
  description = "Lambda function names to monitor for error rate. Passed by the root module so this module stays domain-agnostic."
  type        = list(string)
  default     = []
}

variable "dynamodb_pitr_enabled" {
  description = "Enable DynamoDB point-in-time recovery. Off by default to avoid extra cost on sandbox accounts."
  type        = bool
  default     = false
}

variable "otel_exporter_endpoint" {
  description = "OTLP exporter endpoint injected into the Runtime container. Points to Collector in vendor-neutral mode."
  type        = string
  default     = "http://localhost:4317"
}

variable "disable_adot_observability" {
  description = "Set to 'false' to enable CloudWatch ADOT mode; 'true' for vendor-neutral OTLP/Grafana mode."
  type        = string
  default     = "true"
}
