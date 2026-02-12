terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = local.common_tags
  }
}

# Local values for reusable configuration
locals {
  # Common resource tags
  common_tags = {
    Name        = var.ecs_service_name
    Environment = var.tag_environment
    System      = var.tag_system
    Owner       = var.tag_owner
    CostApp     = var.cost_app
    CostUnit    = var.tag_company
    Client      = var.tag_company
    ManagedBy   = "Terraform"
  }

  # Parse subnet IDs from comma-separated string
  subnet_ids = split(",", var.subnet_names)

  # Execution role ARN with fallback
  execution_role_arn = coalesce(
    var.execution_role_arn,
    "arn:aws:iam::AWS-ACCOUNT-ID:role/ecsTaskExecutionRole"
  )
}

# ECS Service Module
module "ecs_service" {
  source = "./modules/ecs-service"

  service_name       = var.ecs_service_name
  cluster_id         = var.ecs_cluster_id
  cpu                = var.cpuSize
  memory             = var.memorySize
  image_uri          = var.image_uri
  env_file           = var.env_file
  use_env_file       = var.use_env_file
  region             = var.region
  task_role_arn      = var.iam_task_role_arn
  execution_role_arn = local.execution_role_arn

  enable_ephemeral_storage   = var.enable_ephemeral_storage
  ephemeral_storage_size_gib = var.ephemeral_storage_size_gib

  security_group_ids = [var.sg_name]
  subnet_ids         = local.subnet_ids

  enable_execute_command            = var.enable_execute_command
  enable_deployment_circuit_breaker = var.deployment_circuit_breaker
  enable_deployment_rollback        = var.deployment_circuit_breaker
  log_retention_days                = var.log_retention_days

  # ALB Configuration (conditionally passed)
  enable_load_balancer = var.enable_load_balancer
  alb_listener_arn     = var.alb_listener_arn
  alb_vpc_id           = var.alb_vpc_id
  alb_host_header      = var.alb_host_header
  alb_target_port      = var.alb_target_port
  alb_protocol         = var.alb_protocol
  alb_container_port   = var.alb_container_port
  
  alb_health_check = {
    path                = var.alb_health_check_path
    interval            = var.alb_health_check_interval
    timeout             = var.alb_health_check_timeout
    healthy_threshold   = var.alb_health_check_healthy_threshold
    unhealthy_threshold = var.alb_health_check_unhealthy_threshold
    matcher             = var.alb_health_check_matcher
  }
  
  alb_health_check_grace_period = var.alb_health_check_grace_period

  # Port mappings for ALB-enabled services
  port_mappings = var.enable_load_balancer && var.alb_container_port != null ? [
    {
      containerPort = var.alb_container_port
      hostPort      = var.alb_container_port
      protocol      = "tcp"
    }
  ] : []

  tags = local.common_tags
}

# Autoscaling Module
module "autoscaling" {
  source = "./modules/autoscaling"
  count  = var.enable_autoscaling ? 1 : 0

  service_name = module.ecs_service.service_name
  cluster_name = var.ecs_cluster_name
  min_capacity = var.min_number_Instances
  max_capacity = var.max_number_Instances

  enable_sqs_scaling = true

  scale_out_threshold = var.threshold_num_messages
  scale_in_threshold  = var.threshold_num_messages

  alarm_dimensions = {
    QueueName = var.sqs_name
  }

  tags = local.common_tags

  depends_on = [module.ecs_service]
}
