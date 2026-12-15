variable "project_name" {
  description = "Project prefix for resource naming."
  type        = string
}

variable "environment" {
  description = "Deployment environment (prod)."
  type        = string
}

variable "alb_arn_suffix" {
  description = "ALB ARN suffix for CloudWatch metrics."
  type        = string
}

variable "target_group_arn_suffixes" {
  description = "Map of service name to ALB target group ARN suffix."
  type        = map(string)
}

variable "ecs_cluster_name" {
  description = "Name of the ECS cluster."
  type        = string
}

variable "ecs_service_names" {
  description = "Map of logical service name to ECS service name."
  type        = map(string)
}

variable "log_group_names" {
  description = "Map of logical service name to CloudWatch Log Group name."
  type        = map(string)
}

variable "alert_email" {
  description = "Optional email address to subscribe to the CloudWatch SNS alerts topic."
  type        = string
  default     = ""
}

variable "error_rate_threshold_percent" {
  description = "HTTP 5xx error rate percentage threshold."
  type        = number
  default     = 5
}

variable "p99_latency_threshold_seconds" {
  description = "ALB p99 response latency threshold in seconds."
  type        = number
  default     = 1.5
}

variable "cpu_threshold_percent" {
  description = "ECS CPU utilization alarm threshold percentage."
  type        = number
  default     = 80
}

variable "memory_threshold_percent" {
  description = "ECS Memory utilization alarm threshold percentage."
  type        = number
  default     = 80
}
