variable "project_name" {
  description = "Project prefix for resource naming."
  type        = string
}

variable "environment" {
  description = "Deployment environment (prod)."
  type        = string
}

variable "service_names" {
  description = "Microservice names for ECR repositories."
  type        = list(string)
}

variable "force_delete" {
  description = "Allow deleting non-empty ECR repositories. Keep false in prod unless tearing down."
  type        = bool
  default     = false
}

variable "untagged_expiration_days" {
  description = "Number of days after which untagged images expire."
  type        = number
  default     = 7
}

variable "max_image_count" {
  description = "Maximum number of images to retain per repository."
  type        = number
  default     = 15
}
