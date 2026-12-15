output "state_bucket_name" {
  description = "S3 bucket name for Terraform remote state."
  value       = aws_s3_bucket.tfstate.bucket
}

output "github_plan_role_arn" {
  description = "IAM Role ARN for GitHub Actions pull request terraform plan (set as AWS_PLAN_ROLE_ARN repository variable)."
  value       = aws_iam_role.github_plan.arn
}

output "github_deploy_role_arn" {
  description = "IAM Role ARN for GitHub Actions main branch apply & ECS deploy (set as AWS_DEPLOY_ROLE_ARN repository variable)."
  value       = aws_iam_role.github_deploy.arn
}

output "backend_config_example" {
  description = "Content for backend.hcl or GitHub repository variables."
  value       = <<-EOT
    bucket       = "${aws_s3_bucket.tfstate.bucket}"
    key          = "ecs-capstone/terraform.tfstate"
    region       = "${var.aws_region}"
    encrypt      = true
    use_lockfile = true
  EOT
}
