# ECS Service Module Outputs

output "service_id" {
  description = "ID of the ECS service"
  value       = aws_ecs_service.this.id
}

output "service_name" {
  description = "Name of the ECS service"
  value       = aws_ecs_service.this.name
}

output "service_arn" {
  description = "ARN of the ECS service"
  value       = aws_ecs_service.this.id
}

output "task_definition_arn" {
  description = "ARN of the task definition"
  value       = aws_ecs_task_definition.this.arn
}

output "task_definition_family" {
  description = "Family of the task definition"
  value       = aws_ecs_task_definition.this.family
}

output "task_definition_revision" {
  description = "Revision of the task definition"
  value       = aws_ecs_task_definition.this.revision
}

output "log_group_name" {
  description = "Name of the CloudWatch log group"
  value       = aws_cloudwatch_log_group.this.name
}

output "log_group_arn" {
  description = "ARN of the CloudWatch log group"
  value       = aws_cloudwatch_log_group.this.arn
}
# ALB Outputs (conditionally available)
output "target_group_arn" {
  description = "ARN of the ALB target group (if ALB is enabled)"
  value       = var.enable_load_balancer ? aws_alb_target_group.this[0].arn : null
}

output "target_group_name" {
  description = "Name of the ALB target group (if ALB is enabled)"
  value       = var.enable_load_balancer ? aws_alb_target_group.this[0].name : null
}

output "listener_rule_arn" {
  description = "ARN of the ALB listener rule (if ALB is enabled)"
  value       = var.enable_load_balancer ? aws_lb_listener_rule.this[0].arn : null
}