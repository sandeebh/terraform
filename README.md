# Texau V3 Infrastructure

Complete AWS infrastructure for deploying 3 GitHub repositories (backend, billing, workflow) with all necessary AWS resources including VPC, ECS, RDS, Redis, RabbitMQ, and Load Balancer.

## Architecture Overview

This infrastructure deploys a complete microservices architecture on AWS with the following components:

### Core Infrastructure
- **VPC**: Custom VPC with public and private subnets across 2 AZs
- **Internet Gateway & NAT Gateways**: For internet access from public/private subnets
- **Security Groups**: Properly configured with least privilege access

### Compute & Networking
- **Application Load Balancer (ALB)**: Public-facing load balancer with path-based routing
- **ECS Fargate Cluster**: Serverless container orchestration
- **ECR Repositories**: Container image repositories for each service

### Services (3 GitHub Repos)
- **Backend Service**: Main API service (routes: `/*`)
- **Billing Service**: Billing and payments (routes: `/billing/*`)
- **Workflow Service**: Workflow management (routes: `/workflow/*`)

### Data & Messaging
- **RDS PostgreSQL**: Managed database with automatic backups
- **ElastiCache Redis**: In-memory caching and session storage
- **Amazon MQ (RabbitMQ)**: Message queue for inter-service communication

### Optional Components
- **Bastion Host**: Optional EC2 instance for database access and debugging

## Directory Structure

```
/
├── main.tf                 # Main Terraform configuration (uses JSON config)
├── variables.tf            # Empty (kept for compatibility)
├── outputs.tf              # Output values
├── services.json           # ALL configuration (no .tfvars needed!)
├── README.md               # This file
└── modules/
    ├── vpc/                # VPC, subnets, routing
    ├── security-groups/    # Security groups for all services
    ├── ecr/                # Container repositories
    ├── ecs/                # ECS cluster, services, ALB
    ├── rds/                # PostgreSQL database
    ├── elasticache/        # Redis cluster
    ├── mq/                 # RabbitMQ broker
    ├── route53/            # DNS management
    ├── acm/                # SSL certificates
    └── bastion/            # Bastion host (optional)
```

## JSON-Based Configuration

**No `.tfvars` files needed!** Everything is configured in `services.json`:

```json
{
  "project": { "name": "texau-v3" },
  "config": {
    "aws_region": "us-east-1",
    "environment": "dev",
    "domain": {
      "name": "yourdomain.com",
      "create_hosted_zone": true,
      "enable_subdomain_routing": false
    }
  },
  "infrastructure": {
    "database": {
      "instance_class": {
        "dev": "db.t3.micro",
        "production": "db.t3.medium"
      }
    }
  },
  "services": {
    "backend": {
      "cpu": {"dev": 256, "production": 1024},
      "memory": {"dev": 512, "production": 2048}
    }
  }
}
```

**Benefits:**
- **Single source of truth** - no scattered variables
- **Environment-aware** - automatic scaling per environment
- **Technology tracking** - document NestJS vs Golang services
- **Simplified deployment** - just `terraform apply`

## Prerequisites

1. **AWS Account** with appropriate permissions
2. **Terraform** >= 1.0 installed
3. **AWS CLI** configured with credentials
4. **Docker images** pushed to the ECR repositories (see deployment steps)

### Required AWS Permissions

Your AWS credentials need permissions for:
- VPC, EC2, and networking resources
- ECS and Fargate
- RDS and ElastiCache
- Amazon MQ
- ECR
- IAM roles and policies
- CloudWatch logs

## Custom Domain Setup (Optional)

This infrastructure supports custom domain mapping for each service with SSL certificates. You have two routing options:

### **Path-Based Routing** (Default)
- `https://yourdomain.com` → Backend Service
- `https://yourdomain.com/billing/*` → Billing Service
- `https://yourdomain.com/workflow/*` → Workflow Service

### **Subdomain-Based Routing** (Optional)
- `https://backend.yourdomain.com` → Backend Service
- `https://billing.yourdomain.com` → Billing Service
- `https://workflow.yourdomain.com` → Workflow Service

### Domain Configuration Steps

1. **Own a domain** and ensure it's either:
   - Already managed in Route53, OR
   - You can update nameservers to point to Route53

