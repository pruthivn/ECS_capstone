data "aws_region" "current" {}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  region      = data.aws_region.current.name
}

# -----------------------------------------------------------------------------
# SNS Topic for Production Alerts
# -----------------------------------------------------------------------------
resource "aws_sns_topic" "alerts" {
  name              = "${local.name_prefix}-alerts"
  kms_master_key_id = "alias/aws/sns"

  tags = {
    Name = "${local.name_prefix}-alerts"
  }
}

resource "aws_sns_topic_subscription" "email" {
  count = var.alert_email != "" ? 1 : 0

  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# -----------------------------------------------------------------------------
# ALB Error Rate (%) & Tail Latency (p99) Alarms
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_metric_alarm" "alb_5xx_rate" {
  alarm_name          = "${local.name_prefix}-alb-5xx-error-rate"
  alarm_description   = "ALB ELB 5xx error rate exceeded ${var.error_rate_threshold_percent}% (2 of 3 minutes)"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = var.error_rate_threshold_percent
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  metric_query {
    id          = "error_rate"
    expression  = "IF(requests > 0, http_5xx * 100 / requests, 0)"
    label       = "ALB 5XX Error Rate %"
    return_data = true
  }

  metric_query {
    id          = "http_5xx"
    return_data = false

    metric {
      metric_name = "HTTPCode_ELB_5XX_Count"
      namespace   = "AWS/ApplicationELB"
      period      = 60
      stat        = "Sum"

      dimensions = {
        LoadBalancer = var.alb_arn_suffix
      }
    }
  }

  metric_query {
    id          = "requests"
    return_data = false

    metric {
      metric_name = "RequestCount"
      namespace   = "AWS/ApplicationELB"
      period      = 60
      stat        = "Sum"

      dimensions = {
        LoadBalancer = var.alb_arn_suffix
      }
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "alb_target_5xx_rate" {
  alarm_name          = "${local.name_prefix}-target-5xx-error-rate"
  alarm_description   = "Backend target 5xx error rate exceeded ${var.error_rate_threshold_percent}% (2 of 3 minutes)"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = var.error_rate_threshold_percent
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  metric_query {
    id          = "target_error_rate"
    expression  = "IF(requests > 0, target_5xx * 100 / requests, 0)"
    label       = "Target 5XX Error Rate %"
    return_data = true
  }

  metric_query {
    id          = "target_5xx"
    return_data = false

    metric {
      metric_name = "HTTPCode_Target_5XX_Count"
      namespace   = "AWS/ApplicationELB"
      period      = 60
      stat        = "Sum"

      dimensions = {
        LoadBalancer = var.alb_arn_suffix
      }
    }
  }

  metric_query {
    id          = "requests"
    return_data = false

    metric {
      metric_name = "RequestCount"
      namespace   = "AWS/ApplicationELB"
      period      = 60
      stat        = "Sum"

      dimensions = {
        LoadBalancer = var.alb_arn_suffix
      }
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "alb_latency_p99" {
  alarm_name          = "${local.name_prefix}-alb-p99-latency"
  alarm_description   = "ALB p99 target response latency exceeded ${var.p99_latency_threshold_seconds}s"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "TargetResponseTime"
  extended_statistic  = "p99"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = var.p99_latency_threshold_seconds
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
  }
}

# -----------------------------------------------------------------------------
# Per-Service Target Health & ECS Compute Utilization Alarms
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_metric_alarm" "unhealthy_hosts" {
  for_each = var.target_group_arn_suffixes

  alarm_name          = "${local.name_prefix}-${each.key}-unhealthy-hosts"
  alarm_description   = "${each.key} has unhealthy targets behind the ALB"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
    TargetGroup  = each.value
  }
}

resource "aws_cloudwatch_metric_alarm" "ecs_cpu_high" {
  for_each = var.ecs_service_names

  alarm_name          = "${local.name_prefix}-${each.key}-cpu-high"
  alarm_description   = "${each.key} ECS CPU utilization exceeded ${var.cpu_threshold_percent}%"
  namespace           = "AWS/ECS"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = var.cpu_threshold_percent
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = each.value
  }
}

resource "aws_cloudwatch_metric_alarm" "ecs_memory_high" {
  for_each = var.ecs_service_names

  alarm_name          = "${local.name_prefix}-${each.key}-memory-high"
  alarm_description   = "${each.key} ECS Memory utilization exceeded ${var.memory_threshold_percent}%"
  namespace           = "AWS/ECS"
  metric_name         = "MemoryUtilization"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = var.memory_threshold_percent
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = each.value
  }
}

# -----------------------------------------------------------------------------
# Composite Service Health Alarm
# -----------------------------------------------------------------------------
locals {
  all_alarm_names = concat(
    [
      aws_cloudwatch_metric_alarm.alb_5xx_rate.alarm_name,
      aws_cloudwatch_metric_alarm.alb_target_5xx_rate.alarm_name,
      aws_cloudwatch_metric_alarm.alb_latency_p99.alarm_name
    ],
    [for k in sort(keys(var.target_group_arn_suffixes)) : aws_cloudwatch_metric_alarm.unhealthy_hosts[k].alarm_name],
    [for k in sort(keys(var.ecs_service_names)) : aws_cloudwatch_metric_alarm.ecs_cpu_high[k].alarm_name],
    [for k in sort(keys(var.ecs_service_names)) : aws_cloudwatch_metric_alarm.ecs_memory_high[k].alarm_name]
  )

  all_alarm_arns = concat(
    [
      aws_cloudwatch_metric_alarm.alb_5xx_rate.arn,
      aws_cloudwatch_metric_alarm.alb_target_5xx_rate.arn,
      aws_cloudwatch_metric_alarm.alb_latency_p99.arn
    ],
    [for k in sort(keys(var.target_group_arn_suffixes)) : aws_cloudwatch_metric_alarm.unhealthy_hosts[k].arn],
    [for k in sort(keys(var.ecs_service_names)) : aws_cloudwatch_metric_alarm.ecs_cpu_high[k].arn],
    [for k in sort(keys(var.ecs_service_names)) : aws_cloudwatch_metric_alarm.ecs_memory_high[k].arn]
  )

  log_sources = join(" | ", [for name in values(var.log_group_names) : "SOURCE '${name}'"])
}

resource "aws_cloudwatch_composite_alarm" "service_health" {
  alarm_name        = "${local.name_prefix}-overall-health"
  alarm_description = "Composite alarm triggered when any production ALB or ECS health alarm fires"
  alarm_rule        = join(" OR ", [for name in local.all_alarm_names : "ALARM(\"${name}\")"])
  alarm_actions     = [aws_sns_topic.alerts.arn]
  ok_actions        = [aws_sns_topic.alerts.arn]
}

# -----------------------------------------------------------------------------
# CloudWatch Dashboard (Prod Overview)
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${local.name_prefix}-overview"

  dashboard_body = jsonencode({
    start          = "-PT8H"
    periodOverride = "inherit"
    widgets = [
      {
        type   = "text"
        x      = 0
        y      = 0
        width  = 24
        height = 2
        properties = {
          markdown = "# ${upper(var.project_name)} Production Observability\nCluster: `${var.ecs_cluster_name}` | Region: `${local.region}` | Services: `patient-service`, `appointment-service`"
        }
      },
      {
        type   = "alarm"
        x      = 0
        y      = 2
        width  = 24
        height = 4
        properties = {
          title  = "Production Alarm Status"
          alarms = concat([aws_cloudwatch_composite_alarm.service_health.arn], local.all_alarm_arns)
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          title   = "ALB Request Count & HTTP Status Codes"
          region  = local.region
          view    = "timeSeries"
          stacked = false
          stat    = "Sum"
          period  = 60
          metrics = [
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.alb_arn_suffix, { label = "Total Requests" }],
            ["AWS/ApplicationELB", "HTTPCode_Target_2XX_Count", "LoadBalancer", var.alb_arn_suffix, { label = "Target 2XX" }],
            ["AWS/ApplicationELB", "HTTPCode_Target_4XX_Count", "LoadBalancer", var.alb_arn_suffix, { label = "Target 4XX" }],
            ["AWS/ApplicationELB", "HTTPCode_Target_5XX_Count", "LoadBalancer", var.alb_arn_suffix, { label = "Target 5XX" }],
            ["AWS/ApplicationELB", "HTTPCode_ELB_5XX_Count", "LoadBalancer", var.alb_arn_suffix, { label = "ALB 5XX" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          title   = "ALB Target Response Latency (p50 / p90 / p99)"
          region  = local.region
          view    = "timeSeries"
          stacked = false
          period  = 60
          metrics = [
            ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { stat = "p50", label = "p50" }],
            ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { stat = "p90", label = "p90" }],
            ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { stat = "p99", label = "p99" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 12
        width  = 12
        height = 6
        properties = {
          title   = "ECS Service CPU Utilization (%)"
          region  = local.region
          view    = "timeSeries"
          stacked = false
          stat    = "Average"
          period  = 60
          metrics = [
            for k, svc in var.ecs_service_names : [
              "AWS/ECS", "CPUUtilization", "ClusterName", var.ecs_cluster_name, "ServiceName", svc, { label = k }
            ]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 12
        width  = 12
        height = 6
        properties = {
          title   = "ECS Service Memory Utilization (%)"
          region  = local.region
          view    = "timeSeries"
          stacked = false
          stat    = "Average"
          period  = 60
          metrics = [
            for k, svc in var.ecs_service_names : [
              "AWS/ECS", "MemoryUtilization", "ClusterName", var.ecs_cluster_name, "ServiceName", svc, { label = k }
            ]
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 18
        width  = 24
        height = 6
        properties = {
          title   = "Target Group Healthy vs Unhealthy Hosts"
          region  = local.region
          view    = "timeSeries"
          stacked = false
          stat    = "Average"
          period  = 60
          metrics = concat(
            [for k, tg in var.target_group_arn_suffixes : ["AWS/ApplicationELB", "HealthyHostCount", "TargetGroup", tg, "LoadBalancer", var.alb_arn_suffix, { label = "${k} Healthy" }]],
            [for k, tg in var.target_group_arn_suffixes : ["AWS/ApplicationELB", "UnHealthyHostCount", "TargetGroup", tg, "LoadBalancer", var.alb_arn_suffix, { label = "${k} Unhealthy" }]]
          )
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 24
        width  = 24
        height = 6
        properties = {
          title  = "Recent Errors & 5XX Requests (CloudWatch Logs Insights)"
          region = local.region
          view   = "table"
          query  = "${local.log_sources} | fields @timestamp, service, level, method, path, statusCode, durationMs, @message | filter level = \"ERROR\" or statusCode >= 500 | sort @timestamp desc | limit 50"
        }
      }
    ]
  })
}
