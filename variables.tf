# Root Module Variables

# Environment Configuration
variable "env" {
  description = "Environment name (e.g., stg, mainline)"
  type        = string

  validation {
    condition     = contains(["stg", "mainline"], lower(var.env))
    error_message = "Environment must be stg or mainline."
  }
}

variable "region" {
  description = "AWS region for resource deployment"
  type        = string
  default     = "us-west-2"
}

# ECS Service Configuration
variable "ecs_service_name" {
  description = "Name of the ECS service"
  type        = string

  validation {
    condition     = length(var.ecs_service_name) > 0 && length(var.ecs_service_name) <= 255
    error_message = "Service name must be between 1 and 255 characters."
  }
}

variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
}

variable "ecs_cluster_id" {
  description = "ID/ARN of the ECS cluster"
  type        = string
}

# Environment File Configuration
variable "use_env_file" {
  description = "Whether to use environment file from S3 for this service"
  type        = bool
  default     = false
}

# Task Configuration
variable "cpuSize" {
  description = "CPU units for the task (256, 512, 1024, 2048, 4096)"
  type        = number
  default     = 1024

  validation {
    condition     = contains([256, 512, 1024, 2048, 4096, 8192, 16384], var.cpuSize)
    error_message = "CPU must be a valid Fargate CPU value."
  }
}

variable "memorySize" {
  description = "Memory for the task in MiB"
  type        = number
  default     = 2048

  validation {
    condition     = var.memorySize >= 512
    error_message = "Memory must be at least 512 MiB."
  }
}

variable "enable_ephemeral_storage" {
  description = "Enable custom ephemeral storage for the task"
  type        = bool
  default     = false
}

variable "ephemeral_storage_size_gib" {
  description = "Ephemeral storage size in GiB (minimum 21, maximum 200)"
  type        = number
  default     = 21

  validation {
    condition     = var.ephemeral_storage_size_gib >= 21 && var.ephemeral_storage_size_gib <= 200
    error_message = "Ephemeral storage must be between 21 and 200 GiB."
  }
}

variable "image_uri" {
  description = "Docker image URI for the container"
  type        = string
}

variable "build" {
  description = "Build version or tag"
  type        = string
  default     = "latest"
}

variable "env_file" {
  description = "S3 ARN of the environment file"
  type        = string
  default     = null
}

# Network Configuration
variable "sg_name" {
  description = "Security group ID for the ECS service"
  type        = string
}

variable "subnet_names" {
  description = "Comma-separated list of subnet IDs"
  type        = string

  validation {
    condition     = length(var.subnet_names) > 0
    error_message = "At least one subnet must be specified."
  }
}

# IAM Configuration
variable "iam_task_role_arn" {
  description = "ARN of the IAM role for the ECS task"
  type        = string
}

variable "execution_role_arn" {
  description = "ARN of the IAM role for ECS task execution"
  type        = string
  default     = null
}

# SQS Configuration
variable "sqs_name" {
  description = "Name of the SQS queue for autoscaling"
  type        = string
}

# Autoscaling Configuration
variable "min_number_Instances" {
  description = "Minimum number of ECS tasks"
  type        = number
  default     = 1

  validation {
    condition     = var.min_number_Instances >= 0
    error_message = "Minimum instances must be non-negative."
  }
}

variable "max_number_Instances" {
  description = "Maximum number of ECS tasks"
  type        = number
  default     = 10

  validation {
    condition     = var.max_number_Instances > 0
    error_message = "Maximum instances must be positive."
  }
}

variable "threshold_num_messages" {
  description = "SQS message threshold for scaling"
  type        = number
  default     = 10

  validation {
    condition     = var.threshold_num_messages >= 0
    error_message = "Threshold must be non-negative."
  }
}

# Tagging Configuration
variable "tag_company" {
  description = "Company name for resource tagging"
  type        = string
}

variable "tag_owner" {
  description = "Owner/team name for resource tagging"
  type        = string
}

variable "tag_system" {
  description = "System name for resource tagging"
  type        = string
}

variable "tag_environment" {
  description = "Environment tag for resources"
  type        = string
}

variable "cost_app" {
  description = "Application cost center"
  type        = string
}

# Optional Advanced Configuration
variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 30

  validation {
    condition = contains([
      1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180,
      365, 400, 545, 731, 1827, 3653
    ], var.log_retention_days)
    error_message = "Log retention days must be a valid CloudWatch Logs retention period."
  }
}

variable "enable_execute_command" {
  description = "Enable ECS Exec for debugging"
  type        = bool
  default     = true
}

variable "deployment_circuit_breaker" {
  description = "Enable deployment circuit breaker"
  type        = bool
  default     = false
}

variable "enable_autoscaling" {
  description = "Enable autoscaling for the ECS service"
  type        = bool
  default     = true
}
# ALB Configuration Variables
variable "enable_load_balancer" {
  description = "Enable ALB integration for the ECS service"
  type        = bool
  default     = false
}

variable "alb_listener_arn" {
  description = "ARN of the ALB listener to attach the target group to"
  type        = string
  default     = null
}

variable "alb_vpc_id" {
  description = "VPC ID for the ALB target group"
  type        = string
  default     = null
}

variable "alb_host_header" {
  description = "Host header for ALB listener rule routing"
  type        = string
  default     = null
}

variable "alb_target_port" {
  description = "Port for the ALB target group"
  type        = number
  default     = 80
}

variable "alb_protocol" {
  description = "Protocol for the ALB target group"
  type        = string
  default     = "HTTP"
}

variable "alb_container_port" {
  description = "Container port to expose for ALB traffic"
  type        = number
  default     = null
}

variable "alb_health_check_path" {
  description = "Health check path for ALB target group"
  type        = string
  default     = "/"
}

variable "alb_health_check_interval" {
  description = "Health check interval for ALB target group"
  type        = number
  default     = 30
}

variable "alb_health_check_timeout" {
  description = "Health check timeout for ALB target group"
  type        = number
  default     = 5
}

variable "alb_health_check_healthy_threshold" {
  description = "Health check healthy threshold for ALB target group"
  type        = number
  default     = 5
}

variable "alb_health_check_unhealthy_threshold" {
  description = "Health check unhealthy threshold for ALB target group"
  type        = number
  default     = 2
}

variable "alb_health_check_matcher" {
  description = "Health check matcher for ALB target group"
  type        = string
  default     = "200"
}

variable "alb_health_check_grace_period" {
  description = "Health check grace period for ECS service with ALB (seconds)"
  type        = number
  default     = 0
}