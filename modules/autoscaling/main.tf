# ECS Autoscaling Module
# This module creates autoscaling configuration for ECS services based on SQS queue depth

resource "aws_appautoscaling_target" "this" {
  max_capacity       = var.max_capacity
  min_capacity       = var.min_capacity
  resource_id        = "service/${var.cluster_name}/${var.service_name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

resource "aws_appautoscaling_policy" "scale_out" {
  name               = "${var.service_name}-scale-out"
  policy_type        = "StepScaling"
  resource_id        = aws_appautoscaling_target.this.resource_id
  scalable_dimension = aws_appautoscaling_target.this.scalable_dimension
  service_namespace  = aws_appautoscaling_target.this.service_namespace

  step_scaling_policy_configuration {
    adjustment_type         = var.scale_out_adjustment_type
    cooldown                = var.scale_out_cooldown
    metric_aggregation_type = "Average"

    dynamic "step_adjustment" {
      for_each = var.scale_out_step_adjustments
      content {
        metric_interval_lower_bound = step_adjustment.value.metric_interval_lower_bound
        metric_interval_upper_bound = step_adjustment.value.metric_interval_upper_bound
        scaling_adjustment          = step_adjustment.value.scaling_adjustment
      }
    }
  }
}

resource "aws_appautoscaling_policy" "scale_in" {
  name               = "${var.service_name}-scale-in"
  policy_type        = "StepScaling"
  resource_id        = aws_appautoscaling_target.this.resource_id
  scalable_dimension = aws_appautoscaling_target.this.scalable_dimension
  service_namespace  = aws_appautoscaling_target.this.service_namespace

  step_scaling_policy_configuration {
    adjustment_type         = var.scale_in_adjustment_type
    cooldown                = var.scale_in_cooldown
    metric_aggregation_type = "Average"

    dynamic "step_adjustment" {
      for_each = var.scale_in_step_adjustments
      content {
        metric_interval_lower_bound = step_adjustment.value.metric_interval_lower_bound
        metric_interval_upper_bound = step_adjustment.value.metric_interval_upper_bound
        scaling_adjustment          = step_adjustment.value.scaling_adjustment
      }
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "scale_out" {
  count = var.enable_sqs_scaling ? 1 : 0

  alarm_name          = "${var.service_name}-sqs-high"
  comparison_operator = var.scale_out_comparison_operator
  evaluation_periods  = var.scale_out_evaluation_periods
  metric_name         = var.metric_name
  namespace           = var.metric_namespace
  period              = var.alarm_period
  statistic           = var.alarm_statistic
  threshold           = var.scale_out_threshold
  actions_enabled     = true
  alarm_actions       = [aws_appautoscaling_policy.scale_out.arn]
  alarm_description   = "Scale out when ${var.metric_name} exceeds ${var.scale_out_threshold}"
  treat_missing_data  = var.treat_missing_data

  dimensions = var.alarm_dimensions

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "scale_in" {
  count = var.enable_sqs_scaling ? 1 : 0

  alarm_name          = "${var.service_name}-sqs-low"
  comparison_operator = var.scale_in_comparison_operator
  evaluation_periods  = var.scale_in_evaluation_periods
  metric_name         = var.metric_name
  namespace           = var.metric_namespace
  period              = var.alarm_period
  statistic           = var.alarm_statistic
  threshold           = var.scale_in_threshold
  actions_enabled     = true
  alarm_actions       = [aws_appautoscaling_policy.scale_in.arn]
  alarm_description   = "Scale in when ${var.metric_name} is below ${var.scale_in_threshold}"
  treat_missing_data  = var.treat_missing_data

  dimensions = var.alarm_dimensions

  tags = var.tags
}
