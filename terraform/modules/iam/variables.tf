variable "project_name" {
  description = "Project prefix for resource naming."
  type        = string
}

variable "environment" {
  description = "Deployment environment (prod)."
  type        = string
}

variable "service_names" {
  description = "Microservice names requiring task IAM roles."
  type        = list(string)
}

variable "ecr_repository_arns" {
  description = "Map of ECR repository ARNs allowed for ECS image pull."
  type        = map(string)
}

variable "log_group_arns" {
  description = "Map of CloudWatch Log Group ARNs allowed for ECS container logging."
  type        = map(string)
}

variable "enable_ecs_exec" {
  description = "Attach SSM Session Manager permissions to task roles when ECS Exec is enabled."
  type        = bool
  default     = false
}
