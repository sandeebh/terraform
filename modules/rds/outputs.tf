output "db_instance_identifier" {
  description = "RDS instance identifier"
  value       = aws_db_instance.postgresql.identifier
}

output "db_instance_endpoint" {
  description = "RDS instance endpoint"
  value       = aws_db_instance.postgresql.endpoint
  sensitive   = true
}

output "db_instance_port" {
  description = "RDS instance port"
  value       = aws_db_instance.postgresql.port
}

output "db_instance_address" {
  description = "RDS instance hostname"
  value       = aws_db_instance.postgresql.address
  sensitive   = true
}

output "db_name" {
  description = "Database name"
  value       = aws_db_instance.postgresql.db_name
}

output "db_username" {
  description = "Database username"
  value       = aws_db_instance.postgresql.username
  sensitive   = true
}