# ECS Cluster
resource "aws_ecs_cluster" "main" {
  name = "${var.project_name}-cluster"

  setting {
    name  = "containerInsights"
    value = var.enable_container_insights ? "enabled" : "disabled"
  }

  tags = {
    Name        = "${var.project_name}-cluster"
    Environment = var.environment
  }
}

# Application Load Balancer
resource "aws_lb" "main" {
  name               = "${var.project_name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [var.alb_security_group_id]
  subnets            = var.public_subnet_ids

  enable_deletion_protection = var.enable_deletion_protection

  tags = {
    Name        = "${var.project_name}-alb"
    Environment = var.environment
  }
}

# ALB Target Groups (one for each service)
resource "aws_lb_target_group" "services" {
  for_each = var.services

  name        = "${var.project_name}-${each.key}-tg"
  port        = each.value.container_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = each.value.health_check_path
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = {
    Name        = "${var.project_name}-${each.key}-tg"
    Environment = var.environment
    Service     = each.key
  }
}

# ALB HTTP Listener (redirects to HTTPS if SSL is enabled)
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = var.ssl_certificate_arn != null ? "redirect" : "forward"

    dynamic "redirect" {
      for_each = var.ssl_certificate_arn != null ? [1] : []
      content {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }

    dynamic "forward" {
      for_each = var.ssl_certificate_arn == null ? [1] : []
      content {
        target_group {
          arn = aws_lb_target_group.services["backend"].arn
        }
      }
    }
  }

  tags = {
    Name        = "${var.project_name}-alb-http-listener"
    Environment = var.environment
  }
}

# ALB HTTPS Listener (only if SSL certificate is provided)
resource "aws_lb_listener" "https" {
  count             = var.ssl_certificate_arn != null ? 1 : 0
  load_balancer_arn = aws_lb.main.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.ssl_certificate_arn

  default_action {
    type = "forward"
    forward {
      target_group {
        arn = aws_lb_target_group.services["backend"].arn
      }
    }
  }

  tags = {
    Name        = "${var.project_name}-alb-https-listener"
    Environment = var.environment
  }
}

# ALB Listener Rules for HTTP (path-based routing)
resource "aws_lb_listener_rule" "http_service_routing" {
  for_each = var.ssl_certificate_arn == null ? { for k, v in var.services : k => v if k != "backend" } : {}

  listener_arn = aws_lb_listener.http.arn
  priority     = each.value.priority

  action {
    type = "forward"
    forward {
      target_group {
        arn = aws_lb_target_group.services[each.key].arn
      }
    }
  }

  condition {
    path_pattern {
      values = each.value.path_patterns
    }
  }

  tags = {
    Name        = "${var.project_name}-${each.key}-http-rule"
    Environment = var.environment
    Service     = each.key
  }
}

# ALB Listener Rules for HTTPS (path-based routing)
resource "aws_lb_listener_rule" "https_service_routing" {
  for_each = var.ssl_certificate_arn != null ? { for k, v in var.services : k => v if k != "backend" } : {}

  listener_arn = aws_lb_listener.https[0].arn
  priority     = each.value.priority

  action {
    type = "forward"
    forward {
      target_group {
        arn = aws_lb_target_group.services[each.key].arn
      }
    }
  }

  condition {
    path_pattern {
      values = each.value.path_patterns
    }
  }

  tags = {
    Name        = "${var.project_name}-${each.key}-https-rule"
    Environment = var.environment
    Service     = each.key
  }
}

# ALB Listener Rules for Host-based routing (subdomains)
resource "aws_lb_listener_rule" "subdomain_routing" {
  for_each = var.ssl_certificate_arn != null && var.enable_subdomain_routing ? var.service_subdomains : {}

  listener_arn = aws_lb_listener.https[0].arn
  priority     = var.services[each.key].priority + 1000  # Higher priority for subdomain routing

  action {
    type = "forward"
    forward {
      target_group {
        arn = aws_lb_target_group.services[each.key].arn
      }
    }
  }

  condition {
    host_header {
      values = [each.value]
    }
  }

  tags = {
    Name        = "${var.project_name}-${each.key}-subdomain-rule"
    Environment = var.environment
    Service     = each.key
  }
}

# ECS Task Definitions
resource "aws_ecs_task_definition" "services" {
  for_each = var.services

  family                   = "${var.project_name}-${each.key}"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = each.value.cpu
  memory                   = each.value.memory
  execution_role_arn       = aws_iam_role.ecs_execution_role.arn
  task_role_arn           = aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([
    {
      name  = each.key
      image = "${each.value.repository_url}:${each.value.image_tag}"

      portMappings = [
        {
          containerPort = each.value.container_port
          protocol      = "tcp"
        }
      ]

      environment = concat(
        [
          {
            name  = "NODE_ENV"
            value = var.environment
          },
          {
            name  = "SERVICE_NAME"
            value = each.key
          }
        ],
        each.value.environment_variables
      )

      secrets = each.value.secrets

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.services[each.key].name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "ecs"
        }
      }

      healthCheck = {
        command = ["CMD-SHELL", "curl -f http://localhost:${each.value.container_port}${each.value.health_check_path} || exit 1"]
        interval = 30
        timeout = 5
        retries = 3
        startPeriod = 60
      }
    }
  ])

  tags = {
    Name        = "${var.project_name}-${each.key}-task"
    Environment = var.environment
    Service     = each.key
  }
}

# ECS Services
resource "aws_ecs_service" "services" {
  for_each = var.services

  name            = "${var.project_name}-${each.key}-service"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.services[each.key].arn
  desired_count   = each.value.desired_count
  launch_type     = "FARGATE"

  network_configuration {
    security_groups  = [var.ecs_security_group_id]
    subnets          = var.private_subnet_ids
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.services[each.key].arn
    container_name   = each.key
    container_port   = each.value.container_port
  }


  depends_on = [aws_lb_listener.http, aws_lb_listener.https]

  tags = {
    Name        = "${var.project_name}-${each.key}-service"
    Environment = var.environment
    Service     = each.key
  }
}

# CloudWatch Log Groups
resource "aws_cloudwatch_log_group" "services" {
  for_each = var.services

  name              = "/ecs/${var.project_name}/${each.key}"
  retention_in_days = var.log_retention_days

  tags = {
    Name        = "${var.project_name}-${each.key}-logs"
    Environment = var.environment
    Service     = each.key
  }
}

# ECS Execution Role
resource "aws_iam_role" "ecs_execution_role" {
  name = "${var.project_name}-ecs-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.project_name}-ecs-execution-role"
    Environment = var.environment
  }
}

resource "aws_iam_role_policy_attachment" "ecs_execution_role_policy" {
  role       = aws_iam_role.ecs_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# ECS Task Role
resource "aws_iam_role" "ecs_task_role" {
  name = "${var.project_name}-ecs-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.project_name}-ecs-task-role"
    Environment = var.environment
  }
}

# Additional IAM policies for ECS tasks (customize based on your needs)
resource "aws_iam_role_policy" "ecs_task_policy" {
  name = "${var.project_name}-ecs-task-policy"
  role = aws_iam_role.ecs_task_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ssm:GetParameter",
          "ssm:GetParameters",
          "ssm:GetParametersByPath",
          "secretsmanager:GetSecretValue"
        ]
        Resource = "*"
      }
    ]
  })
}