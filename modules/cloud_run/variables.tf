variable "project_id" {
  description = "Google Cloud project ID that owns the Cloud Run service."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "Use a 6-30 character project ID starting with a lowercase letter and ending with a letter or digit."
  }
}

variable "region" {
  description = "Single Google Cloud region for the Cloud Run service, such as us-central1."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[1-9][0-9]*$", var.region))
    error_message = "Use a lowercase region such as us-central1, excluding zones and multi-region codes."
  }
}

variable "service_name" {
  description = "Use a 1-49 character service name starting with a lowercase letter, with lowercase letters, digits and internal hyphens."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,47}[a-z0-9])?$", var.service_name))
    error_message = "Use a 1-49 character service name starting with a lowercase letter, with lowercase letters, digits and internal hyphens."
  }
}

variable "service_role" {
  description = "Choose frontend or backend."
  type        = string
  nullable    = false

  validation {
    condition     = contains(["frontend", "backend"], var.service_role)
    error_message = "Choose frontend or backend."
  }
}

variable "service_account" {
  description = "Supply a dedicated runtime service account email in the workload project."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]@${var.project_id}[.]iam[.]gserviceaccount[.]com$", var.service_account))
    error_message = "Supply a dedicated runtime service account email in the workload project."
  }
}

variable "image" {
  description = "Supply a same-project regional Artifact Registry image pinned to a lowercase SHA-256 digest."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^${var.region}-docker[.]pkg[.]dev/${var.project_id}/[a-z]([a-z0-9-]{0,61}[a-z0-9])?/[a-z0-9]+([._-][a-z0-9]+)*@sha256:[a-f0-9]{64}$", var.image))
    error_message = "Supply a same-project regional Artifact Registry image pinned to a lowercase SHA-256 digest."
  }
}

variable "public_access" {
  description = "Disable the Invoker IAM check only for an explicitly public frontend."
  type        = bool
  default     = false
  nullable    = false

  validation {
    condition     = !var.public_access || var.service_role == "frontend"
    error_message = "Only a frontend can allow unauthenticated invocation."
  }
}

variable "scaling" {
  description = "Per-revision instance bounds and maximum concurrent requests per instance."
  type = object({
    min_instances = optional(number, 0)
    max_instances = optional(number, 3)
    concurrency   = optional(number, 40)
  })
  default  = {}
  nullable = false

  validation {
    condition = (
      floor(var.scaling.min_instances) == var.scaling.min_instances &&
      floor(var.scaling.max_instances) == var.scaling.max_instances &&
      var.scaling.min_instances >= 0 && var.scaling.min_instances <= var.scaling.max_instances &&
      var.scaling.max_instances >= 1 && var.scaling.max_instances <= 20
    )
    error_message = "Use whole instance counts with 0 <= min <= max and max between 1 and 20."
  }

  validation {
    condition     = floor(var.scaling.concurrency) == var.scaling.concurrency && var.scaling.concurrency >= 1 && var.scaling.concurrency <= 1000
    error_message = "Concurrency must be a whole number from 1 to 1000."
  }
}

variable "network" {
  description = "Paired network module outputs required for the backend. Omit for the frontend."
  type = object({
    network_id = string
    subnet_id  = string
  })
  default = null

  validation {
    condition     = (var.service_role == "backend") == (var.network != null)
    error_message = "Supply Direct VPC networking for the backend only."
  }

  validation {
    condition = var.network == null ? true : try(
      can(regex("^projects/${var.project_id}/global/networks/[a-z]([a-z0-9-]{0,54}[a-z0-9])?$", var.network.network_id)) &&
      var.network.subnet_id == "projects/${var.project_id}/regions/${var.region}/subnetworks/${basename(var.network.network_id)}-subnet",
      false
    )
    error_message = "Use the same project's network and matching regional NAME-subnet from modules/network."
  }
}

variable "secret_env" {
  description = "Backend environment names mapped to unversioned secret IDs and positive version numbers."
  type = map(object({
    secret_id = string
    version   = number
  }))
  default  = {}
  nullable = false

  validation {
    condition     = length(var.secret_env) == 0 || var.service_role == "backend"
    error_message = "The frontend must not consume backend secrets."
  }

  validation {
    condition = alltrue([for name, ref in var.secret_env : try(
      can(regex("^[A-Z_][A-Z0-9_]*$", name)) &&
      !contains(["PORT", "K_SERVICE", "K_REVISION", "K_CONFIGURATION", "GOOGLE_APPLICATION_CREDENTIALS"], name) &&
      can(regex("^projects/${var.project_id}/secrets/[a-zA-Z0-9_-]{1,255}$", ref.secret_id)) &&
      ref.version >= 1 && floor(ref.version) == ref.version,
      false
    )])
    error_message = "Use non-reserved uppercase environment names, same-project secret IDs and positive integer versions."
  }
}
