variable "aws_region" {
  description = "AWS region for Terraform state backend and prod deployment."
  type        = string
  default     = "ap-south-2"
}

variable "project_name" {
  description = "Project prefix for resource naming."
  type        = string
  default     = "ecs-capstone"
}

variable "github_repository" {
  description = "GitHub repository in 'owner/repo' format allowed to assume OIDC roles."
  type        = string

  validation {
    condition     = can(regex("^[^/]+/[^/]+$", var.github_repository))
    error_message = "github_repository must be in 'owner/repo' format."
  }
}

variable "github_repository_with_ids" {
  description = "Optional 'owner@owner_id/repo@repo_id' string when GitHub OIDC custom subject claims include numeric IDs."
  type        = string
  default     = ""
}

variable "create_oidc_provider" {
  description = "Set to false if the AWS account already has an IAM OIDC provider for token.actions.githubusercontent.com."
  type        = bool
  default     = true
}

variable "state_bucket_name" {
  description = "Optional custom S3 bucket name for Terraform state. Leave empty to auto-generate."
  type        = string
  default     = ""
}
