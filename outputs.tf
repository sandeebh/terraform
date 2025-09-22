# Load all configuration from JSON
locals {
  config = jsondecode(file("${path.module}/services.json"))
}

# VPC Outputs
output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = module.vpc.private_subnet_ids
}

# Load Balancer Outputs
output "load_balancer_dns_name" {
  description = "DNS name of the load balancer"
  value       = module.ecs.load_balancer_dns_name
}

output "load_balancer_url" {
  description = "URL of the load balancer"
  value       = "http://${module.ecs.load_balancer_dns_name}"
}

# ECR Outputs
output "ecr_repository_urls" {
  description = "ECR repository URLs"
  value       = module.ecr.repository_urls
}

# ECS Outputs
output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = module.ecs.cluster_id
}

output "ecs_service_arns" {
  description = "ARNs of the ECS services"
  value       = module.ecs.service_arns
}

# Database Outputs (Sensitive)
output "rds_endpoint" {
  description = "RDS instance endpoint"
  value       = module.rds.db_instance_endpoint
  sensitive   = true
}

output "database_url" {
  description = "Database connection URL"
  value       = "postgresql://${local.config.infrastructure.database.username}:${random_password.db_password.result}@${module.rds.db_instance_address}:${module.rds.db_instance_port}/${local.config.infrastructure.database.name}"
  sensitive   = true
}

# Redis Outputs (Sensitive)
output "redis_endpoint" {
  description = "Redis cluster endpoint"
  value       = module.elasticache.redis_endpoint
  sensitive   = true
}

output "redis_url" {
  description = "Redis connection URL"
  value       = "redis://${module.elasticache.redis_endpoint}:${module.elasticache.redis_port}"
  sensitive   = true
}

# RabbitMQ Outputs (Sensitive)
output "rabbitmq_console_url" {
  description = "RabbitMQ management console URL"
  value       = module.mq.broker_console_url
  sensitive   = true
}

output "rabbitmq_amqp_endpoint" {
  description = "RabbitMQ AMQP endpoint"
  value       = module.mq.broker_amqp_endpoint
  sensitive   = true
}

output "rabbitmq_username" {
  description = "RabbitMQ admin username"
  value       = local.config.infrastructure.rabbitmq.username
}

output "rabbitmq_password" {
  description = "RabbitMQ admin password"
  value       = random_password.rabbitmq_password.result
  sensitive   = true
}

# Bastion Outputs (if enabled)
output "bastion_public_ip" {
  description = "Public IP of the bastion host"
  value       = local.config.config.bastion.enabled ? module.bastion[0].public_ip : null
}

output "bastion_ssh_command" {
  description = "SSH command to connect to bastion host"
  value       = local.config.config.bastion.enabled && local.config.config.bastion.key_name != null ? "ssh -i ${local.config.config.bastion.key_name}.pem ec2-user@${module.bastion[0].public_ip}" : null
}

# Domain and SSL Outputs
output "domain_records" {
  description = "DNS records created for the domain"
  value       = local.config.config.domains[local.config.config.environment].name != null ? module.route53[0].domain_records : null
}

output "ssl_certificate_arn" {
  description = "ARN of the SSL certificate"
  value       = local.config.config.domains[local.config.config.environment].name != null ? module.acm[0].certificate_arn : null
}

output "hosted_zone_name_servers" {
  description = "Name servers for the hosted zone (if created)"
  value       = local.config.config.domains[local.config.config.environment].name != null && local.config.config.domain.create_hosted_zone ? module.route53[0].hosted_zone_name_servers : null
}

# Service URLs
output "service_urls" {
  description = "URLs for accessing services"
  value = local.config.config.domains[local.config.config.environment].name != null ? {
    main_domain = true ? "https://${local.config.config.domains[local.config.config.environment].name}" : null
    www_domain  = true ? "https://www.${local.config.config.domains[local.config.config.environment].name}" : null
    api_domain  = true ? "https://api.${local.config.config.domains[local.config.config.environment].name}" : null
    backend     = local.config.config.domains[local.config.config.environment].enable_subdomain_routing ? "https://api.${local.config.config.domains[local.config.config.environment].name}" : "https://${local.config.config.domains[local.config.config.environment].name}"
    billing     = local.config.config.domains[local.config.config.environment].enable_subdomain_routing ? "https://billing.${local.config.config.domains[local.config.config.environment].name}" : "https://${local.config.config.domains[local.config.config.environment].name}/billing"
    workflow    = local.config.config.domains[local.config.config.environment].enable_subdomain_routing ? "https://workflow.${local.config.config.domains[local.config.config.environment].name}" : "https://${local.config.config.domains[local.config.config.environment].name}/workflow"
  } : {
    backend  = "http://${module.ecs.load_balancer_dns_name}"
    billing  = "http://${module.ecs.load_balancer_dns_name}/billing"
    workflow = "http://${module.ecs.load_balancer_dns_name}/workflow"
  }
}

# Security Information
output "db_password" {
  description = "Generated database password"
  value       = random_password.db_password.result
  sensitive   = true
}