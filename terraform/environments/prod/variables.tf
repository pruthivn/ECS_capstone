variable "aws_region" {
  description = "AWS region for production resources."
  type        = string
  default     = "ap-south-2"
}

variable "project_name" {
  description = "Project prefix for all AWS resources."
  type        = string
  default     = "ecs-capstone"
}

variable "environment" {
  description = "Target environment (strictly prod-only per capstone requirement)."
  type        = string
  default     = "prod"

  validation {
    condition     = var.environment == "prod"
    error_message = "Only the 'prod' environment is supported in this deployment."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the production VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Pinned availability zones for production subnets."
  type        = list(string)
  default     = ["ap-south-2a", "ap-south-2b"]
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDRs across two AZs."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "Private subnet CIDRs across two AZs."
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "single_nat_gateway" {
  description = "Single NAT Gateway (true saves cost; false provisions one per AZ)."
  type        = bool
  default     = true
}

variable "allowed_ingress_cidrs" {
  description = "CIDRs permitted to access the ALB."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "acm_certificate_arn" {
  description = "Optional ACM certificate ARN for HTTPS listener on the ALB."
  type        = string
  default     = ""
}

variable "alb_deletion_protection" {
  description = "Protect ALB from accidental deletion."
  type        = bool
  default     = false
}

variable "ecr_force_delete" {
  description = "Allow deleting non-empty ECR repositories on destroy."
  type        = bool
  default     = false
}

variable "enable_ecs_exec" {
  description = "Enable ECS Exec on Fargate services."
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "CloudWatch Log Group retention in days."
  type        = number
  default     = 30
}

variable "alert_email" {
  description = "Optional email address for CloudWatch SNS alert notifications."
  type        = string
  default     = ""
}

variable "services" {
  description = "Microservices deployed to ECS Fargate behind the ALB."
  type = map(object({
    short_name    = string
    port          = number
    path_patterns = list(string)
    priority      = number
    health_path   = string
    cpu           = number
    memory        = number
    desired_count = number
    min_capacity  = number
    max_capacity  = number
    image_tag     = string
  }))
}
