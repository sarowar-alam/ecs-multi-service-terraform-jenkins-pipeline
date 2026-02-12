# Root Module Outputs

output "ecs_service_id" {
  description = "ID of the ECS service"
  value       = module.ecs_service.service_id
}

output "ecs_service_name" {
  description = "Name of the ECS service"
  value       = module.ecs_service.service_name
}

output "ecs_service_arn" {
  description = "ARN of the ECS service"
  value       = module.ecs_service.service_arn
}

output "task_definition_arn" {
  description = "Full ARN of the task definition"
  value       = module.ecs_service.task_definition_arn
}

output "task_definition_family" {
  description = "Family of the task definition"
  value       = module.ecs_service.task_definition_family
}

output "task_definition_revision" {
  description = "Revision number of the task definition"
  value       = module.ecs_service.task_definition_revision
}

output "log_group_name" {
  description = "Name of the CloudWatch log group"
  value       = module.ecs_service.log_group_name
}

output "log_group_arn" {
  description = "ARN of the CloudWatch log group"
  value       = module.ecs_service.log_group_arn
}

output "autoscaling_target_id" {
  description = "ID of the autoscaling target"
  value       = var.enable_autoscaling ? module.autoscaling[0].autoscaling_target_id : null
}

output "scale_out_policy_arn" {
  description = "ARN of the scale out policy"
  value       = var.enable_autoscaling ? module.autoscaling[0].scale_out_policy_arn : null
}

output "scale_in_policy_arn" {
  description = "ARN of the scale in policy"
  value       = var.enable_autoscaling ? module.autoscaling[0].scale_in_policy_arn : null
}

output "scale_out_alarm_id" {
  description = "ID of the scale out CloudWatch alarm"
  value       = var.enable_autoscaling ? module.autoscaling[0].scale_out_alarm_id : null
}

output "scale_in_alarm_id" {
  description = "ID of the scale in CloudWatch alarm"
  value       = var.enable_autoscaling ? module.autoscaling[0].scale_in_alarm_id : null
}
