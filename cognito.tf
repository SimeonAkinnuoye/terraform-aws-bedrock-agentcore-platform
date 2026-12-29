resource "aws_cognito_user_pool" "main" {
  name = var.project_name

  # M2M only — no human sign-up or sign-in flows needed.
  admin_create_user_config {
    allow_admin_create_user_only = true
  }

  password_policy {
    minimum_length                   = 16
    require_lowercase                = true
    require_uppercase                = true
    require_numbers                  = true
    require_symbols                  = true
    temporary_password_validity_days = 1
  }

  tags = {
    Project = var.project_name
  }
}

resource "aws_cognito_user_pool_domain" "main" {
  domain       = "${var.project_name}-auth"
  user_pool_id = aws_cognito_user_pool.main.id
}

resource "aws_cognito_resource_server" "gateway" {
  identifier   = "agentcore-gateway"
  name         = "AgentCore Gateway"
  user_pool_id = aws_cognito_user_pool.main.id

  scope {
    scope_name        = "invoke"
    scope_description = "Invoke tools via the AgentCore MCP Gateway."
  }
}

resource "aws_cognito_user_pool_client" "m2m" {
  name         = "${var.project_name}-m2m"
  user_pool_id = aws_cognito_user_pool.main.id

  generate_secret = true

  allowed_oauth_flows                  = ["client_credentials"]
  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_scopes                 = ["agentcore-gateway/invoke"]

  # client_credentials flow does not use callback or logout URLs.
  supported_identity_providers = ["COGNITO"]

  depends_on = [aws_cognito_resource_server.gateway]
}

resource "aws_secretsmanager_secret" "cognito_client_secret" {
  name        = "${var.project_name}/cognito/client-secret"
  description = "Cognito M2M client secret for ${var.project_name}. Retrieved at runtime by auth.py."

  tags = {
    Project = var.project_name
  }
}

resource "aws_secretsmanager_secret_version" "cognito_client_secret" {
  secret_id = aws_secretsmanager_secret.cognito_client_secret.id

  # Store as a plain string — auth.py reads and uses it directly in the Authorization header.
  secret_string = aws_cognito_user_pool_client.m2m.client_secret
}
