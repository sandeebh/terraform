variable "project_name" {
  description = "Name of the project"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for RabbitMQ"
  type        = list(string)
}

variable "security_group_id" {
  description = "Security group ID for RabbitMQ"
  type        = string
}

variable "instance_type" {
  description = "Instance type for RabbitMQ broker"
  type        = string
  default     = "mq.t3.micro"
}

variable "engine_version" {
  description = "RabbitMQ engine version"
  type        = string
  default     = "3.11.20"
}

variable "deployment_mode" {
  description = "Deployment mode (SINGLE_INSTANCE or ACTIVE_STANDBY_MULTI_AZ)"
  type        = string
  default     = "SINGLE_INSTANCE"

  validation {
    condition     = contains(["SINGLE_INSTANCE", "ACTIVE_STANDBY_MULTI_AZ"], var.deployment_mode)
    error_message = "Deployment mode must be either SINGLE_INSTANCE or ACTIVE_STANDBY_MULTI_AZ."
  }
}

variable "admin_username" {
  description = "Admin username for RabbitMQ"
  type        = string
  default     = "admin"
}

variable "admin_password" {
  description = "Admin password for RabbitMQ"
  type        = string
  sensitive   = true
}

variable "use_aws_owned_key" {
  description = "Use AWS owned KMS key for encryption"
  type        = bool
  default     = true
}

variable "kms_key_id" {
  description = "KMS key ID for encryption (if not using AWS owned key)"
  type        = string
  default     = null
}

variable "enable_general_logs" {
  description = "Enable general logs"
  type        = bool
  default     = true
}

variable "enable_audit_logs" {
  description = "Enable audit logs"
  type        = bool
  default     = false
}

variable "maintenance_day_of_week" {
  description = "Day of week for maintenance window"
  type        = string
  default     = "SUNDAY"
}

variable "maintenance_time_of_day" {
  description = "Time of day for maintenance window (HH:MM)"
  type        = string
  default     = "03:00"
}

variable "maintenance_time_zone" {
  description = "Time zone for maintenance window"
  type        = string
  default     = "UTC"
}

variable "auto_minor_version_upgrade" {
  description = "Enable automatic minor version upgrades"
  type        = bool
  default     = true
}

variable "apply_immediately" {
  description = "Apply changes immediately"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 7
}