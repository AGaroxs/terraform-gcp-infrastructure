# Access remains private by default; callers manage least-privilege IAM bindings separately.
resource "google_artifact_registry_repository" "this" {
  project                = var.project_id
  location               = var.location
  repository_id          = var.repository_id
  description            = var.description
  format                 = "DOCKER"
  mode                   = "STANDARD_REPOSITORY"
  labels                 = var.labels
  kms_key_name           = var.kms_key_name
  cleanup_policy_dry_run = var.cleanup_policy.dry_run

  cleanup_policies {
    id     = "keep-recent-versions"
    action = "KEEP"

    most_recent_versions {
      keep_count = var.cleanup_policy.keep_recent_count
    }
  }

  dynamic "cleanup_policies" {
    for_each = length(var.cleanup_policy.protected_tag_prefixes) > 0 ? [1] : []

    content {
      id     = "keep-protected-tags"
      action = "KEEP"

      condition {
        tag_state    = "TAGGED"
        tag_prefixes = var.cleanup_policy.protected_tag_prefixes
      }
    }
  }

  cleanup_policies {
    id     = "delete-old-untagged"
    action = "DELETE"

    condition {
      tag_state  = "UNTAGGED"
      older_than = "${var.cleanup_policy.untagged_older_than_days * 86400}s"
    }
  }

  dynamic "cleanup_policies" {
    for_each = var.cleanup_policy.tagged_older_than_days != null ? [1] : []

    content {
      id     = "delete-old-tagged"
      action = "DELETE"

      condition {
        tag_state  = "TAGGED"
        older_than = "${var.cleanup_policy.tagged_older_than_days * 86400}s"
      }
    }
  }
}
