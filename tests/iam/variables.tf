variable "accounts" {
  description = "Distinct service account emails for the synthetic workload project."
  type = object({
    frontend  = string
    backend   = string
    migration = string
    publisher = string
    deployer  = string
  })
  nullable = false

  validation {
    condition = alltrue([
      for email in values(var.accounts) :
      can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]@example-dev-123456[.]iam[.]gserviceaccount[.]com$", email))
    ])
    error_message = "Use dedicated service accounts from the example project."
  }

  validation {
    condition     = length(distinct(values(var.accounts))) == length(var.accounts)
    error_message = "Runtime, migration, publishing and deployment identities must be distinct."
  }
}

variable "backend_invoker" {
  description = "Only the frontend service account may invoke the backend."
  type        = string
  nullable    = false

  validation {
    condition     = var.backend_invoker == "serviceAccount:${var.accounts.frontend}"
    error_message = "Bind the frontend service account alone to the backend."
  }
}

variable "object_roles" {
  description = "Optional backend operations on the application bucket."
  type        = set(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for role in var.object_roles : contains(["roles/storage.objectViewer", "roles/storage.objectCreator"], role)])
    error_message = "Only object viewing and creation are permitted."
  }
}

variable "secret_versions" {
  description = "Selected unversioned secret IDs mapped to the approved numeric revision."
  type        = map(number)
  default     = {}
  nullable    = false

  validation {
    condition = alltrue([for id, version in var.secret_versions :
      id == "projects/example-dev-123456/secrets/app_token" && version == 3
    ])
    error_message = "Only the reviewed app_token version 3 is available to this revision."
  }
}
