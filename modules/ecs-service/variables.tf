# ECS Service Module Variables

variable "service_name" {
  description = "Name of the ECS service and task definition family"
  type        = string

  validation {
    condition     = length(var.service_name) > 0 && length(var.service_name) <= 255
    error_message = "Service name must be between 1 and 255 characters."
  }
}

variable "cluster_id" {
  description = "ID of the ECS cluster where the service will be deployed"
  type        = string
}

variable "desired_count" {
  description = "Desired number of tasks to run in the service"
  type        = number
  default     = 1

  validation {
    condition     = var.desired_count >= 0
    error_message = "Desired count must be a non-negative number."
  }
}

variable "cpu" {
  description = "CPU units for the task (1024 = 1 vCPU)"
  type        = number

  validation {
    condition     = contains([256, 512, 1024, 2048, 4096, 8192, 16384], var.cpu)
    error_message = "CPU must be a valid Fargate CPU value: 256, 512, 1024, 2048, 4096, 8192, or 16384."
  }
}

variable "memory" {
  description = "Memory for the task in MiB"
  type        = number

  validation {
    condition     = var.memory >= 512
    error_message = "Memory must be at least 512 MiB."
  }
}

variable "use_env_file" {
  description = "Whether to use environment file from S3"
  type        = bool
  default     = false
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

variable "env_file" {
  description = "S3 ARN of the environment file"
  type        = string
  default     = null
}

variable "environment_variables" {
  description = "Environment variables for the container"
  type = list(object({
    name  = string
    value = string
  }))
  default = []
}

variable "port_mappings" {
  description = "Port mappings for the container"
  type = list(object({
    containerPort = number
    hostPort      = number
    protocol      = string
  }))
  default = []
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "task_role_arn" {
  description = "ARN of the IAM role for the task"
  type        = string
}

variable "execution_role_arn" {
  description = "ARN of the IAM role for task execution"
  type        = string
}

variable "security_group_ids" {
  description = "List of security group IDs for the ECS service"
  type        = list(string)
}

variable "subnet_ids" {
  description = "List of subnet IDs for the ECS service"
  type        = list(string)
}

variable "assign_public_ip" {
  description = "Assign a public IP address to the ENI"
  type        = bool
  default     = false
}

variable "platform_version" {
  description = "Fargate platform version"
  type        = string
  default     = "LATEST"
}

variable "enable_execute_command" {
  description = "Enable ECS Exec for debugging"
  type        = bool
  default     = true
}

variable "deployment_maximum_percent" {
  description = "Upper limit on the number of tasks running during deployment"
  type        = number
  default     = 200

  validation {
    condition     = var.deployment_maximum_percent >= 100
    error_message = "Deployment maximum percent must be at least 100."
  }
}

variable "deployment_minimum_healthy_percent" {
  description = "Lower limit on the number of tasks that must remain healthy during deployment"
  type        = number
  default     = 100

  validation {
    condition     = var.deployment_minimum_healthy_percent >= 0
    error_message = "Deployment minimum healthy percent must be non-negative."
  }
}

variable "health_check_grace_period_seconds" {
  description = "Seconds to ignore failing health checks after task start"
  type        = number
  default     = 0
}

variable "capacity_provider_strategies" {
  description = "Capacity provider strategies for the service"
  type = list(object({
    base              = number
    capacity_provider = string
    weight            = number
  }))
  default = [
    {
      base              = 0
      capacity_provider = "FARGATE_SPOT"
      weight            = 1
    }
  ]
}

variable "enable_deployment_circuit_breaker" {
  description = "Enable deployment circuit breaker"
  type        = bool
  default     = false
}

variable "enable_deployment_rollback" {
  description = "Enable automatic rollback on deployment failure"
  type        = bool
  default     = false
}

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

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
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

  validation {
    condition     = contains(["HTTP", "HTTPS"], var.alb_protocol)
    error_message = "Protocol must be HTTP or HTTPS."
  }
}

variable "alb_container_port" {
  description = "Container port to expose for ALB traffic"
  type        = number
  default     = null
}

variable "alb_health_check" {
  description = "Health check configuration for ALB target group"
  type = object({
    path                = string
    interval            = number
    timeout             = number
    healthy_threshold   = number
    unhealthy_threshold = number
    matcher             = string
  })
  default = {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 5
    unhealthy_threshold = 2
    matcher             = "200"
  }
}

variable "alb_health_check_grace_period" {
  description = "Health check grace period for ECS service with ALB (seconds)"
  type        = number
  default     = 0
}