# Architecture Overview (Prod-Only Amazon ECS Deployment)

This capstone deploys two containerized Node.js microservices (**Patient Service** and **Appointment Service**) to **Amazon ECS on AWS Fargate** in **`ap-south-2`** using a single **Production (`prod`)** environment.

## Architecture Diagram

```mermaid
flowchart TB
    Dev["Developer / GitHub PR & Push to main"] --> GHA["GitHub Actions (OIDC Federation)"]
    GHA -->|"terraform-ci.yml (PR: fmt/lint/plan, main: apply)"| TF["AWS Infrastructure + S3 State & Native Lockfile"]
    GHA -->|"ecs-deploy.yml (build & push SHA tag)"| ECR["Amazon ECR (Immutable Repos + Scan-on-Push)"]
    GHA -->|"ecs-deploy.yml (register task def & deploy)"| ECS

    User["Client / API Consumer"] -->|"HTTP :80 (optional HTTPS :443)"| ALB["Application Load Balancer (Public Subnets, 2 AZs)"]

    subgraph VPC["Production VPC (10.0.0.0/16) — ap-south-2"]
        subgraph Public["Public Subnets (ap-south-2a, ap-south-2b)"]
            ALB
            NAT["NAT Gateway + IGW"]
        end

        subgraph Private["Private Subnets (ap-south-2a, ap-south-2b)"]
            subgraph ECS["ECS Cluster (ecs-capstone-prod-cluster, Container Insights)"]
                PatientSvc["ECS Service: patient-service\n(Fargate, Port 3000, Min 2 / Max 6)"]
                ApptSvc["ECS Service: appointment-service\n(Fargate, Port 3001, Min 2 / Max 6)"]
            end
            S3VPCE["S3 Gateway VPC Endpoint"]
        end
    end

    ALB -->|"/patients, /patients/*"| PatientSvc
    ALB -->|"/appointments, /appointments/*"| ApptSvc
    PatientSvc -->|"awslogs + Container Insights"| CW["Amazon CloudWatch (Logs, Metrics, Alarms, Dashboard)"]
    ApptSvc -->|"awslogs + Container Insights"| CW
    Private --> S3VPCE --> ECR
    Private --> NAT
    CW --> SNS["Amazon SNS Alerts Topic"]
```

## Design & Security Decisions

| Layer | Implementation | Rationale |
|---|---|---|
| **Environment Scope** | Strictly `prod` (`terraform/environments/prod` + `prod` workspace) | Eliminates dev/staging complexity while keeping modular `terraform/modules/*` structure and remote state isolation. |
| **Network Isolation** | 2 Public Subnets (ALB, NAT GW) + 2 Private Subnets (ECS Tasks) across 2 AZs | Fargate tasks have `assign_public_ip = false` and accept ingress strictly from the ALB security group on ports `3000` and `3001`. |
| **VPC Egress & Flow Logs** | Free S3 Gateway VPC Endpoint + NAT Gateway + VPC Flow Logs | ECR image layer downloads from S3 bypass NAT data charges; all VPC traffic is audited in `/aws/vpc/ecs-capstone-prod/flow-logs`. |
| **ALB Routing** | Path-based forwarding (`/patients*` -> `:3000`, `/appointments*` -> `:3001`, `/health` -> `200`, default -> `404`) | Exposes both microservices through a single entry point with `drop_invalid_header_fields = true` and optional TLS (`acm_certificate_arn`). |
| **Container Runtime** | Multi-stage `node:22-alpine`, non-root `USER node`, native `HEALTHCHECK`, `SIGTERM` graceful shutdown | Reduces image size and attack surface; zero-downtime rolling updates (`100%`/`200%`) with ECS deployment circuit breaker and automatic rollback. |
| **Container Registry** | Private ECR repos with `IMMUTABLE` tags, `scan_on_push = true`, lifecycle expiration | Prevents mutable tag overwrites (`latest`) by deploying exact Git commit SHA tags. |
| **IAM & CI/CD Auth** | GitHub OIDC federation with separate Plan (PR) and Deploy (`main`) roles + scoped ECS execution/task roles | Zero static IAM access keys in GitHub Secrets; `aws:SourceAccount`/`aws:SourceArn` confused deputy protection on ECS roles and scoped `iam:PassRole`. |
| **Terraform State** | S3 bucket (versioning, SSE-AES256, public access blocked, TLS-only policy) with S3 native locking (`use_lockfile = true`) | Prevents concurrent state corruption without DynamoDB overhead and protects state at rest and in transit. |
