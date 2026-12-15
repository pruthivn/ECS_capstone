aws_region              = "ap-south-2"
project_name            = "ecs-capstone"
environment             = "prod"
vpc_cidr                = "10.0.0.0/16"
availability_zones      = ["ap-south-2a", "ap-south-2b"]
public_subnet_cidrs     = ["10.0.1.0/24", "10.0.2.0/24"]
private_subnet_cidrs    = ["10.0.11.0/24", "10.0.12.0/24"]
single_nat_gateway      = true
allowed_ingress_cidrs   = ["0.0.0.0/0"]
alb_deletion_protection = false
ecr_force_delete        = false
enable_ecs_exec         = false
log_retention_days      = 30

services = {
  patient-service = {
    short_name    = "patient"
    port          = 3000
    path_patterns = ["/patients", "/patients/*"]
    priority      = 10
    health_path   = "/health"
    cpu           = 256
    memory        = 512
    desired_count = 2
    min_capacity  = 2
    max_capacity  = 6
    image_tag     = "initial"
  }
  appointment-service = {
    short_name    = "appt"
    port          = 3001
    path_patterns = ["/appointments", "/appointments/*"]
    priority      = 20
    health_path   = "/health"
    cpu           = 256
    memory        = 512
    desired_count = 2
    min_capacity  = 2
    max_capacity  = 6
    image_tag     = "initial"
  }
}
