variable "project_name" {
  description = "Project prefix for resource naming."
  type        = string
}

variable "environment" {
  description = "Deployment environment (prod)."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where the ECS tasks security group is created."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for ECS tasks."
  type        = list(string)
}

variable "alb_security_group_id" {
  description = "Security group ID of the Application Load Balancer allowed to reach ECS tasks."
  type        = string
}

variable "execution_role_arn" {
  description = "ECS task execution role ARN."
  type        = string
}

variable "task_role_arns" {
  description = "Map of service name to ECS task role ARN."
  type        = map(string)
}

variable "ecr_repository_urls" {
  description = "Map of service name to ECR repository URL."
  type        = map(string)
}

variable "log_group_names" {
  description = "Map of service name to CloudWatch Log Group name."
  type        = map(string)
}

variable "target_group_arns" {
  description = "Map of service name to ALB Target Group ARN."
  type        = map(string)
}

variable "enable_ecs_exec" {
  description = "Enable ECS Exec for container debugging."
  type        = bool
  default     = false
}

variable "autoscaling_cpu_target" {
  description = "Target average CPU utilization percentage for ECS service auto scaling."
  type        = number
  default     = 70
}

variable "services" {
  description = "ECS service configurations."
  type = map(object({
    port          = number
    cpu           = number
    memory        = number
    desired_count = number
    min_capacity  = number
    max_capacity  = number
    image_tag     = string
  }))
}
