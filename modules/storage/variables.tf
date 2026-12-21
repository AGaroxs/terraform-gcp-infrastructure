variable "project_id" {
  description = "Google Cloud project ID for the application bucket."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "Use a 6-30 character project ID starting with a lowercase letter and ending with a letter or digit."
  }
}

variable "bucket_name" {
  description = "Globally unique application bucket name using lowercase letters, digits and internal hyphens."
  type        = string
  nullable    = false

  validation {
    condition = (
      can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.bucket_name)) &&
      !startswith(var.bucket_name, "goog") &&
      !can(regex("g[o0][o0]gle", var.bucket_name))
    )
    error_message = "Use 3-63 lowercase letters, digits or internal hyphens. Avoid the goog prefix, google and similar spellings."
  }
}

variable "location" {
  description = "Single lowercase Google Cloud region such as us-central1."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[0-9]+$", var.location))
    error_message = "Use a single region such as us-central1, excluding multi-region and dual-region codes."
  }
}

variable "noncurrent_retention_days" {
  description = "Whole days after an object version becomes noncurrent before cleanup eligibility. Null uses the 30-day default."
  type        = number
  default     = 30
  nullable    = false

  validation {
    condition = (
      floor(var.noncurrent_retention_days) == var.noncurrent_retention_days &&
      var.noncurrent_retention_days >= 1 &&
      var.noncurrent_retention_days <= 3650
    )
    error_message = "noncurrent_retention_days must be a whole number from 1 to 3650."
  }
}

variable "access_log_bucket_name" {
  description = "Name of an existing private log destination distinct from the application bucket."
  type        = string
  nullable    = false

  validation {
    condition = (
      var.access_log_bucket_name != var.bucket_name &&
      can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.access_log_bucket_name)) &&
      !startswith(var.access_log_bucket_name, "goog") &&
      !can(regex("g[o0][o0]gle", var.access_log_bucket_name))
    )
    error_message = "Use a separate log bucket with a valid 3-63 character name containing lowercase letters, digits and internal hyphens."
  }
}
