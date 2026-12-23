mock_provider "aws" {}

variables {
  service           = "exports"
  load_balancer     = "app/exports/0123456789abcdef"
  on_call_topic_arn = "arn:aws:sns:us-east-1:123456789012:exports-on-call"
}

run "keep_api_paging_in_place" {
  command = plan

  assert {
    condition = (
      aws_cloudwatch_metric_alarm.api_errors.metric_name == "HTTPCode_Target_5XX_Count" &&
      aws_cloudwatch_metric_alarm.api_errors.dimensions["LoadBalancer"] == var.load_balancer &&
      aws_cloudwatch_metric_alarm.api_errors.statistic == "Sum" &&
      aws_cloudwatch_metric_alarm.api_errors.period == 60 &&
      aws_cloudwatch_metric_alarm.api_errors.threshold == 5 &&
      aws_cloudwatch_metric_alarm.api_errors.comparison_operator == "GreaterThanOrEqualToThreshold" &&
      aws_cloudwatch_metric_alarm.api_errors.evaluation_periods == 1 &&
      one(aws_cloudwatch_metric_alarm.api_errors.alarm_actions) == var.on_call_topic_arn
    )
    error_message = "The API must still page on five target errors in a single minute."
  }
}
