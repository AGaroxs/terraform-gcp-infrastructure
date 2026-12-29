# Synthetic test fixture. Environment roots and privileged operators own real assignments.
locals {
  project_id               = "example-dev-123456"
  region                   = "us-central1"
  repository_uri           = "us-central1-docker.pkg.dev/example-dev-123456/apps"
  instance_connection_name = "example-dev-123456:us-central1:app-dev"
  instance                 = split(":", local.instance_connection_name)[2]
  database_accounts = {
    backend   = var.accounts.backend
    migration = var.accounts.migration
  }
}

resource "google_artifact_registry_repository_iam_member" "publisher" {
  project    = local.project_id
  location   = local.region
  repository = basename(local.repository_uri)
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${var.accounts.publisher}"
}

resource "google_cloud_run_v2_service_iam_member" "invoke" {
  project  = local.project_id
  location = local.region
  name     = "api"
  role     = "roles/run.invoker"
  member   = var.backend_invoker
}

resource "google_storage_bucket_iam_member" "objects" {
  for_each = var.object_roles
  bucket   = "example-dev-app-objects"
  role     = each.key
  member   = "serviceAccount:${var.accounts.backend}"
}

resource "google_secret_manager_secret_iam_member" "read" {
  for_each  = var.secret_versions
  project   = local.project_id
  secret_id = basename(each.key)
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${var.accounts.backend}"

  condition {
    title = "pinned-version-${each.value}"
    # Secret Manager evaluates the project number in the resource name.
    expression = "resource.name == 'projects/123456789012/secrets/${basename(each.key)}/versions/${each.value}'"
  }
}

resource "google_project_iam_member" "database" {
  for_each = {
    for pair in setproduct(keys(local.database_accounts), ["roles/cloudsql.client", "roles/cloudsql.instanceUser"]) :
    "${pair[0]}/${pair[1]}" => { account = local.database_accounts[pair[0]], role = pair[1] }
  }
  project = local.project_id
  role    = each.value.role
  member  = "serviceAccount:${each.value.account}"

  condition {
    title      = "only-${local.instance}"
    expression = "resource.type == 'sqladmin.googleapis.com/Instance' && resource.name == 'projects/${local.project_id}/instances/${local.instance}'"
  }
}

resource "google_sql_user" "login" {
  for_each        = local.database_accounts
  project         = local.project_id
  instance        = local.instance
  type            = "CLOUD_IAM_SERVICE_ACCOUNT"
  name            = trimsuffix(each.value, ".gserviceaccount.com")
  deletion_policy = "PREVENT"
}
