output "broker_id" {
  description = "RabbitMQ broker ID"
  value       = aws_mq_broker.rabbitmq.id
}

output "broker_arn" {
  description = "RabbitMQ broker ARN"
  value       = aws_mq_broker.rabbitmq.arn
}

output "broker_console_url" {
  description = "RabbitMQ management console URL"
  value       = aws_mq_broker.rabbitmq.instances[0].console_url
  sensitive   = true
}

output "broker_endpoints" {
  description = "RabbitMQ broker endpoints"
  value       = aws_mq_broker.rabbitmq.instances[0].endpoints
  sensitive   = true
}

output "broker_amqp_endpoint" {
  description = "RabbitMQ AMQP endpoint"
  value       = "amqps://${replace(aws_mq_broker.rabbitmq.instances[0].endpoints[0], "amqps://", "")}"
  sensitive   = true
}