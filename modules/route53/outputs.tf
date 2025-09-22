output "hosted_zone_id" {
  description = "ID of the hosted zone"
  value       = local.hosted_zone_id
}

output "hosted_zone_name_servers" {
  description = "Name servers for the hosted zone (if created)"
  value       = var.create_hosted_zone ? aws_route53_zone.main[0].name_servers : null
}

output "domain_records" {
  description = "Map of created domain records"
  value = merge(
    var.enable_main_domain ? { "main" = var.domain_name } : {},
    var.enable_www_subdomain ? { "www" = "www.${var.domain_name}" } : {},
    var.enable_api_subdomain ? { "api" = "api.${var.domain_name}" } : {},
    { for k, v in var.service_subdomains : k => "${v}.${var.domain_name}" }
  )
}