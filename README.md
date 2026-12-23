# Export service alarms

A fictional Terraform review exercise for [Illuminum](https://illuminum.dev). A customer requests a CSV export. The API puts the job on an Amazon SQS queue and returns HTTP 202. A worker picks up the job and writes the file. Repeated failures can move a job to a dead-letter queue.

This module currently pages on five or more target HTTP 5xx responses in one minute. The Application Load Balancer, queues, worker and SNS topic already exist in the scenario. Only the CloudWatch alarm configuration lives here.

## Try the review locally

Use Terraform 1.7 or later in the 1.x series. Initialization downloads the AWS provider. The tests mock AWS and run plans only. No AWS account or credentials are needed.

```sh
terraform init -backend=false
terraform fmt -check -recursive
terraform validate
terraform test
```

The identifiers in the tests are fictional. This exercise needs no deployment.
