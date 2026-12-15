terraform {
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Configured dynamically via -backend-config=backend.hcl or GitHub Actions flags
  backend "s3" {
    encrypt              = true
    use_lockfile         = true
    workspace_key_prefix = "workspaces"
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      Workspace   = terraform.workspace
      ManagedBy   = "Terraform"
    }
  }
}

locals {
  name_prefix = "${var.project_name}-${var.environment}"

  alb_services = {
    for k, svc in var.services : k => {
      short_name    = svc.short_name
      port          = svc.port
      path_patterns = svc.path_patterns
      priority      = svc.priority
      health_path   = svc.health_path
    }
  }

  ecs_services = {
    for k, svc in var.services : k => {
      port          = svc.port
      cpu           = svc.cpu
      memory        = svc.memory
      desired_count = svc.desired_count
      min_capacity  = svc.min_capacity
      max_capacity  = svc.max_capacity
      image_tag     = svc.image_tag
    }
  }
}

# -----------------------------------------------------------------------------
# CloudWatch Log Groups for ECS Containers
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "ecs" {
  for_each = var.services

  name              = "/ecs/${local.name_prefix}/${each.key}"
  retention_in_days = var.log_retention_days

  tags = {
    Name    = "${local.name_prefix}-${each.key}-logs"
    Service = each.key
  }
}

# -----------------------------------------------------------------------------
# Core Prod Infrastructure Modules
# -----------------------------------------------------------------------------
module "networking" {
  source = "../../modules/networking"

  project_name            = var.project_name
  environment             = var.environment
  vpc_cidr                = var.vpc_cidr
  availability_zones      = var.availability_zones
  public_subnet_cidrs     = var.public_subnet_cidrs
  private_subnet_cidrs    = var.private_subnet_cidrs
  single_nat_gateway      = var.single_nat_gateway
  flow_log_retention_days = var.log_retention_days
}

module "ecr" {
  source = "../../modules/ecr"

  project_name  = var.project_name
  environment   = var.environment
  service_names = keys(var.services)
  force_delete  = var.ecr_force_delete
}

module "iam" {
  source = "../../modules/iam"

  project_name        = var.project_name
  environment         = var.environment
  service_names       = keys(var.services)
  ecr_repository_arns = module.ecr.repository_arns
  log_group_arns      = { for k, lg in aws_cloudwatch_log_group.ecs : k => lg.arn }
  enable_ecs_exec     = var.enable_ecs_exec
}

module "alb" {
  source = "../../modules/alb"

  project_name               = var.project_name
  environment                = var.environment
  vpc_id                     = module.networking.vpc_id
  public_subnet_ids          = module.networking.public_subnet_ids
  allowed_ingress_cidrs      = var.allowed_ingress_cidrs
  acm_certificate_arn        = var.acm_certificate_arn
  enable_deletion_protection = var.alb_deletion_protection
  services                   = local.alb_services
}

module "ecs" {
  source = "../../modules/ecs"

  project_name          = var.project_name
  environment           = var.environment
  vpc_id                = module.networking.vpc_id
  private_subnet_ids    = module.networking.private_subnet_ids
  alb_security_group_id = module.alb.alb_security_group_id
  execution_role_arn    = module.iam.execution_role_arn
  task_role_arns        = module.iam.task_role_arns
  ecr_repository_urls   = module.ecr.repository_urls
  log_group_names       = { for k, lg in aws_cloudwatch_log_group.ecs : k => lg.name }
  target_group_arns     = module.alb.target_group_arns
  enable_ecs_exec       = var.enable_ecs_exec
  services              = local.ecs_services

  depends_on = [module.alb, module.iam]
}

module "monitoring" {
  source = "../../modules/monitoring"

  project_name              = var.project_name
  environment               = var.environment
  alb_arn_suffix            = module.alb.alb_arn_suffix
  target_group_arn_suffixes = module.alb.target_group_arn_suffixes
  ecs_cluster_name          = module.ecs.cluster_name
  ecs_service_names         = module.ecs.service_names
  log_group_names           = { for k, lg in aws_cloudwatch_log_group.ecs : k => lg.name }
  alert_email               = var.alert_email
}
