output "gateway_endpoint" {
  description = "MCP Gateway endpoint URL for agent connections."
  value       = aws_bedrockagentcore_gateway.main.gateway_url
}

output "gateway_id" {
  description = "AgentCore Gateway identifier."
  value       = aws_bedrockagentcore_gateway.main.gateway_id
}

output "runtime_arn" {
  description = "AgentCore Runtime ARN. Empty string when deploy_runtime is false."
  value       = var.deploy_runtime ? aws_bedrockagentcore_agent_runtime.main[0].agent_runtime_arn : ""
}

output "ecr_repository_url" {
  description = "ECR repository URL for pushing agent images."
  value       = aws_ecr_repository.main.repository_url
}

output "memory_id" {
  description = "AgentCore Memory identifier."
  value       = aws_bedrockagentcore_memory.main.id
}

output "dynamodb_table_name" {
  description = "DynamoDB session state table name."
  value       = aws_dynamodb_table.sessions.name
}

output "cognito_client_id" {
  description = "Cognito M2M App Client ID."
  value       = aws_cognito_user_pool_client.m2m.id
}

output "cognito_discovery_url" {
  description = "Cognito OIDC discovery URL used by the Gateway JWT authorizer."
  value       = "https://cognito-idp.${var.aws_region}.amazonaws.com/${aws_cognito_user_pool.main.id}"
}

output "secrets_manager_secret_arn" {
  description = "ARN of the Secrets Manager secret holding the Cognito client secret. Retrieve at runtime; never log the value."
  value       = aws_secretsmanager_secret.cognito_client_secret.arn
}

output "cognito_token_url" {
  description = "OAuth2 token endpoint for client credentials flow."
  value       = "https://${aws_cognito_user_pool_domain.main.domain}.auth.${var.aws_region}.amazoncognito.com/oauth2/token"
}

output "cognito_scope" {
  description = "OAuth2 scope required for Gateway invocation."
  value       = "agentcore-gateway/invoke"
}

output "log_group_name" {
  description = "CloudWatch Log Group name for AgentCore Runtime logs."
  value       = aws_cloudwatch_log_group.agentcore.name
}

output "gateway_role_arn" {
  description = "IAM role ARN assumed by the AgentCore Gateway to invoke Lambda targets."
  value       = aws_iam_role.gateway.arn
}

output "runtime_role_arn" {
  description = "IAM role ARN assumed by the AgentCore Runtime."
  value       = aws_iam_role.runtime.arn
}
