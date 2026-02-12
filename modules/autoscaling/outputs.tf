# Autoscaling Module Outputs

output "autoscaling_target_id" {
  description = "ID of the autoscaling target"
  value       = aws_appautoscaling_target.this.id
}

output "scale_out_policy_arn" {
  description = "ARN of the scale out policy"
  value       = aws_appautoscaling_policy.scale_out.arn
}

output "scale_in_policy_arn" {
  description = "ARN of the scale in policy"
  value       = aws_appautoscaling_policy.scale_in.arn
}

output "scale_out_alarm_id" {
  description = "ID of the scale out CloudWatch alarm"
  value       = var.enable_sqs_scaling ? aws_cloudwatch_metric_alarm.scale_out[0].id : null
}

output "scale_in_alarm_id" {
  description = "ID of the scale in CloudWatch alarm"
  value       = var.enable_sqs_scaling ? aws_cloudwatch_metric_alarm.scale_in[0].id : null
}

output "scale_out_alarm_arn" {
  description = "ARN of the scale out CloudWatch alarm"
  value       = var.enable_sqs_scaling ? aws_cloudwatch_metric_alarm.scale_out[0].arn : null
}

output "scale_in_alarm_arn" {
  description = "ARN of the scale in CloudWatch alarm"
  value       = var.enable_sqs_scaling ? aws_cloudwatch_metric_alarm.scale_in[0].arn : null
}
