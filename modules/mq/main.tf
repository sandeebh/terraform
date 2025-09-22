resource "aws_mq_broker" "rabbitmq" {
  broker_name        = "${var.project_name}-rabbitmq"
  engine_type        = "RabbitMQ"
  engine_version     = var.engine_version
  host_instance_type = var.instance_type
  deployment_mode    = var.deployment_mode

  user {
    username = var.admin_username
    password = var.admin_password
  }

  subnet_ids         = var.deployment_mode == "SINGLE_INSTANCE" ? [var.subnet_ids[0]] : var.subnet_ids
  security_groups    = [var.security_group_id]
  publicly_accessible = false

  encryption_options {
    use_aws_owned_key = var.use_aws_owned_key
    kms_key_id       = var.kms_key_id
  }

  logs {
    general = var.enable_general_logs
    audit   = var.enable_audit_logs
  }

  maintenance_window_start_time {
    day_of_week = var.maintenance_day_of_week
    time_of_day = var.maintenance_time_of_day
    time_zone   = var.maintenance_time_zone
  }

  auto_minor_version_upgrade = var.auto_minor_version_upgrade
  apply_immediately         = var.apply_immediately

  tags = {
    Name        = "${var.project_name}-rabbitmq"
    Environment = var.environment
  }
}

resource "aws_cloudwatch_log_group" "rabbitmq_general" {
  count             = var.enable_general_logs ? 1 : 0
  name              = "/aws/amazonmq/broker/${aws_mq_broker.rabbitmq.broker_name}/general"
  retention_in_days = var.log_retention_days

  tags = {
    Name        = "${var.project_name}-rabbitmq-general-logs"
    Environment = var.environment
  }
}

resource "aws_cloudwatch_log_group" "rabbitmq_audit" {
  count             = var.enable_audit_logs ? 1 : 0
  name              = "/aws/amazonmq/broker/${aws_mq_broker.rabbitmq.broker_name}/audit"
  retention_in_days = var.log_retention_days

  tags = {
    Name        = "${var.project_name}-rabbitmq-audit-logs"
    Environment = var.environment
  }
}