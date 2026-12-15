output "execution_role_arn" {
  description = "ARN of the ECS task execution role."
  value       = aws_iam_role.ecs_execution.arn
}

output "task_role_arns" {
  description = "Map of service name to ECS task role ARN."
  value       = { for k, role in aws_iam_role.ecs_task : k => role.arn }
}
