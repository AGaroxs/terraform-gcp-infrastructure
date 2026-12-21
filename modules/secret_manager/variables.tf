variable "project_id" {
  description = "Google Cloud project ID for all secret containers."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "Use a 6-30 character project ID starting with a lowercase letter and ending with a letter or digit."
  }
}

variable "secret_names" {
  description = "Unique Secret Manager identifiers in this project. Supply names only."
  type        = list(string)
  nullable    = false

  validation {
    condition = (
      length(var.secret_names) > 0 &&
      length(distinct(var.secret_names)) == length(var.secret_names) &&
      alltrue([for name in var.secret_names : can(regex("^[a-zA-Z0-9_-]{1,255}$", name))])
    )
    error_message = "Provide at least one unique name. Use 1-255 ASCII letters, digits, hyphens or underscores per name."
  }
}

variable "replication_mode" {
  description = "Replication policy shared by all containers. Null defaults to automatic."
  type        = string
  nullable    = false
  default     = "automatic"

  validation {
    condition     = contains(["automatic", "user_managed"], var.replication_mode)
    error_message = "Select automatic or user_managed replication."
  }
}

variable "replica_locations" {
  description = "Distinct lowercase regions required only for user_managed replication. Null defaults to an empty list."
  type        = list(string)
  nullable    = false
  default     = []

  validation {
    condition = (
      length(distinct(var.replica_locations)) == length(var.replica_locations) &&
      alltrue([for region in var.replica_locations : can(regex("^[a-z]+-[a-z]+[0-9]+$", region))])
    )
    error_message = "Use distinct single regions such as us-central1."
  }

  validation {
    condition     = var.replication_mode == "user_managed" ? length(var.replica_locations) > 0 : length(var.replica_locations) == 0
    error_message = "Specify one or more replica locations for user_managed and none for automatic replication."
  }
}
