variable "public_subnet_id" {
  description = "ID of the public subnet where bastion will be deployed"
  type        = string
}

variable "bastion_security_group_id" {
  description = "ID of the security group for bastion host"
  type        = string
}

variable "key_name" {
  description = "AWS Key Pair name for bastion host"
  type        = string
}

variable "instance_type" {
  description = "Instance type for bastion host"
  type        = string
  default     = "t3.micro"
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "project_name" {
  description = "Name of the project"
  type        = string
}