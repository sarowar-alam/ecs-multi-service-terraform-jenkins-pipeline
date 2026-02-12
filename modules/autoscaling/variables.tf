# Autoscaling Module Variables

variable "service_name" {
  description = "Name of the ECS service to scale"
  type        = string
}

variable "cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
}

variable "min_capacity" {
  description = "Minimum number of tasks"
  type        = number
  default     = 1

  validation {
    condition     = var.min_capacity >= 0
    error_message = "Minimum capacity must be non-negative."
  }
}

variable "max_capacity" {
  description = "Maximum number of tasks"
  type        = number
  default     = 10

  validation {
    condition     = var.max_capacity > 0
    error_message = "Maximum capacity must be positive."
  }
}

variable "enable_sqs_scaling" {
  description = "Enable scaling based on SQS metrics"
  type        = bool
  default     = true
}

# Scale Out Configuration
variable "scale_out_adjustment_type" {
  description = "Adjustment type for scale out policy"
  type        = string
  default     = "ChangeInCapacity"

  validation {
    condition     = contains(["ChangeInCapacity", "PercentChangeInCapacity", "ExactCapacity"], var.scale_out_adjustment_type)
    error_message = "Adjustment type must be ChangeInCapacity, PercentChangeInCapacity, or ExactCapacity."
  }
}

variable "scale_out_cooldown" {
  description = "Cooldown period in seconds after scale out"
  type        = number
  default     = 300

  validation {
    condition     = var.scale_out_cooldown >= 0
    error_message = "Cooldown must be non-negative."
  }
}

variable "scale_out_step_adjustments" {
  description = "Step adjustments for scale out policy"
  type = list(object({
    metric_interval_lower_bound = optional(number)
    metric_interval_upper_bound = optional(number)
    scaling_adjustment          = number
  }))
  default = [
    {
      metric_interval_lower_bound = 0
      metric_interval_upper_bound = null
      scaling_adjustment          = 1
    }
  ]
}

# Scale In Configuration
variable "scale_in_adjustment_type" {
  description = "Adjustment type for scale in policy"
  type        = string
  default     = "ChangeInCapacity"

  validation {
    condition     = contains(["ChangeInCapacity", "PercentChangeInCapacity", "ExactCapacity"], var.scale_in_adjustment_type)
    error_message = "Adjustment type must be ChangeInCapacity, PercentChangeInCapacity, or ExactCapacity."
  }
}

variable "scale_in_cooldown" {
  description = "Cooldown period in seconds after scale in"
  type        = number
  default     = 300

  validation {
    condition     = var.scale_in_cooldown >= 0
    error_message = "Cooldown must be non-negative."
  }
}

variable "scale_in_step_adjustments" {
  description = "Step adjustments for scale in policy"
  type = list(object({
    metric_interval_lower_bound = optional(number)
    metric_interval_upper_bound = optional(number)
    scaling_adjustment          = number
  }))
  default = [
    {
      metric_interval_lower_bound = null
      metric_interval_upper_bound = 0
      scaling_adjustment          = -1
    }
  ]
}

# CloudWatch Alarm Configuration
variable "metric_name" {
  description = "CloudWatch metric name"
  type        = string
  default     = "ApproximateNumberOfMessagesVisible"
}

variable "metric_namespace" {
  description = "CloudWatch metric namespace"
  type        = string
  default     = "AWS/SQS"
}

variable "alarm_period" {
  description = "Period in seconds for metric evaluation"
  type        = number
  default     = 60

  validation {
    condition     = var.alarm_period > 0 && var.alarm_period % 60 == 0
    error_message = "Alarm period must be a positive multiple of 60."
  }
}

variable "alarm_statistic" {
  description = "Statistic for metric evaluation"
  type        = string
  default     = "Average"

  validation {
    condition     = contains(["Average", "Sum", "Minimum", "Maximum", "SampleCount"], var.alarm_statistic)
    error_message = "Statistic must be Average, Sum, Minimum, Maximum, or SampleCount."
  }
}

variable "scale_out_threshold" {
  description = "Threshold for scaling out"
  type        = number
}

variable "scale_out_comparison_operator" {
  description = "Comparison operator for scale out alarm"
  type        = string
  default     = "GreaterThanThreshold"

  validation {
    condition = contains([
      "GreaterThanOrEqualToThreshold",
      "GreaterThanThreshold",
      "LessThanThreshold",
      "LessThanOrEqualToThreshold"
    ], var.scale_out_comparison_operator)
    error_message = "Must be a valid CloudWatch comparison operator."
  }
}

variable "scale_out_evaluation_periods" {
  description = "Number of periods to evaluate for scale out"
  type        = number
  default     = 1

  validation {
    condition     = var.scale_out_evaluation_periods > 0
    error_message = "Evaluation periods must be positive."
  }
}

variable "scale_in_threshold" {
  description = "Threshold for scaling in"
  type        = number
}

variable "scale_in_comparison_operator" {
  description = "Comparison operator for scale in alarm"
  type        = string
  default     = "LessThanOrEqualToThreshold"

  validation {
    condition = contains([
      "GreaterThanOrEqualToThreshold",
      "GreaterThanThreshold",
      "LessThanThreshold",
      "LessThanOrEqualToThreshold"
    ], var.scale_in_comparison_operator)
    error_message = "Must be a valid CloudWatch comparison operator."
  }
}

variable "scale_in_evaluation_periods" {
  description = "Number of periods to evaluate for scale in"
  type        = number
  default     = 1

  validation {
    condition     = var.scale_in_evaluation_periods > 0
    error_message = "Evaluation periods must be positive."
  }
}

variable "alarm_dimensions" {
  description = "Dimensions for CloudWatch alarms"
  type        = map(string)
  default     = {}
}

variable "treat_missing_data" {
  description = "How to treat missing data"
  type        = string
  default     = "notBreaching"

  validation {
    condition     = contains(["missing", "ignore", "breaching", "notBreaching"], var.treat_missing_data)
    error_message = "Must be one of: missing, ignore, breaching, notBreaching."
  }
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
