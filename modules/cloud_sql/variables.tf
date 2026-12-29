variable "project_id" {
  description = "Google Cloud project ID that owns the Cloud SQL instance."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "Use a 6-30 character project ID starting with a lowercase letter and ending with a letter or digit."
  }
}

variable "region" {
  description = "Single Google Cloud region for the Cloud SQL instance, such as us-central1."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[1-9][0-9]*$", var.region))
    error_message = "Use a lowercase region such as us-central1, excluding zones and multi-region codes."
  }
}

variable "environment" {
  description = "Choose development, staging or production explicitly."
  type        = string
  nullable    = false

  validation {
    condition     = contains(["development", "staging", "production"], var.environment)
    error_message = "Choose development, staging or production explicitly."
  }
}

variable "private_network" {
  description = "Pass the same-project network_id output after private services access is ready."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^projects/${var.project_id}/global/networks/[a-z]([a-z0-9-]{0,61}[a-z0-9])?$", var.private_network))
    error_message = "Pass the same-project network_id output after private services access is ready."
  }
}

variable "instance_name" {
  description = "Use 1-63 lowercase letters, digits or hyphens, starting with a letter and ending with a letter or digit."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,61}[a-z0-9])?$", var.instance_name))
    error_message = "Use 1-63 lowercase letters, digits or hyphens, starting with a letter and ending with a letter or digit."
  }
}

variable "database_name" {
  description = "Use a lowercase SQL identifier up to 63 characters, excluding system databases."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9_]{0,62}$", var.database_name)) && !contains(["postgres", "template0", "template1", "cloudsqladmin"], var.database_name)
    error_message = "Use a lowercase SQL identifier up to 63 characters, excluding system databases."
  }
}

variable "database_version" {
  description = "Choose POSTGRES_18 or POSTGRES_17."
  type        = string
  default     = "POSTGRES_18"
  nullable    = false

  validation {
    condition     = contains(["POSTGRES_18", "POSTGRES_17"], var.database_version)
    error_message = "Choose POSTGRES_18 or POSTGRES_17."
  }
}

variable "tier" {
  description = "Choose db-custom-1-3840 or db-custom-2-7680 for Enterprise dedicated CPU capacity."
  type        = string
  default     = "db-custom-1-3840"
  nullable    = false

  validation {
    condition     = contains(["db-custom-1-3840", "db-custom-2-7680"], var.tier)
    error_message = "Choose db-custom-1-3840 or db-custom-2-7680 for Enterprise dedicated CPU capacity."
  }
}

variable "availability_type" {
  description = "Choose ZONAL or REGIONAL availability."
  type        = string
  default     = "ZONAL"
  nullable    = false

  validation {
    condition     = contains(["ZONAL", "REGIONAL"], var.availability_type)
    error_message = "Choose ZONAL or REGIONAL availability."
  }
}

variable "recovery" {
  description = "Protection for the instance and database, daily backup count and point-in-time recovery."
  type = object({
    deletion_protection    = optional(bool, true)
    retained_backups       = optional(number, 7)
    point_in_time_recovery = optional(bool, true)
  })
  default  = {}
  nullable = false

  validation {
    condition     = floor(var.recovery.retained_backups) == var.recovery.retained_backups && var.recovery.retained_backups >= 1 && var.recovery.retained_backups <= 365
    error_message = "Retain 1 to 365 whole daily backups."
  }

  validation {
    condition     = var.environment != "production" || (var.recovery.deletion_protection && var.recovery.point_in_time_recovery && var.recovery.retained_backups >= 7)
    error_message = "Production requires deletion protection, point-in-time recovery and at least seven daily backups."
  }

  validation {
    condition     = var.availability_type != "REGIONAL" || var.recovery.point_in_time_recovery
    error_message = "Regional availability requires point-in-time recovery."
  }
}
