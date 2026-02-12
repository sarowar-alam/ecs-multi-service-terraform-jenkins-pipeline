# ECS Service Module
# This module creates an ECS service with task definition and CloudWatch logs

resource "aws_ecs_service" "this" {
  name = var.service_name

  cluster                            = var.cluster_id
  desired_count                      = var.desired_count
  deployment_maximum_percent         = var.deployment_maximum_percent
  deployment_minimum_healthy_percent = var.deployment_minimum_healthy_percent
  health_check_grace_period_seconds  = var.enable_load_balancer ? var.alb_health_check_grace_period : var.health_check_grace_period_seconds

  network_configuration {
    security_groups  = var.security_group_ids
    subnets          = var.subnet_ids
    assign_public_ip = var.assign_public_ip
  }

  platform_version = var.platform_version

  enable_execute_command = var.enable_execute_command
  scheduling_strategy    = "REPLICA"

  task_definition = aws_ecs_task_definition.this.arn

  dynamic "capacity_provider_strategy" {
    for_each = var.capacity_provider_strategies
    content {
      base              = capacity_provider_strategy.value.base
      capacity_provider = capacity_provider_strategy.value.capacity_provider
      weight            = capacity_provider_strategy.value.weight
    }
  }

  dynamic "load_balancer" {
    for_each = var.enable_load_balancer ? [1] : []
    content {
      target_group_arn = aws_alb_target_group.this[0].arn
      container_name   = var.service_name
      container_port   = var.alb_container_port
    }
  }

  deployment_circuit_breaker {
    enable   = var.enable_deployment_circuit_breaker
    rollback = var.enable_deployment_rollback
  }

  deployment_controller {
    type = "ECS"
  }

  tags                    = var.tags
  enable_ecs_managed_tags = true
  propagate_tags          = "SERVICE"

  lifecycle {
    ignore_changes = [desired_count]
  }

  depends_on = [
    aws_alb_target_group.this,
    aws_lb_listener_rule.this
  ]
}

resource "aws_ecs_task_definition" "this" {
  family                   = var.service_name
  requires_compatibilities = ["FARGATE"]
  task_role_arn            = var.task_role_arn
  execution_role_arn       = var.execution_role_arn
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  container_definitions    = jsonencode(local.container_definitions)

  dynamic "ephemeral_storage" {
    for_each = var.enable_ephemeral_storage ? [1] : []
    content {
      size_in_gib = var.ephemeral_storage_size_gib
    }
  }

  tags = var.tags
}

resource "aws_cloudwatch_log_group" "this" {
  name              = "/ecs/${var.service_name}"
  retention_in_days = var.log_retention_days

  tags = var.tags
}

locals {
  container_definitions = [
    {
      name  = var.service_name
      image = var.image_uri
      cpu   = 0

      environmentFiles = var.use_env_file && var.env_file != null ? [
        {
          value = var.env_file
          type  = "s3"
        }
      ] : []

      environment = var.environment_variables

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.this.name
          "awslogs-region"        = var.region
          "awslogs-stream-prefix" = "ecs"
        }
      }

      essential = true

      portMappings = var.port_mappings
    }
  ]
}
# ALB Target Group (conditionally created)
resource "aws_alb_target_group" "this" {
  count = var.enable_load_balancer ? 1 : 0

  name        = substr("tg-${var.service_name}", 0, 32)
  port        = var.alb_target_port
  protocol    = var.alb_protocol
  vpc_id      = var.alb_vpc_id
  target_type = "ip"

  health_check {
    path                = var.alb_health_check.path
    interval            = var.alb_health_check.interval
    timeout             = var.alb_health_check.timeout
    healthy_threshold   = var.alb_health_check.healthy_threshold
    unhealthy_threshold = var.alb_health_check.unhealthy_threshold
    matcher             = var.alb_health_check.matcher
  }

  tags = var.tags

  lifecycle {
    create_before_destroy = true
  }
}

# ALB Listener Rule (conditionally created)
resource "aws_lb_listener_rule" "this" {
  count = var.enable_load_balancer ? 1 : 0

  listener_arn = var.alb_listener_arn

  condition {
    host_header {
      values = [var.alb_host_header]
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_alb_target_group.this[0].arn
  }

  tags = var.tags
}