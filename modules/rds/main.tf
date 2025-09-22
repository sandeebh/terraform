resource "aws_db_instance" "postgresql" {
  identifier             = "${var.project_name}-postgresql"
  allocated_storage      = var.allocated_storage
  max_allocated_storage  = var.max_allocated_storage
  storage_type           = var.storage_type
  storage_encrypted      = var.storage_encrypted

  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.instance_class

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  db_subnet_group_name   = var.db_subnet_group_name
  vpc_security_group_ids = [var.db_security_group_id]

  backup_retention_period = var.backup_retention_period
  backup_window          = var.backup_window
  maintenance_window     = var.maintenance_window

  multi_az               = var.multi_az
  publicly_accessible    = false
  skip_final_snapshot    = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.project_name}-postgresql-final-snapshot"

  deletion_protection = var.deletion_protection

  performance_insights_enabled = var.performance_insights_enabled
  monitoring_interval         = var.monitoring_interval

  tags = {
    Name        = "${var.project_name}-postgresql"
    Environment = var.environment
  }
}