2. **Configure domain settings** in `services.json`:
```json
{
  "config": {
    "domains": {
      "dev": {
        "name": "dev.yourdomain.com",
        "create_hosted_zone": false,
        "enable_subdomain_routing": false
      },
      "production": {
        "name": "yourdomain.com",
        "create_hosted_zone": true,
        "enable_subdomain_routing": false
      }
    }
  }
}
```

3. **Deploy infrastructure** - SSL certificates will be automatically created and validated

4. **Update nameservers** (for production with create_hosted_zone = true):
```bash
terraform output hosted_zone_name_servers
# Update your domain registrar to use these nameservers
```

5. **For development environment** - Add DNS record manually:
```
dev.yourdomain.com → <load-balancer-dns-name>
```

## Deployment Steps

### 1. Configure Environment

Edit `services.json` to match your requirements:

```bash
# Edit the configuration file
vim services.json
```

Key configurations to update:
- `config.environment`: "dev" or "production"
- `config.aws_region`: Your preferred AWS region
- `config.domains`: Domain names for each environment
- `config.bastion.enabled`: Set to `true` if you need database access
- Service configurations: CPU, memory, desired count per environment

### 2. Initialize and Deploy Infrastructure

```bash
# Initialize Terraform
terraform init

# Plan the deployment
terraform plan

# Apply the configuration
terraform apply
```

### 3. Build and Push Docker Images

After infrastructure is deployed, you'll have ECR repositories. Build and push your images:

```bash
# Get the ECR repository URLs
terraform output ecr_repository_urls

# Example for backend service
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin <account-id>.dkr.ecr.us-east-1.amazonaws.com

# Build and tag your image
docker build -t texau-v3/backend ./path/to/backend
docker tag texau-v3/backend:latest <backend-repo-url>:latest

# Push the image
docker push <backend-repo-url>:latest

# Repeat for billing and workflow services
```

### 4. Update Service Image Tags (Optional)

After pushing images, you can update image tags in `services.json` if you want specific versions:

```json
{
  "services": {
    "backend": {
      "image_tag": "v1.0.0"
    },
    "billing": {
      "image_tag": "v1.0.0"
    },
    "workflow": {
      "image_tag": "v1.0.0"
    }
  }
}
```

Then apply the changes:

```bash
terraform apply
```

## Service Configuration

### Environment Variables

Each service automatically receives these environment variables:

- `NODE_ENV`: Environment name (dev/staging/production)
- `SERVICE_NAME`: Name of the service (backend/billing/workflow)
- `DATABASE_URL`: PostgreSQL connection string
- `REDIS_URL`: Redis connection string
- `RABBITMQ_URL`: RabbitMQ AMQP connection string

### Health Checks

Each service must implement a health check endpoint:
- **Backend**: `GET /health`
- **Billing**: `GET /health`
- **Workflow**: `GET /health`

The health check should return HTTP 200 when the service is healthy.

#### **NestJS Health Check Example**:
```typescript
import { Controller, Get } from '@nestjs/common';

@Controller()
export class HealthController {
  @Get('health')
  health() {
    return { status: 'ok', timestamp: new Date().toISOString() };
  }
}
```

#### **Golang Health Check Example**:
```go
func healthHandler(w http.ResponseWriter, r *http.Request) {
    w.Header().Set("Content-Type", "application/json")
    w.WriteHeader(http.StatusOK)
    json.NewEncoder(w).Encode(map[string]interface{}{
        "status": "ok",
        "timestamp": time.Now().Format(time.RFC3339),
    })
}

// In your main function:
http.HandleFunc("/health", healthHandler)
```

### Service Communication

Services can communicate through:
1. **HTTP**: Via internal load balancer (service discovery)
2. **Database**: Shared PostgreSQL database
3. **Redis**: Shared cache and session storage
4. **RabbitMQ**: Asynchronous messaging

## Load Balancer Routing

The Application Load Balancer routes traffic based on path patterns:

- `/*` → Backend Service (default/catch-all)
- `/billing/*` → Billing Service
- `/workflow/*` → Workflow Service

## Security Features

