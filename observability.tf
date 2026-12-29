resource "aws_cloudwatch_log_group" "agentcore" {
  name              = "/agentcore/${var.project_name}"
  retention_in_days = 3

  tags = {
    Project = var.project_name
  }
}

# Lambda error rate alarms — one per function name supplied by the root module.
# Using for_each over a set so the module stays domain-agnostic.
resource "aws_cloudwatch_metric_alarm" "lambda_error_rate" {
  for_each = var.enable_alarms ? toset(var.alarm_lambda_function_names) : []

  alarm_name          = "${var.project_name}-${each.key}-error-rate"
  alarm_description   = "Lambda error rate exceeded 5% over a 5-minute window."
  comparison_operator = "GreaterThanThreshold"
  threshold           = 5
  evaluation_periods  = 1
  treat_missing_data  = "notBreaching"

  # Express error rate as a percentage using a metric math expression.
  metric_query {
    id          = "error_rate"
    expression  = "IF(invocations > 0, (errors / invocations) * 100, 0)"
    label       = "Error Rate %"
    return_data = true
  }

  metric_query {
    id = "errors"
    metric {
      namespace   = "AWS/Lambda"
      metric_name = "Errors"
      dimensions  = { FunctionName = each.key }
      period      = 300
      stat        = "Sum"
    }
  }

  metric_query {
    id = "invocations"
    metric {
      namespace   = "AWS/Lambda"
      metric_name = "Invocations"
      dimensions  = { FunctionName = each.key }
      period      = 300
      stat        = "Sum"
    }
  }

  alarm_actions = var.alarm_sns_topic_arn != "" ? [var.alarm_sns_topic_arn] : []
  ok_actions    = var.alarm_sns_topic_arn != "" ? [var.alarm_sns_topic_arn] : []

  tags = {
    Project = var.project_name
  }
}

# AgentCore Runtime unhealthy invocation alarm.
# Only meaningful after the Runtime exists, so gated on both flags.
resource "aws_cloudwatch_metric_alarm" "runtime_unhealthy" {
  count = (var.enable_alarms && var.deploy_runtime) ? 1 : 0

  alarm_name          = "${var.project_name}-runtime-unhealthy-invocations"
  alarm_description   = "AgentCore Runtime reported unhealthy invocations."
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  evaluation_periods  = 1
  period              = 300
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  namespace   = "AWS/BedrockAgentCore"
  metric_name = "UnhealthyInvocations"
  dimensions = {
    RuntimeName = replace(var.project_name, "-", "_")
  }

  alarm_actions = var.alarm_sns_topic_arn != "" ? [var.alarm_sns_topic_arn] : []
  ok_actions    = var.alarm_sns_topic_arn != "" ? [var.alarm_sns_topic_arn] : []

  tags = {
    Project = var.project_name
  }
}

# DynamoDB system error alarm.
resource "aws_cloudwatch_metric_alarm" "dynamodb_throttles" {
  count = var.enable_alarms ? 1 : 0

  alarm_name          = "${var.project_name}-dynamodb-system-errors"
  alarm_description   = "DynamoDB reported system errors on the sessions table."
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  evaluation_periods  = 1
  period              = 300
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  namespace   = "AWS/DynamoDB"
  metric_name = "SystemErrors"
  dimensions = {
    TableName = aws_dynamodb_table.sessions.name
  }

  alarm_actions = var.alarm_sns_topic_arn != "" ? [var.alarm_sns_topic_arn] : []
  ok_actions    = var.alarm_sns_topic_arn != "" ? [var.alarm_sns_topic_arn] : []

  tags = {
    Project = var.project_name
  }
}
