variable "project_name" {
  description = "Name of the project"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "domain_name" {
  description = "Domain name for the application"
  type        = string
}

variable "create_hosted_zone" {
  description = "Whether to create a new hosted zone or use existing one"
  type        = bool
  default     = false
}

variable "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  type        = string
}

variable "alb_zone_id" {
  description = "Zone ID of the Application Load Balancer"
  type        = string
}

variable "enable_main_domain" {
  description = "Enable DNS record for main domain (example.com)"
  type        = bool
  default     = true
}

variable "enable_www_subdomain" {
  description = "Enable DNS record for www subdomain (www.example.com)"
  type        = bool
  default     = true
}

variable "enable_api_subdomain" {
  description = "Enable DNS record for API subdomain (api.example.com)"
  type        = bool
  default     = true
}

variable "service_subdomains" {
  description = "Map of service subdomains to create (e.g., {billing = 'billing', workflow = 'workflow'})"
  type        = map(string)
  default     = {}
}