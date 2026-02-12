# Module Documentation: ECS Service

## Overview

This module creates an AWS ECS Fargate service with task definition and CloudWatch logging.

## Features

- ECS Fargate service with configurable resources
- Task definition with S3 environment file support
- CloudWatch log group with configurable retention
- Deployment circuit breaker support
- ECS Exec support for debugging
- Capacity provider strategies (FARGATE/FARGATE_SPOT)

## Usage

```hcl
module "ecs_service" {
  source = "./modules/ecs-service"

  service_name       = "my-service"
  cluster_id         = "arn:aws:ecs:us-west-2:123456789012:cluster/my-cluster"
  cpu                = 1024
  memory             = 2048
  image_uri          = "123456789012.dkr.ecr.us-west-2.amazonaws.com/my-app:latest"
  region             = "us-west-2"
  task_role_arn      = "arn:aws:iam::123456789012:role/my-task-role"
  execution_role_arn = "arn:aws:iam::123456789012:role/my-execution-role"

  security_group_ids = ["sg-0123456789abcdef0"]
  subnet_ids         = ["subnet-abc123", "subnet-def456"]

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
| cluster_id | ID of the ECS cluster | string | - | yes |
| cpu | CPU units for the task | number | - | yes |
| memory | Memory for the task in MiB | number | - | yes |
| image_uri | Docker image URI | string | - | yes |
| region | AWS region | string | - | yes |
| task_role_arn | ARN of the IAM role for the task | string | - | yes |
| execution_role_arn | ARN of the IAM role for task execution | string | - | yes |
| security_group_ids | List of security group IDs | list(string) | - | yes |
| subnet_ids | List of subnet IDs | list(string) | - | yes |
| desired_count | Desired number of tasks | number | 1 | no |
| env_file | S3 ARN of environment file | string | null | no |
| environment_variables | Environment variables | list(object) | [] | no |
| log_retention_days | CloudWatch log retention | number | 30 | no |
| enable_execute_command | Enable ECS Exec | bool | true | no |
| tags | Resource tags | map(string) | {} | no |

## Outputs

| Name | Description |
|------|-------------|
| service_id | ID of the ECS service |
| service_name | Name of the ECS service |
| service_arn | ARN of the ECS service |
| task_definition_arn | ARN of the task definition |
| log_group_name | Name of the CloudWatch log group |

## Notes

- The service uses `ignore_changes` on `desired_count` to prevent conflicts with autoscaling
- Default capacity provider is FARGATE_SPOT for cost optimization
- ECS Exec is enabled by default for debugging

---
## 🧑‍💻 Author
*Md. Sarowar Alam*  
Lead DevOps Engineer, Hogarth Worldwide  
📧 Email: sarowar@hotmail.com  
🔗 LinkedIn: https://www.linkedin.com/in/sarowar/
---
