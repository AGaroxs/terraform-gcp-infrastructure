variable "project_id" {
  description = "Google Cloud project ID that owns the VPC and private services allocation."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "Use a 6-30 character project ID starting with a lowercase letter and ending with a letter or digit."
  }
}

variable "network_name" {
  description = "VPC name, limited to 56 characters to leave space for the -subnet and -psa suffixes."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,54}[a-z0-9])?$", var.network_name))
    error_message = "Use 1-56 lowercase letters, digits or hyphens. Start with a letter and end with a letter or digit."
  }
}

variable "region" {
  description = "Single Google Cloud region for the backend subnet, such as us-central1."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[1-9][0-9]*$", var.region))
    error_message = "Use a lowercase region such as us-central1, excluding zones and multi-region codes."
  }
}

locals {
  # Check both endpoints so a supernet starting in private space cannot extend outside it.
  private_ipv4 = "^(10[.]|172[.](1[6-9]|2[0-9]|3[01])[.]|192[.]168[.])"

  subnet_base     = cidrhost(var.subnet_cidr, 0)
  services_base   = cidrhost(var.private_services_cidr, 0)
  subnet_prefix   = tonumber(split("/", var.subnet_cidr)[1])
  services_prefix = tonumber(split("/", var.private_services_cidr)[1])
  common_prefix   = min(local.subnet_prefix, local.services_prefix)
}

variable "subnet_cidr" {
  description = "Canonical RFC 1918 IPv4 primary range for Direct VPC egress, /26 or larger."
  type        = string
  nullable    = false

  validation {
    condition = try(
      cidrsubnet(var.subnet_cidr, 0, 0) == var.subnet_cidr &&
      alltrue([for host in [0, -1] : can(regex(local.private_ipv4, cidrhost(var.subnet_cidr, host)))]) &&
      tonumber(split("/", var.subnet_cidr)[1]) <= 26,
      false
    )
    error_message = "Use an aligned RFC 1918 IPv4 subnet of /26 or larger, such as 10.40.0.0/25."
  }
}

variable "required_subnet_ips" {
  description = "Usable IPv4 addresses required during peak rollout, including retained addresses and spare capacity."
  type        = number
  nullable    = false

  validation {
    condition     = var.required_subnet_ips > 0 && floor(var.required_subnet_ips) == var.required_subnet_ips
    error_message = "required_subnet_ips must be a positive whole number."
  }
}

variable "private_services_cidr" {
  description = "Separate canonical RFC 1918 IPv4 allocation for private services access, /24 or larger."
  type        = string
  nullable    = false

  validation {
    condition = try(
      cidrsubnet(var.private_services_cidr, 0, 0) == var.private_services_cidr &&
      alltrue([for host in [0, -1] : can(regex(local.private_ipv4, cidrhost(var.private_services_cidr, host)))]) &&
      tonumber(split("/", var.private_services_cidr)[1]) <= 24,
      false
    )
    error_message = "Use an aligned RFC 1918 IPv4 allocation of /24 or larger, such as 10.41.0.0/16."
  }
}
