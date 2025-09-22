terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.1"
    }
  }
}

# Load all configuration from JSON
locals {
  config = jsondecode(file("${path.module}/services.json"))
  services_list = keys(local.config.services)
  project_name = local.config.project.name
  environment = local.config.config.environment

  # Environment-specific domain configuration
  current_domain = local.config.config.domains[local.environment]
  domain_name = local.current_domain.name
  create_hosted_zone = local.current_domain.create_hosted_zone
  enable_subdomain_routing = local.current_domain.enable_subdomain_routing
}

provider "aws" {
  region = local.config.config.aws_region
}

# Random passwords for sensitive services
resource "random_password" "db_password" {
  length  = 16
  special = true
}

resource "random_password" "rabbitmq_password" {
  length  = 16
  special = true
}

# VPC Module
module "vpc" {
  source = "./modules/vpc"

  vpc_cidr_block       = local.config.infrastructure.vpc.cidr_block
  availability_zones   = local.config.infrastructure.vpc.availability_zones
  public_subnet_cidrs  = local.config.infrastructure.vpc.public_subnet_cidrs
  private_subnet_cidrs = local.config.infrastructure.vpc.private_subnet_cidrs
  environment         = local.environment
  project_name        = local.project_name
}

# Security Groups Module
module "security_groups" {
  source = "./modules/security-groups"

  vpc_id         = module.vpc.vpc_id
  vpc_cidr_block = local.config.infrastructure.vpc.cidr_block
  environment    = local.environment
  project_name   = local.project_name
}

# ECR Module
module "ecr" {
  source = "./modules/ecr"

  project_name    = local.project_name
  environment     = local.environment
  repository_names = local.services_list
}

# RDS Module
module "rds" {
  source = "./modules/rds"

  project_name             = local.project_name
  environment             = local.environment
  db_subnet_group_name    = module.vpc.db_subnet_group_name
  db_security_group_id    = module.security_groups.rds_security_group_id
  db_name                 = local.config.infrastructure.database.name
  db_username             = local.config.infrastructure.database.username
  db_password             = random_password.db_password.result
  instance_class          = local.config.infrastructure.database.instance_class[local.environment]
  allocated_storage       = local.config.infrastructure.database.allocated_storage[local.environment]
  multi_az               = local.environment == "production" ? true : false
  backup_retention_period = local.environment == "production" ? 7 : 1
  deletion_protection     = local.environment == "production" ? true : false
}

# ElastiCache Module
module "elasticache" {
  source = "./modules/elasticache"

  project_name       = local.project_name
  environment        = local.environment
  subnet_group_name  = module.vpc.elasticache_subnet_group_name
  security_group_id  = module.security_groups.elasticache_security_group_id
  node_type          = local.config.infrastructure.redis.node_type[local.environment]
  num_cache_clusters = local.config.infrastructure.redis.num_cache_clusters[local.environment]
  automatic_failover_enabled = local.environment == "production" ? true : false
  multi_az_enabled   = local.environment == "production" ? true : false
}

# MQ Module
module "mq" {
  source = "./modules/mq"

  project_name      = local.project_name
  environment       = local.environment
  subnet_ids        = module.vpc.private_subnet_ids
  security_group_id = module.security_groups.rabbitmq_security_group_id
  instance_type     = local.config.infrastructure.rabbitmq.instance_type[local.environment]
  admin_username    = local.config.infrastructure.rabbitmq.username
  admin_password    = random_password.rabbitmq_password.result
  deployment_mode   = local.config.infrastructure.rabbitmq.deployment_mode[local.environment]
}

# ECS Module
module "ecs" {
  source = "./modules/ecs"

  project_name           = local.project_name
  environment           = local.environment
  aws_region            = local.config.config.aws_region
  vpc_id                = module.vpc.vpc_id
  public_subnet_ids     = module.vpc.public_subnet_ids
  private_subnet_ids    = module.vpc.private_subnet_ids
  alb_security_group_id = module.security_groups.alb_security_group_id
  ecs_security_group_id = module.security_groups.ecs_tasks_security_group_id

  # SSL Configuration
  ssl_certificate_arn = local.domain_name != null ? module.acm[0].certificate_arn : null
  enable_subdomain_routing = local.enable_subdomain_routing
  service_subdomains = local.enable_subdomain_routing ? {
    for service in local.services_list : service => "${local.config.services[service].routing.subdomain}.${local.domain_name}"
  } : {}

  services = {
    for service_name, service_config in local.config.services : service_name => {
      repository_url    = module.ecr.repository_urls[service_name]
      image_tag        = service_config.image_tag
      container_port   = service_config.port
      cpu             = service_config.cpu[local.environment]
      memory          = service_config.memory[local.environment]
      desired_count   = service_config.desired_count[local.environment]
      health_check_path = service_config.health_check_path
      path_patterns   = service_config.routing.patterns
      priority        = service_config.routing.priority
      environment_variables = concat(
        [
          {
            name  = "NODE_ENV"
            value = local.environment
          },
          {
            name  = "SERVICE_NAME"
            value = service_name
          },
          {
            name  = "DATABASE_URL"
            value = "postgresql://${local.config.infrastructure.database.username}:${random_password.db_password.result}@${module.rds.db_instance_address}:${module.rds.db_instance_port}/${local.config.infrastructure.database.name}"
          },
          {
            name  = "REDIS_URL"
            value = "redis://${module.elasticache.redis_endpoint}:${module.elasticache.redis_port}"
          },
          {
            name  = "RABBITMQ_URL"
            value = module.mq.broker_amqp_endpoint
          }
        ],
        service_config.environment_variables
      )
      secrets = []
    }
  }
}

# Route53 Module (Optional - for custom domains)
module "route53" {
  count  = local.domain_name != null ? 1 : 0
  source = "./modules/route53"

  project_name            = local.project_name
  environment            = local.environment
  domain_name            = local.domain_name
  create_hosted_zone     = local.create_hosted_zone
  alb_dns_name          = module.ecs.load_balancer_dns_name
  alb_zone_id           = module.ecs.load_balancer_zone_id
  enable_main_domain    = true
  enable_www_subdomain  = true
  enable_api_subdomain  = true
  service_subdomains    = local.enable_subdomain_routing ? {
    for service in local.services_list : service => "${local.config.services[service].routing.subdomain}.${local.domain_name}"
  } : {}
}

# ACM Module (Optional - for SSL certificates)
module "acm" {
  count  = local.domain_name != null ? 1 : 0
  source = "./modules/acm"

  project_name    = local.project_name
  environment     = local.environment
  domain_name     = local.domain_name
  hosted_zone_id  = module.route53[0].hosted_zone_id

  subject_alternative_names = concat(
    true ? ["www.${local.domain_name}"] : [],
    true ? ["api.${local.domain_name}"] : [],
    local.enable_subdomain_routing ? [
      for service in local.services_list : "${local.config.services[service].routing.subdomain}.${local.domain_name}"
    ] : []
  )

  depends_on = [module.route53]
}

# Bastion Host Module (Optional)
module "bastion" {
  count  = local.config.config.bastion.enabled ? 1 : 0
  source = "./modules/bastion"

  public_subnet_id         = module.vpc.public_subnet_ids[0]
  bastion_security_group_id = module.security_groups.bastion_security_group_id
  key_name                 = local.config.config.bastion.key_name
  instance_type            = "t3.micro"
  environment             = local.environment
  project_name            = local.project_name
}