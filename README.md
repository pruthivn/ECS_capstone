# Amazon ECS Prod-Only Capstone

Production-only deployment of two Node.js microservices (**Patient Service** and **Appointment Service**) on **Amazon ECS (AWS Fargate)** in **`ap-south-2`**, provisioned with modular **Terraform** (remote S3 state + native S3 lockfile), containerized with multi-stage **Dockerfiles**, monitored via **AWS CloudWatch**, and automated with **GitHub Actions (OIDC)**.

## Repository Structure

```text
ECS_capstone/
├── .github/workflows/
│   ├── terraform-ci.yml                 # PR: fmt, validate, tflint, Checkov, plan | main: apply
│   ├── app-ci.yml                       # PR/Push: SonarQube, npm test, Docker build, Trivy image scan
│   └── ecs-deploy.yml                   # main/manual: test, SonarQube, Trivy scan, ECR push, ECS deploy
├── .checkov.yaml                        # Checkov Terraform security policy configuration
├── .tflint.hcl                          # TFLint AWS ruleset configuration
├── sonar-project.properties             # SonarCloud project metadata & exclusions
├── docs/
│   ├── architecture.md                  # Mermaid architecture diagram & design/security decisions
│   └── monitoring.md                    # CloudWatch logs, metrics, alarms, dashboard & queries
├── ecs/
│   ├── patient-service-task-def.json    # Fargate task definition template for CI/CD
│   └── appointment-service-task-def.json
├── services/
│   ├── patient-service/                 # Node.js Express service (Port 3000) + Dockerfile + tests
│   └── appointment-service/             # Node.js Express service (Port 3001) + Dockerfile + tests
└── terraform/
    ├── bootstrap/                       # One-time S3 state bucket (native locking) and GitHub OIDC roles
    ├── modules/
    │   ├── networking/                  # VPC (2 AZs), public/private subnets, IGW, NAT, S3 endpoint, Flow Logs
    │   ├── ecr/                         # Immutable ECR repos + scan-on-push + lifecycle policies
    │   ├── iam/                         # Scoped ECS task execution role & per-service task roles
    │   ├── alb/                         # Public ALB, security groups, target groups, path-based routing
    │   ├── ecs/                         # ECS cluster (Container Insights), services, circuit breaker, autoscaling
    │   └── monitoring/                  # SNS topic, CloudWatch metric & composite alarms, dashboard
    └── environments/prod/               # Prod-only Terraform root module + prod workspace
```

## Architecture Summary

See [docs/architecture.md](docs/architecture.md) for the full Mermaid architecture diagram and security breakdown, and [docs/monitoring.md](docs/monitoring.md) for the CloudWatch logging, alarming, and dashboard guide.

- **Public Entry Point:** Application Load Balancer in two public subnets routes `/patients*` to `patient-service` (port `3000`) and `/appointments*` to `appointment-service` (port `3001`).
- **Compute:** ECS Fargate tasks run in two private subnets (`assign_public_ip = false`) across two availability zones in `ap-south-2` with auto scaling (`min=2`, `max=6`) and deployment circuit breaker rollback.
- **State Management (Prod Only):** S3 remote state (`encrypt = true`, `use_lockfile = true`, versioning, public access block) + `prod` workspace (`workspaces/prod/ecs-capstone/terraform.tfstate`).

---

## Setup & Deployment Instructions

