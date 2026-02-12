# Module Documentation: Autoscaling

## Overview

This module creates AWS Application Auto Scaling configuration for ECS services with CloudWatch alarms.

## Features

- Application Auto Scaling target with configurable min/max capacity
- Step scaling policies for scale-out and scale-in
- CloudWatch alarms for metric-based scaling
- SQS queue depth monitoring
- Configurable cooldown periods and thresholds

## Usage

```hcl
module "autoscaling" {
  source = "./modules/autoscaling"

  service_name = "my-service"
  cluster_name = "my-cluster"
  min_capacity = 1
  max_capacity = 10

  enable_sqs_scaling = true
  
  scale_out_threshold = 100
  scale_in_threshold  = 10

  alarm_dimensions = {
    QueueName = "my-processing-queue"
  }

  tags = {
    Environment = "production"
    Team        = "platform"
  }
}
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| service_name | Name of the ECS service | string | - | yes |
| cluster_name | Name of the ECS cluster | string | - | yes |
| min_capacity | Minimum number of tasks | number | 1 | no |
| max_capacity | Maximum number of tasks | number | 10 | no |
| enable_sqs_scaling | Enable SQS-based scaling | bool | true | no |
| scale_out_threshold | Threshold for scaling out | number | - | yes |
| scale_in_threshold | Threshold for scaling in | number | - | yes |
| alarm_dimensions | Dimensions for CloudWatch alarms | map(string) | {} | no |
| metric_name | CloudWatch metric name | string | "ApproximateNumberOfMessagesVisible" | no |
| metric_namespace | CloudWatch metric namespace | string | "AWS/SQS" | no |
| scale_out_cooldown | Cooldown after scale out (seconds) | number | 300 | no |
| scale_in_cooldown | Cooldown after scale in (seconds) | number | 300 | no |
| tags | Resource tags | map(string) | {} | no |

## Outputs

| Name | Description |
|------|-------------|
| autoscaling_target_id | ID of the autoscaling target |
| scale_out_policy_arn | ARN of the scale out policy |
| scale_in_policy_arn | ARN of the scale in policy |
| scale_out_alarm_id | ID of the scale out alarm |
| scale_in_alarm_id | ID of the scale in alarm |

## Scaling Behavior

### Scale Out
- Triggered when metric exceeds `scale_out_threshold`
- Adds 1 task by default
- 5-minute cooldown after scaling

### Scale In
- Triggered when metric falls below `scale_in_threshold`
- Removes 1 task by default
- 5-minute cooldown after scaling

## Custom Metrics

To use custom metrics instead of SQS:

```hcl
module "autoscaling" {
  source = "./modules/autoscaling"

  # ... other variables ...

  enable_sqs_scaling = false
  metric_name        = "CPUUtilization"
  metric_namespace   = "AWS/ECS"
  
  alarm_dimensions = {
    ServiceName = "my-service"
    ClusterName = "my-cluster"
  }
}
```

## Notes

- Alarms use `notBreaching` for missing data
- Step scaling allows gradual capacity changes
- Cooldown periods prevent scaling thrashing

---
## 🧑‍💻 Author
*Md. Sarowar Alam*  
Lead DevOps Engineer, Hogarth Worldwide  
📧 Email: sarowar@hotmail.com  
🔗 LinkedIn: https://www.linkedin.com/in/sarowar/
---
