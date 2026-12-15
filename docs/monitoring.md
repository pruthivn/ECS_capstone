# Monitoring & Logging Overview (AWS CloudWatch)

This production deployment uses **Amazon CloudWatch** for centralized container logging, VPC network auditing, infrastructure/application metrics, alarms, and dashboards.

## 1. Logging Architecture

| Signal | Log Group Name | Retention | Source |
|---|---|---|---|
| **Patient Service Logs** | `/ecs/ecs-capstone-prod/patient-service` | 30 days | ECS `awslogs` driver (`ecs` prefix) |
| **Appointment Service Logs** | `/ecs/ecs-capstone-prod/appointment-service` | 30 days | ECS `awslogs` driver (`ecs` prefix) |
| **VPC Network Flow Logs** | `/aws/vpc/ecs-capstone-prod/flow-logs` | 30 days | VPC Flow Logs (`ALL` traffic) |

Both Node.js microservices emit **structured JSON logs** (`timestamp`, `level`, `service`, `event`, `method`, `path`, `statusCode`, `durationMs`) to `stdout`, making them immediately queryable in CloudWatch Logs Insights. Routine `/health` checks returning HTTP `200` are suppressed by default (override with `LOG_HEALTH_CHECKS=true`) to avoid log noise and ingestion cost.

## 2. Metrics & Container Insights

- **ECS Container Insights** is enabled (`containerInsights = "enabled"`) on `ecs-capstone-prod-cluster`, collecting cluster-, service-, and task-level CPU, memory, network, and storage telemetry.
- **ALB & Target Group Metrics** track `RequestCount`, HTTP `2XX`/`4XX`/`5XX` counts, `TargetResponseTime` percentiles, `HealthyHostCount`, and `UnHealthyHostCount`.

## 3. CloudWatch Alarms & SNS Notifications

All metric alarms follow production M-of-N alerting defaults (`period = 60s`, `evaluation_periods = 3`, `datapoints_to_alarm = 2`, `treat_missing_data = "notBreaching"`) to avoid false pages on transient 1-minute spikes:

| Alarm | Metric / Expression | Threshold | Why It Matters |
|---|---|---|---|
| **ALB 5XX Error Rate** | `IF(requests > 0, http_5xx * 100 / requests, 0)` | `> 5%` | Evaluates error percentage rather than raw counts so single errors under high traffic do not false-alert. |
| **Target 5XX Error Rate** | `IF(requests > 0, target_5xx * 100 / requests, 0)` | `> 5%` | Detects application-level HTTP 500 spikes from either microservice. |
| **ALB p99 Tail Latency** | `TargetResponseTime` (`p99` extended statistic) | `> 1.5s` | Catches tail latency regressions hidden by `Average` latency. |
| **Unhealthy Hosts** (per TG) | `UnHealthyHostCount` (`Maximum`) | `> 0` | Alerts immediately when a Fargate task fails `/health` checks. |
| **ECS CPU High** (per service) | `CPUUtilization` (`Average`) | `> 80%` | Signals sustained CPU saturation beyond the 70% auto-scaling target. |
| **ECS Memory High** (per service) | `MemoryUtilization` (`Average`) | `> 80%` | Flags memory pressure before Fargate OOM kills (`ExitCode 137`). |
| **Overall Health Composite** | `ALARM(...) OR ALARM(...)` | Any child alarm | Single top-level health indicator routed to SNS (`ecs-capstone-prod-alerts`). |

To subscribe an email address to alerts, set `alert_email = "you@example.com"` in `terraform/environments/prod/terraform.tfvars` and confirm the AWS SNS subscription email.

## 4. CloudWatch Dashboard

Terraform provisions `ecs-capstone-prod-overview` with an 8-hour default lookback (`-PT8H`):
1. **Header & Alarm Status Row** — Live status of the composite alarm and all individual metric alarms.
2. **ALB Traffic & Latency** — Request/status breakdown alongside `p50` / `p90` / `p99` response times.
3. **ECS Compute Utilization** — CPU and Memory utilization per service.
4. **Target Health** — Healthy vs. unhealthy host counts per target group.
5. **Logs Insights Table** — Live stream of errors and HTTP `>= 500` events across both microservices.

## 5. Useful CloudWatch Logs Insights Queries

### Recent Application Errors or 5XX Responses
```text
fields @timestamp, service, method, path, statusCode, durationMs, @message
| filter level = "ERROR" or statusCode >= 500
| sort @timestamp desc
| limit 50
```

### Top Slowest Requests (p99 Latency Triage)
```text
filter event = "http_request"
| stats count() as requests, avg(durationMs) as avgMs, pct(durationMs, 95) as p95Ms, pct(durationMs, 99) as p99Ms by service, path
| sort p99Ms desc
```

### Rejected VPC Traffic Audit (Flow Logs)
```text
fields @timestamp, srcAddr, dstAddr, dstPort, protocol, action
| filter action = "REJECT"
| stats count() as rejectedCount by srcAddr, dstPort
| sort rejectedCount desc
| limit 20
```
