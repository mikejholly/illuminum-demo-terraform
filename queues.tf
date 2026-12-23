variable "export_queues" {
  description = "Names of the existing SQS queues for export jobs and exhausted retries."
  type = object({
    jobs        = string
    dead_letter = string
  })

  validation {
    condition = (
      var.export_queues.jobs != var.export_queues.dead_letter &&
      alltrue([for name in values(var.export_queues) : can(regex("^[A-Za-z0-9_-]{1,80}$", name))])
    )
    error_message = "Supply two distinct standard SQS queue names, without URLs or ARNs."
  }
}

resource "aws_cloudwatch_metric_alarm" "export_delay" {
  alarm_name        = "${var.service}-export-delay"
  alarm_description = "Exports are waiting at least five minutes. Check worker health, receive rate and downstream throttling."
  namespace         = "AWS/SQS"
  metric_name       = "ApproximateAgeOfOldestMessage"
  dimensions        = { QueueName = var.export_queues.jobs }
  statistic         = "Maximum"

  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 300
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  treat_missing_data  = "notBreaching"

  alarm_actions = [var.on_call_topic_arn]
  ok_actions    = [var.on_call_topic_arn]
}

resource "aws_cloudwatch_metric_alarm" "failed_exports" {
  alarm_name        = "${var.service}-failed-exports"
  alarm_description = "The export dead-letter queue has visible jobs. Inspect the failure and check replay safety before redriving."
  namespace         = "AWS/SQS"
  metric_name       = "ApproximateNumberOfMessagesVisible"
  dimensions        = { QueueName = var.export_queues.dead_letter }
  statistic         = "Maximum"

  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  period              = 60
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  treat_missing_data  = "notBreaching"

  alarm_actions = [var.on_call_topic_arn]
  ok_actions    = [var.on_call_topic_arn]
}
