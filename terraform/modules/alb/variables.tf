variable "project_name" {
  description = "Project prefix for resource naming."
  type        = string
}

variable "environment" {
  description = "Deployment environment (prod)."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where ALB and security groups are created."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs across two AZs for the ALB."
  type        = list(string)
}

variable "allowed_ingress_cidrs" {
  description = "CIDR blocks permitted to access the ALB."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "acm_certificate_arn" {
  description = "Optional ACM certificate ARN to enable HTTPS (443) and HTTP->HTTPS redirect."
  type        = string
  default     = ""
}

variable "enable_deletion_protection" {
  description = "Enable ALB deletion protection."
  type        = bool
  default     = false
}

variable "services" {
  description = "Service routing and target group definitions."
  type = map(object({
    short_name    = string
    port          = number
    path_patterns = list(string)
    priority      = number
    health_path   = string
  }))
}
