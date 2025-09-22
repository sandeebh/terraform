output "cluster_id" {
  description = "ECS cluster ID"
  value       = aws_ecs_cluster.main.id
}

output "cluster_arn" {
  description = "ECS cluster ARN"
  value       = aws_ecs_cluster.main.arn
}

output "load_balancer_dns_name" {
  description = "DNS name of the load balancer"
  value       = aws_lb.main.dns_name
}

output "load_balancer_zone_id" {
  description = "Zone ID of the load balancer"
  value       = aws_lb.main.zone_id
}

output "load_balancer_arn" {
  description = "ARN of the load balancer"
  value       = aws_lb.main.arn
}

output "target_group_arns" {
  description = "Map of service names to target group ARNs"
  value = {
    for name, tg in aws_lb_target_group.services : name => tg.arn
  }
}

output "service_arns" {
  description = "Map of service names to ECS service ARNs"
  value = {
    for name, service in aws_ecs_service.services : name => service.id
  }
}

output "task_definition_arns" {
  description = "Map of service names to task definition ARNs"
  value = {
    for name, td in aws_ecs_task_definition.services : name => td.arn
  }
}

output "cloudwatch_log_groups" {
  description = "Map of service names to CloudWatch log group names"
  value = {
    for name, lg in aws_cloudwatch_log_group.services : name => lg.name
  }
}

output "ecs_execution_role_arn" {
  description = "ARN of the ECS execution role"
  value       = aws_iam_role.ecs_execution_role.arn
}

output "ecs_task_role_arn" {
  description = "ARN of the ECS task role"
  value       = aws_iam_role.ecs_task_role.arn
}