output "sns_topic_arn" {
  description = "ARN of the CloudWatch Alerts SNS topic."
  value       = aws_sns_topic.alerts.arn
}

output "dashboard_name" {
  description = "Name of the CloudWatch overview dashboard."
  value       = aws_cloudwatch_dashboard.main.dashboard_name
}

output "composite_alarm_name" {
  description = "Name of the overall production composite alarm."
  value       = aws_cloudwatch_composite_alarm.service_health.alarm_name
}
