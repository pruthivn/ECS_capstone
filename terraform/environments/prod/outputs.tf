output "vpc_id" {
  description = "Production VPC ID."
  value       = module.networking.vpc_id
}

output "alb_dns_name" {
  description = "Public DNS name of the Application Load Balancer."
  value       = module.alb.alb_dns_name
}

output "patient_service_url" {
  description = "Endpoint for Patient Service via ALB."
  value       = "http://${module.alb.alb_dns_name}/patients"
}

output "appointment_service_url" {
  description = "Endpoint for Appointment Service via ALB."
  value       = "http://${module.alb.alb_dns_name}/appointments"
}

output "ecr_repository_urls" {
  description = "ECR repository URLs for each microservice."
  value       = module.ecr.repository_urls
}

output "ecs_cluster_name" {
  description = "Production ECS cluster name."
  value       = module.ecs.cluster_name
}

output "ecs_service_names" {
  description = "Production ECS service names."
  value       = module.ecs.service_names
}

output "ecs_execution_role_arn" {
  description = "ECS task execution role ARN."
  value       = module.iam.execution_role_arn
}

output "ecs_task_role_arns" {
  description = "ECS task role ARNs per service."
  value       = module.iam.task_role_arns
}

output "cloudwatch_dashboard_name" {
  description = "CloudWatch Dashboard name."
  value       = module.monitoring.dashboard_name
}

output "alerts_sns_topic_arn" {
  description = "SNS Topic ARN for CloudWatch alarms."
  value       = module.monitoring.sns_topic_arn
}