- **Private Subnets**: All services run in private subnets with no direct internet access
- **Security Groups**: Restrictive security groups with minimal required access
- **Encryption**:
  - RDS encryption at rest
  - ElastiCache encryption at rest
  - ECS task secrets via AWS Secrets Manager
- **Network Isolation**: Services can only communicate through defined security group rules

## Accessing Your Services

### Public Access
Your services are available at:
```bash
# Get the load balancer URL
terraform output load_balancer_url
```

### Database Access (via Bastion)

If you enabled the bastion host:

```bash
# Get bastion connection info
terraform output bastion_ssh_command

# SSH to bastion
ssh -i your-key.pem ec2-user@<bastion-ip>

# Connect to database from bastion
./connect-to-rds.sh <rds-endpoint> texaudb postgres
```

### RabbitMQ Management Console

Access the RabbitMQ management console (via bastion):

```bash
# Get the console URL (from bastion host)
terraform output rabbitmq_console_url
```

## Environment-Specific Configurations

The infrastructure automatically adjusts based on the `environment` variable:

### Development (`environment = "dev"`)
- Single AZ deployment for cost savings
- Minimal instance sizes
- No deletion protection
- Shorter backup retention

### Production (`environment = "production"`)
- Multi-AZ deployment for high availability
- Larger instance sizes
- Deletion protection enabled
- Extended backup retention
- Multiple ECS task instances

## Monitoring and Logging

- **CloudWatch Logs**: All ECS services log to CloudWatch
- **Container Insights**: Optional ECS monitoring (configurable)
- **RDS Performance Insights**: Available for production environments
- **ElastiCache Slow Logs**: Redis slow query logging

## Cost Optimization

For development/testing environments:
- Use smaller instance types (`t3.micro`, `cache.t3.micro`, etc.)
- Single AZ deployment
- Shorter backup retention periods
- Fewer ECS task replicas

## Scaling

The infrastructure supports easy scaling:

### Horizontal Scaling
- Increase `desired_count` for ECS services
- Add more availability zones
- Scale RDS read replicas (manual setup required)

### Vertical Scaling
- Increase CPU/memory for ECS tasks
- Upgrade RDS instance class
- Upgrade ElastiCache node types

## Security Best Practices

1. **Secrets Management**: Store sensitive data in AWS Secrets Manager or Parameter Store
2. **Image Scanning**: ECR repositories have vulnerability scanning enabled
3. **Network Security**: All databases and caches are in private subnets
4. **Access Control**: Use IAM roles and policies for service permissions
5. **Monitoring**: Enable CloudTrail and GuardDuty for security monitoring

## Backup and Disaster Recovery

- **RDS**: Automatic backups with configurable retention
- **ElastiCache**: Automatic snapshots for Redis
- **Code**: Store Terraform state in S3 with versioning (recommended)

## Common Operations

### Viewing Sensitive Outputs
```bash
terraform output -json | jq -r '.database_url.value'
terraform output -json | jq -r '.rabbitmq_password.value'
```

### Rolling Back Deployments
```bash
# Update image tags in services.json to previous version
terraform apply
```

### Scaling Services
```bash
# Modify desired_count in services.json
# Example: Change "dev": 1 to "dev": 2 for more instances
terraform apply
```

## Troubleshooting

### ECS Services Not Starting
1. Check CloudWatch logs: `/ecs/<project-name>/<service-name>`
2. Verify ECR images exist and are accessible
3. Check security group rules

### Database Connection Issues
1. Verify security groups allow database access
2. Check database endpoint and credentials
3. Use bastion host to test connectivity

### Load Balancer Issues
1. Check target group health in AWS Console
2. Verify health check endpoints return 200
3. Check security group rules for ALB

## Cleanup

To destroy all resources:

```bash
terraform destroy
```

**Note**: This will permanently delete all data. Ensure you have backups if needed.

## Support

For issues with this infrastructure:
1. Check AWS CloudWatch logs
2. Review Terraform state and plan output
3. Verify AWS service limits and quotas
4. Check AWS service health dashboard

## Additional Resources

- [AWS ECS Best Practices](https://docs.aws.amazon.com/AmazonECS/latest/bestpracticesguide/)
- [Terraform AWS Provider Documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS Well-Architected Framework](https://aws.amazon.com/architecture/well-architected/)