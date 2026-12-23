variable "service" {
  description = "Short name used to identify this service in CloudWatch."
  type        = string
}

variable "load_balancer" {
  description = "Application Load Balancer ARN suffix, beginning with app/."
  type        = string
}

variable "on_call_topic_arn" {
  description = "Existing SNS topic for the service's on-call rotation."
  type        = string
}

resource "aws_cloudwatch_metric_alarm" "api_errors" {
  alarm_name        = "${var.service}-api-errors"
  alarm_description = "Targets returned five or more HTTP 5xx responses in a minute. Check API logs and recent deploys."
  namespace         = "AWS/ApplicationELB"
  metric_name       = "HTTPCode_Target_5XX_Count"
  dimensions        = { LoadBalancer = var.load_balancer }
  statistic         = "Sum"

  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 5
  period              = 60
  evaluation_periods  = 1
  treat_missing_data  = "notBreaching"

  alarm_actions = [var.on_call_topic_arn]
  ok_actions    = [var.on_call_topic_arn]
}
