mock_provider "aws" {}

variables {
  export_queues = {
    jobs        = "exports-pending"
    dead_letter = "exports-failed"
  }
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

run "page_on_sustained_export_delay" {
  command = plan

  assert {
    condition = (
      aws_cloudwatch_metric_alarm.export_delay.dimensions["QueueName"] == "exports-pending" &&
      aws_cloudwatch_metric_alarm.export_delay.metric_name == "ApproximateAgeOfOldestMessage" &&
      aws_cloudwatch_metric_alarm.export_delay.threshold == 300 &&
      aws_cloudwatch_metric_alarm.export_delay.datapoints_to_alarm == 2 &&
      aws_cloudwatch_metric_alarm.export_delay.evaluation_periods == 3
    )
    error_message = "Trigger on a five-minute backlog in two of the last three one-minute samples."
  }
}

run "page_on_first_visible_dead_letter" {
  command = plan

  assert {
    condition = (
      aws_cloudwatch_metric_alarm.failed_exports.dimensions["QueueName"] == "exports-failed" &&
      aws_cloudwatch_metric_alarm.failed_exports.metric_name == "ApproximateNumberOfMessagesVisible" &&
      aws_cloudwatch_metric_alarm.failed_exports.threshold == 1 &&
      aws_cloudwatch_metric_alarm.failed_exports.datapoints_to_alarm == 1 &&
      aws_cloudwatch_metric_alarm.failed_exports.evaluation_periods == 1
    )
    error_message = "A single visible job in the dead-letter queue should trigger its own alarm."
  }
}

run "route_both_alarms_and_recoveries" {
  command = plan

  variables {
    export_queues = {
      jobs        = "reports"
      dead_letter = "reports-dlq"
    }
    on_call_topic_arn = "arn:aws:sns:us-east-1:123456789012:reports-on-call"
  }

  assert {
    condition = (
      aws_cloudwatch_metric_alarm.export_delay.dimensions["QueueName"] == "reports" &&
      aws_cloudwatch_metric_alarm.failed_exports.dimensions["QueueName"] == "reports-dlq" &&
      alltrue([for alarm in [aws_cloudwatch_metric_alarm.export_delay, aws_cloudwatch_metric_alarm.failed_exports] :
        alarm.namespace == "AWS/SQS" &&
        alarm.period == 60 &&
        alarm.statistic == "Maximum" &&
        alarm.comparison_operator == "GreaterThanOrEqualToThreshold" &&
        alarm.treat_missing_data == "notBreaching" &&
        one(alarm.alarm_actions) == var.on_call_topic_arn &&
        one(alarm.ok_actions) == var.on_call_topic_arn
      ])
    )
    error_message = "Use the caller's queues and notify the same on-call topic on alarm and recovery."
  }
}

run "reject_duplicate_queue_names" {
  command = plan

  variables {
    export_queues = {
      jobs        = "exports"
      dead_letter = "exports"
    }
  }

  expect_failures = [var.export_queues]
}
