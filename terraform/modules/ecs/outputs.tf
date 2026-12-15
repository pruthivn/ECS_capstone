output "cluster_id" {
  description = "ID/ARN of the ECS cluster."
  value       = aws_ecs_cluster.this.id
}

output "cluster_name" {
  description = "Name of the ECS cluster."
  value       = aws_ecs_cluster.this.name
}

output "service_names" {
  description = "Map of logical service key to ECS service name."
  value       = { for k, svc in aws_ecs_service.service : k => svc.name }
}

output "task_definition_families" {
  description = "Map of logical service key to ECS task definition family."
  value       = { for k, td in aws_ecs_task_definition.service : k => td.family }
}
