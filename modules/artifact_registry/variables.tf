variable "project_id" {
  description = "Google Cloud project ID that will own the repository."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be 6-30 characters, start with a lowercase letter, contain only lowercase letters, digits or hyphens, and end with a lowercase letter or digit."
  }
}

variable "location" {
  description = "Single Google Cloud region for the repository (for example, us-central1). Multi-region locations are rejected."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[0-9]+$", var.location))
    error_message = "location must be a single Google Cloud region name such as us-central1 or europe-west1."
  }
}

variable "repository_id" {
  description = "Artifact Registry repository ID (1-63 characters, lowercase letters, digits or hyphens)."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]{0,61}[a-z0-9])?$", var.repository_id))
    error_message = "repository_id must be 1-63 characters, start with a lowercase letter, contain only lowercase letters, digits or hyphens, and end with a lowercase letter or digit."
  }
}

variable "description" {
  description = "Human-readable repository description (1-256 characters)."
  type        = string
  default     = "Private Docker image repository managed by Terraform."
  nullable    = false

  validation {
    condition     = length(trimspace(var.description)) > 0 && length(var.description) <= 256
    error_message = "description must not be empty or whitespace-only and must be 256 characters or fewer."
  }
}

variable "labels" {
  description = "Labels applied to the repository. Keys start with a lowercase letter (1-63 characters); values allow 0-63 lowercase letters, digits, underscores or hyphens."
  type        = map(string)
  default     = {}
  nullable    = false

  validation {
    condition = alltrue([
      for k, v in var.labels :
      can(regex("^[a-z][a-z0-9_-]{0,62}$", k)) && can(regex("^[a-z0-9_-]{0,63}$", v))
    ])
    error_message = "Each label key must match ^[a-z][a-z0-9_-]{0,62}$ and each label value must match ^[a-z0-9_-]{0,63}$."
  }
}

variable "kms_key_name" {
  description = "Optional Cloud KMS CryptoKey resource name for customer-managed encryption. When null, Google-managed encryption is used."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition     = var.kms_key_name == null ? true : can(regex("^projects/[a-z][a-z0-9-]{4,28}[a-z0-9]/locations/[a-z0-9-]+/keyRings/[a-zA-Z0-9_-]{1,63}/cryptoKeys/[a-zA-Z0-9_-]{1,63}$", var.kms_key_name))
    error_message = "kms_key_name must be null or a valid Cloud KMS CryptoKey resource name (projects/<project>/locations/<location>/keyRings/<ring>/cryptoKeys/<key>)."
  }
}

variable "cleanup_policy" {
  description = <<-EOT
    Retention and cleanup settings for container images.
    - dry_run: When true (default), previews deletions in Cloud Audit Logs without removing images.
    - keep_recent_count: Number of most recent versions per package to keep (integer, 2-100, default 10) so deployed and rollback digests remain protected.
    - untagged_older_than_days: Age threshold in days for deleting untagged images (integer, 1-3650, default 30).
    - tagged_older_than_days: Optional age threshold in days for deleting tagged images (null disables tagged deletion by default; otherwise integer >= untagged_older_than_days and <= 3650).
    - protected_tag_prefixes: Optional list of unique tag prefixes kept indefinitely by a KEEP policy (for example, ["release-", "rollback-"]).
  EOT
  type = object({
    dry_run                  = optional(bool, true)
    keep_recent_count        = optional(number, 10)
    untagged_older_than_days = optional(number, 30)
    tagged_older_than_days   = optional(number, null)
    protected_tag_prefixes   = optional(list(string), [])
  })
  default  = {}
  nullable = false

  validation {
    condition = (
      floor(var.cleanup_policy.keep_recent_count) == var.cleanup_policy.keep_recent_count &&
      var.cleanup_policy.keep_recent_count >= 2 &&
      var.cleanup_policy.keep_recent_count <= 100
    )
    error_message = "cleanup_policy.keep_recent_count must be an integer between 2 and 100 to protect deployed and rollback images."
  }

  validation {
    condition = (
      floor(var.cleanup_policy.untagged_older_than_days) == var.cleanup_policy.untagged_older_than_days &&
      var.cleanup_policy.untagged_older_than_days >= 1 &&
      var.cleanup_policy.untagged_older_than_days <= 3650
    )
    error_message = "cleanup_policy.untagged_older_than_days must be an integer between 1 and 3650 days."
  }

  validation {
    condition = (
      var.cleanup_policy.tagged_older_than_days == null ? true : (
        floor(var.cleanup_policy.tagged_older_than_days) == var.cleanup_policy.tagged_older_than_days &&
        var.cleanup_policy.tagged_older_than_days >= 1 &&
        var.cleanup_policy.tagged_older_than_days <= 3650 &&
        var.cleanup_policy.tagged_older_than_days >= var.cleanup_policy.untagged_older_than_days
      )
    )
    error_message = "cleanup_policy.tagged_older_than_days must be null or an integer between untagged_older_than_days and 3650 days."
  }

  validation {
    condition = (
      alltrue([
        for p in var.cleanup_policy.protected_tag_prefixes :
        can(regex("^[A-Za-z0-9_.-]{1,128}$", p))
      ]) &&
      length(distinct(var.cleanup_policy.protected_tag_prefixes)) == length(var.cleanup_policy.protected_tag_prefixes)
    )
    error_message = "cleanup_policy.protected_tag_prefixes must contain unique non-empty prefixes matching ^[A-Za-z0-9_.-]{1,128}$."
  }
}
