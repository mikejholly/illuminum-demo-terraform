# Export service alarms

A fictional Terraform review exercise for [Illuminum](https://illuminum.dev). A customer requests a CSV export. The API puts the job on an Amazon SQS queue and returns HTTP 202. A worker picks up the job and writes the file. Repeated failures can move a job to a dead-letter queue.

The load balancer, two standard queues, worker and SNS topic already exist in this scenario. The module manages only their alarms. Callers now pass the queue names as `export_queues = { jobs = "exports-pending", dead_letter = "exports-failed" }` alongside the existing service, load balancer and topic inputs.

## What wakes someone up?

| Signal | Alarm condition | First check |
| --- | --- | --- |
| API target errors | At least five HTTP 5xx responses in a minute | Inspect API logs and recent deploys. |
| Oldest queued job | Maximum age reaches 300 seconds in two of three one-minute periods | Check worker health, receives and downstream throttling. |
| Dead-letter queue | At least one visible message in a one-minute period | Inspect the error and confirm replay is safe before redriving. |

Each alarm sends state changes to ALARM and OK to the same on-call topic. An OK transition alone cannot confirm a customer got their file.

## Walk through a stalled worker

These are invented one-minute samples for review. The API keeps returning 202, no job reaches the dead-letter queue, and the worker starts draining the backlog after 09:06.

| Minute | Oldest job (seconds) | Samples at or above 300 in the last three | Age alarm |
| --- | ---: | ---: | --- |
| 09:03 | 180 | 0 | OK |
| 09:04 | 240 | 0 | OK |
| 09:05 | 300 | 1 | OK |
| 09:06 | 360 | 2 | ALARM |
| 09:07 | 120 | 2 | ALARM |
| 09:08 | 60 | 1 | OK |

A single slow minute would leave the age alarm quiet. A job that fails repeatedly and reaches the dead-letter queue can trigger a separate page even if the main queue drains quickly.

The table assumes complete samples. SQS metrics are approximate. Missing data is treated as non-breaching when CloudWatch needs to fill gaps, so a telemetry outage can hide a stall. An idle queue cannot tell us whether the worker is healthy. The age signal also misses some repeatedly retried jobs. See [SQS metrics](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-available-cloudwatch-metrics.html) and [CloudWatch evaluation](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/AlarmThatSendsEmail.html).

## Try the review locally

Use Terraform 1.7 or later in the 1.x series. Initialization downloads the AWS provider. The tests mock AWS and run plans only. No AWS account or credentials are needed.

```sh
terraform init -backend=false
terraform fmt -check -recursive
terraform validate
terraform test
```

The identifiers in the tests are fictional. This exercise needs no deployment.
