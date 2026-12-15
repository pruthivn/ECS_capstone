output "repository_urls" {
  description = "Map of service name to ECR repository URL."
  value       = { for k, repo in aws_ecr_repository.service : k => repo.repository_url }
}

output "repository_arns" {
  description = "Map of service name to ECR repository ARN."
  value       = { for k, repo in aws_ecr_repository.service : k => repo.arn }
}

output "repository_names" {
  description = "Map of service name to ECR repository name."
  value       = { for k, repo in aws_ecr_repository.service : k => repo.name }
}
