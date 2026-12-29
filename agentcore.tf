data "aws_caller_identity" "current" {}

# ECR

resource "aws_ecr_repository" "main" {
  name         = var.project_name
  force_delete = var.ecr_force_delete

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Project = var.project_name
  }
}

resource "aws_ecr_lifecycle_policy" "main" {
  repository = aws_ecr_repository.main.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 5 images."
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 5
      }
      action = { type = "expire" }
    }]
  })
}

# DynamoDB session state

resource "aws_dynamodb_table" "sessions" {
  name         = "${var.project_name}-sessions"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "session_id"

  attribute {
    name = "session_id"
    type = "S"
  }

  ttl {
    attribute_name = "ttl"
    enabled        = true
  }

  point_in_time_recovery {
    enabled = var.dynamodb_pitr_enabled
  }

  # AWS-owned KMS key avoids extra CMK monthly fees on sandbox accounts.
  server_side_encryption {
    enabled = true
  }

  tags = {
    Project = var.project_name
  }
}

# IAM — Runtime role

data "aws_iam_policy_document" "bedrock_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["bedrock-agentcore.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "runtime" {
  name               = "${var.project_name}-runtime-role"
  assume_role_policy = data.aws_iam_policy_document.bedrock_trust.json

  tags = {
    Project = var.project_name
  }
}

data "aws_iam_policy_document" "runtime_permissions" {
  statement {
    sid    = "ECRPull"
    effect = "Allow"
    actions = [
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchGetImage",
      "ecr:GetAuthorizationToken",
    ]
    resources = [aws_ecr_repository.main.arn]
  }

  statement {
    sid    = "ECRAuth"
    effect = "Allow"
    actions = [
      "ecr:GetAuthorizationToken",
    ]
    # GetAuthorizationToken does not support resource-level permissions.
    resources = ["*"]
  }

  statement {
    sid    = "DynamoDBSessionState"
    effect = "Allow"
    actions = [
      "dynamodb:GetItem",
      "dynamodb:PutItem",
      "dynamodb:UpdateItem",
      "dynamodb:DeleteItem",
      "dynamodb:Query",
    ]
    resources = [aws_dynamodb_table.sessions.arn]
  }

  statement {
    sid    = "BedrockInvoke"
    effect = "Allow"
    actions = [
      "bedrock:InvokeModel",
      "bedrock:InvokeModelWithResponseStream",
    ]
    resources = [
      "arn:aws:bedrock:${var.aws_region}::foundation-model/${var.model_id}",
    ]
  }

  statement {
    sid    = "CloudWatchLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/agentcore/${var.project_name}:*"]
  }

  statement {
    sid    = "SecretsManagerRead"
    effect = "Allow"
    actions = [
      "secretsmanager:GetSecretValue",
    ]
    resources = [aws_secretsmanager_secret.cognito_client_secret.arn]
  }
}

resource "aws_iam_role_policy" "runtime" {
  name   = "runtime-permissions"
  role   = aws_iam_role.runtime.id
  policy = data.aws_iam_policy_document.runtime_permissions.json
}

# IAM — Gateway role

resource "aws_iam_role" "gateway" {
  name               = "${var.project_name}-gateway-role"
  assume_role_policy = data.aws_iam_policy_document.bedrock_trust.json

  tags = {
    Project = var.project_name
  }
}

data "aws_iam_policy_document" "gateway_lambda_invoke" {
  # Scope invoke permission to exact Lambda ARNs only — no wildcards.
  dynamic "statement" {
    for_each = var.gateway_targets
    content {
      sid       = "InvokeLambda${replace(statement.key, "-", "")}"
      effect    = "Allow"
      actions   = ["lambda:InvokeFunction"]
      resources = [statement.value.lambda_arn]
    }
  }
}

resource "aws_iam_role_policy" "gateway" {
  name   = "gateway-lambda-invoke"
  role   = aws_iam_role.gateway.id
  policy = data.aws_iam_policy_document.gateway_lambda_invoke.json

  # Only create when there are targets to invoke.
  count = length(var.gateway_targets) > 0 ? 1 : 0
}

# AgentCore Gateway