### Prerequisites
- An AWS account (target region: `ap-south-2`) with permissions to create IAM, S3, VPC, ALB, ECR, ECS, and CloudWatch resources.
- A GitHub repository created from this workspace.
- [Terraform >= 1.11](https://developer.hashicorp.com/terraform/install) and [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) locally (or via AWS CloudShell) for the one-time bootstrap step.

### Step 1: Run One-Time Terraform Bootstrap
Provision the remote S3 state bucket (with native S3 state locking) and GitHub Actions OIDC IAM roles (`plan` role + `deploy` role):

```bash
cd terraform/bootstrap
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars and set github_repository = "<YOUR_GITHUB_USERNAME>/<YOUR_REPO_NAME>"
# Note: Set create_oidc_provider = false if your AWS account already has token.actions.githubusercontent.com registered.

terraform init
terraform apply
```

Record the Terraform outputs:
- `state_bucket_name`
- `github_plan_role_arn`
- `github_deploy_role_arn`

### Step 2: Configure GitHub Actions Secrets & Variables
In your GitHub repository, open **Settings → Secrets and variables → Actions**:

**Variables (`Actions → Variables`):**

| Variable Name | Value |
|---|---|
| `AWS_REGION` | `ap-south-2` |
| `AWS_PLAN_ROLE_ARN` | `<github_plan_role_arn>` from Step 1 |
| `AWS_DEPLOY_ROLE_ARN` | `<github_deploy_role_arn>` from Step 1 |
| `TF_STATE_BUCKET` | `<state_bucket_name>` from Step 1 |
| `SONAR_ORGANIZATION` | *(Optional)* Override `sonar.organization` in `sonar-project.properties` |

**Secrets (`Actions → Secrets`):**

| Secret Name | Value |
|---|---|
| `SONAR_TOKEN` | *(Optional, required for SonarCloud)* Authentication token from SonarCloud (if unset, the SonarQube job warns and skips cleanly) |

*(Optional)* Under **Settings → Environments → `production`**, add required reviewers if you want manual approval before production Terraform applies and ECS deployments.

### Step 3: Push to GitHub & Provision Prod Infrastructure
1. Initialize git, commit, and push to `main`:
   ```bash
   git init -b main
   git add .
   git commit -m "feat: prod-only ECS capstone infrastructure and microservices"
   git remote add origin https://github.com/<YOUR_GITHUB_USERNAME>/<YOUR_REPO_NAME>.git
   git push -u origin main
   ```
2. On push to `main`, **Terraform IaC (Prod)** (`terraform-ci.yml`) runs `fmt`, `validate`, `tflint`, and **Checkov** (`checkov -d terraform --framework terraform --config-file .checkov.yaml`), selects the `prod` workspace, and runs `terraform apply` to create the VPC, ECR repositories, IAM roles, ALB, ECS cluster/services, and CloudWatch monitoring.
3. For future Terraform changes, open a Pull Request to trigger `terraform plan` (gated on `lint-and-validate` + `terraform-checkov`) with an automatic plan comment on the PR; merging to `main` applies the plan.

### Step 4: Build, Scan, Push & Deploy Microservices via GitHub Actions
Once Terraform has provisioned the ECR repositories and ECS cluster:
- Run the **Build, Scan, Push ECR & Deploy to ECS (Prod)** (`ecs-deploy.yml`) workflow via **Actions → Run workflow** (or push any change under `services/` or `ecs/` to `main`).
- The workflow runs unit tests, executes the **SonarQube** scan, builds both Docker images, runs a blocking **Trivy** image vulnerability scan (`CRITICAL,HIGH`, ignoring unfixed CVEs), pushes immutable commit-SHA tags to ECR, renders the ECS task definitions, and deploys rolling updates to `ecs-capstone-prod-cluster` waiting for service stability.

### Step 5: Verify Production Endpoints
Retrieve the ALB DNS name from Terraform outputs (in the GitHub Actions job summary or via `aws elbv2 describe-load-balancers --region ap-south-2`):

```bash
ALB_DNS="<your-alb-dns-name>"

# ALB & microservice health checks
curl -s "http://${ALB_DNS}/health"
curl -s "http://${ALB_DNS}/patients/health"
curl -s "http://${ALB_DNS}/appointments/health"

# Patient Service endpoints
curl -s "http://${ALB_DNS}/patients"
curl -s -X POST "http://${ALB_DNS}/patients" \
  -H "Content-Type: application/json" \
  -d '{"name":"Priya Sharma","age":32,"condition":"Annual Checkup"}'

# Appointment Service endpoints
curl -s "http://${ALB_DNS}/appointments"
curl -s "http://${ALB_DNS}/appointments/patient/1"
curl -s -X POST "http://${ALB_DNS}/appointments" \
  -H "Content-Type: application/json" \
  -d '{"patientId":"1","date":"2026-12-20","time":"10:30","doctor":"Dr. Rao"}'
```

## Local Development & Testing

```bash
# Patient Service (Port 3000)
cd services/patient-service
npm ci
npm test
npm start

# Appointment Service (Port 3001)
cd services/appointment-service
npm ci
npm test
npm start
```

## Cleanup (Avoid Ongoing AWS Charges)
When finished evaluating the capstone, tear down resources to stop NAT Gateway, ALB, and Fargate billing:

**Option 1 — GitHub Actions (`destroy` stage):**
1. Open **Actions → Terraform IaC (Prod) → Run workflow**.
2. Select **`destroy`** for `action` (keep branch `main`) and click **Run workflow**.
3. The `destroy` job skips PR/apply checks, empties both ECR repositories automatically, selects the `prod` workspace, and runs `terraform destroy -auto-approve`.

**Option 2 — Local Terraform CLI:**
1. Delete pushed ECR images or set `ecr_force_delete = true` in `terraform/environments/prod/terraform.tfvars`.
2. Run `terraform destroy` in `terraform/environments/prod` (inside the `prod` workspace).

*(Optional)* Run `terraform destroy` in `terraform/bootstrap` afterwards if you also want to remove the S3 state bucket and GitHub OIDC roles (keeping bootstrap allows you to re-deploy anytime via `action: apply`).
