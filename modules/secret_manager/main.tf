resource "google_secret_manager_secret" "this" {
  for_each = toset(var.secret_names)

  project             = var.project_id
  secret_id           = each.key
  deletion_protection = true

  replication {
    dynamic "auto" {
      for_each = var.replication_mode == "automatic" ? [1] : []
      content {}
    }

    dynamic "user_managed" {
      for_each = var.replication_mode == "user_managed" ? [1] : []
      content {
        dynamic "replicas" {
          for_each = toset(var.replica_locations)
          content {
            location = replicas.value
          }
        }
      }
    }
  }
}