resource "aws_bedrockagentcore_gateway" "main" {
  name            = var.project_name
  role_arn        = aws_iam_role.gateway.arn
  protocol_type   = "MCP"
  authorizer_type = "CUSTOM_JWT"

  # Cognito M2M requires omitting allowed_audience; an empty list fails AWS validation.
  authorizer_configuration {
    custom_jwt_authorizer {
      discovery_url   = "https://cognito-idp.${var.aws_region}.amazonaws.com/${aws_cognito_user_pool.main.id}/.well-known/openid-configuration"
      allowed_clients = [aws_cognito_user_pool_client.m2m.id]
    }
  }

  tags = {
    Project = var.project_name
  }
}

# AgentCore Gateway Targets

resource "aws_bedrockagentcore_gateway_target" "targets" {
  for_each = var.gateway_targets

  gateway_identifier = aws_bedrockagentcore_gateway.main.gateway_id
  name               = each.key

  credential_provider_configuration {
    gateway_iam_role {}
  }

  target_configuration {
    mcp {
      lambda {
        lambda_arn = each.value.lambda_arn

        tool_schema {
          inline_payload {
            name        = each.value.tool_name
            description = each.value.description

            input_schema {
              type = "object"

              dynamic "property" {
                for_each = each.value.properties
                content {
                  name        = property.value.name
                  type        = property.value.type
                  description = property.value.description
                  required    = property.value.required
                }
              }
            }
          }
        }
      }
    }
  }
}

# AgentCore Memory

resource "aws_bedrockagentcore_memory" "main" {
  # AgentCore memory names must use underscores only.
  name                  = replace("${var.project_name}_memory", "-", "_")
  event_expiry_duration = 7

  tags = {
    Project = var.project_name
  }
}

# AgentCore Runtime V2

resource "aws_bedrockagentcore_agent_runtime" "main" {
  # Gated: AWS rejects this resource if the ECR image does not exist yet.
  count = var.deploy_runtime ? 1 : 0

  # Runtime name must contain only letters, numbers, and underscores (no hyphens, max 48 chars).
  agent_runtime_name = replace(var.project_name, "-", "_")
  role_arn           = aws_iam_role.runtime.arn
  platform_version   = "V2"

  agent_runtime_artifact {
    container_configuration {
      container_uri = "${aws_ecr_repository.main.repository_url}:latest"
    }
  }

  network_configuration {
    network_mode = "PUBLIC"
  }

  protocol_configuration {
    server_protocol = "HTTP"
  }

  # Never pass an empty map — the provider has an inconsistency bug with empty environment_variables.
  environment_variables = {
    AWS_REGION                  = var.aws_region
    MODEL_ID                    = var.model_id
    GATEWAY_URL                 = aws_bedrockagentcore_gateway.main.gateway_url
    MEMORY_ID                   = aws_bedrockagentcore_memory.main.id
    DISABLE_ADOT_OBSERVABILITY  = var.disable_adot_observability
    OTEL_EXPORTER_OTLP_ENDPOINT = var.otel_exporter_endpoint
    DYNAMODB_TABLE_NAME         = aws_dynamodb_table.sessions.name
    COGNITO_TOKEN_URL           = "https://${aws_cognito_user_pool_domain.main.domain}.auth.${var.aws_region}.amazoncognito.com/oauth2/token"
    COGNITO_CLIENT_ID           = aws_cognito_user_pool_client.m2m.id
    COGNITO_CLIENT_SECRET_ARN   = aws_secretsmanager_secret.cognito_client_secret.arn
  }

  tags = {
    Project = var.project_name
  }
}

# AgentCore Resource Policy — optional VPC restriction

resource "aws_bedrockagentcore_resource_policy" "main" {
  # Only create when a VPC restriction is requested.
  count = var.restrict_to_vpc_id != "" ? 1 : 0

  resource_arn = aws_bedrockagentcore_gateway.main.gateway_arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "RestrictToVPC"
      Effect = "Allow"
      Principal = {
        AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
      }
      Action   = "bedrock:InvokeAgentRuntime"
      Resource = "*"
      Condition = {
        StringEquals = {
          "aws:SourceVpc" = var.restrict_to_vpc_id
        }
      }
    }]
  })
}
