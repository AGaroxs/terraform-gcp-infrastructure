mock_provider "google" {
  override_during = plan
}

variables {
  project_id      = "example-dev-123456"
  region          = "us-central1"
  service_name    = "api"
  service_role    = "backend"
  service_account = "api-dev@example-dev-123456.iam.gserviceaccount.com"
  image           = "us-central1-docker.pkg.dev/example-dev-123456/apps/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
  network = {
    network_id = "projects/example-dev-123456/global/networks/app-dev"
    subnet_id  = "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
  }
  runtime = {
    instance_connection_name = "example-dev-123456:us-central1:app-dev"
    database_name            = "app"
    bucket_name              = "example-dev-app-objects"
  }
}

run "backend_with_pinned_secret" {
  command = plan
  variables {
    secret_env = { APP_TOKEN = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  assert {
    condition = (
      !google_cloud_run_v2_service.this.invoker_iam_disabled &&
      google_cloud_run_v2_service.this.template[0].vpc_access[0].egress == "PRIVATE_RANGES_ONLY" &&
      { for item in google_cloud_run_v2_service.this.template[0].containers[0].env : item.name => item.value } == {
        INSTANCE_CONNECTION_NAME = var.runtime.instance_connection_name
        DATABASE_NAME            = var.runtime.database_name
        BUCKET_NAME              = var.runtime.bucket_name
        APP_TOKEN                = tostring(null)
      }
    )
    error_message = "Keep authentication, private egress and exactly three plain data identifiers."
  }
  assert {
    condition = one([
      for item in google_cloud_run_v2_service.this.template[0].containers[0].env :
      item.value_source[0].secret_key_ref[0].secret == "app_token" &&
      item.value_source[0].secret_key_ref[0].version == "3" if item.name == "APP_TOKEN"
    ])
    error_message = "Preserve the secret reference and numeric version."
  }
}

run "frontend_with_backend_origin" {
  command = plan
  variables {
    service_role    = "frontend"
    service_name    = "web"
    service_account = "web-dev@example-dev-123456.iam.gserviceaccount.com"
    network         = null
    image           = "us-central1-docker.pkg.dev/example-dev-123456/apps/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    runtime         = { backend_url = "https://api-123456789012.us-central1.run.app" }
  }
  assert {
    condition = (
      !google_cloud_run_v2_service.this.invoker_iam_disabled &&
      length(google_cloud_run_v2_service.this.template[0].vpc_access) == 0 &&
      one(google_cloud_run_v2_service.this.template[0].containers[0].env).name == "BACKEND_URL" &&
      one(google_cloud_run_v2_service.this.template[0].containers[0].env).value == var.runtime.backend_url
    )
    error_message = "Only the backend origin belongs on the frontend."
  }
}

run "reject_frontend_with_database" {
  command = plan
  variables {
    service_role    = "frontend"
    service_name    = "web"
    service_account = "web-dev@example-dev-123456.iam.gserviceaccount.com"
    network         = null
    image           = "us-central1-docker.pkg.dev/example-dev-123456/apps/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  }
  expect_failures = [var.runtime]
}

run "reject_frontend_with_api_image" {
  command = plan
  variables {
    service_role = "frontend"
    network      = null
    runtime      = { backend_url = "https://api-123456789012.us-central1.run.app" }
  }
  expect_failures = [var.runtime]
}

run "reject_backend_with_web_image" {
  command = plan
  variables {
    image = "us-central1-docker.pkg.dev/example-dev-123456/apps/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  }
  expect_failures = [var.runtime]
}

run "reject_url_with_path" {
  command = plan
  variables {
    service_role    = "frontend"
    service_name    = "web"
    service_account = "web-dev@example-dev-123456.iam.gserviceaccount.com"
    network         = null
    image           = "us-central1-docker.pkg.dev/example-dev-123456/apps/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    runtime         = { backend_url = "https://api-123456789012.us-central1.run.app/admin" }
  }
  expect_failures = [var.runtime]
}

run "reject_foreign_host" {
  command = plan
  variables {
    service_role    = "frontend"
    service_name    = "web"
    service_account = "web-dev@example-dev-123456.iam.gserviceaccount.com"
    network         = null
    image           = "us-central1-docker.pkg.dev/example-dev-123456/apps/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    runtime         = { backend_url = "https://api.run.app.example.invalid" }
  }
  expect_failures = [var.runtime]
}

run "reject_revision_tag" {
  command = plan
  variables {
    service_role = "frontend"
    network      = null
    image        = "us-central1-docker.pkg.dev/example-dev-123456/apps/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    runtime      = { backend_url = "https://canary---api-123456789012.us-central1.run.app" }
  }
  expect_failures = [var.runtime]
}

run "reject_backend_with_url" {
  command = plan
  variables {
    runtime = {
      backend_url              = "https://api-123456789012.us-central1.run.app"
      instance_connection_name = "example-dev-123456:us-central1:app-dev"
      database_name            = "app"
      bucket_name              = "example-dev-app-objects"
    }
  }
  expect_failures = [var.runtime]
}

run "reject_missing_bucket" {
  command = plan
  variables {
    runtime = {
      instance_connection_name = "example-dev-123456:us-central1:app-dev"
      database_name            = "app"
    }
  }
  expect_failures = [var.runtime]
}

run "reject_missing_database" {
  command = plan
  variables {
    runtime = {
      instance_connection_name = "example-dev-123456:us-central1:app-dev"
      bucket_name              = "example-dev-app-objects"
    }
  }
  expect_failures = [var.runtime]
}

run "reject_foreign_instance" {
  command = plan
  variables {
    runtime = {
      instance_connection_name = "example-stg-123456:us-central1:app-dev"
      database_name            = "app"
      bucket_name              = "example-dev-app-objects"
    }
  }
  expect_failures = [var.runtime]
}

run "reject_bucket_uri" {
  command = plan
  variables {
    runtime = {
      instance_connection_name = "example-dev-123456:us-central1:app-dev"
      database_name            = "app"
      bucket_name              = "gs://example-dev-app-objects"
    }
  }
  expect_failures = [var.runtime]
}

run "reject_database_uri" {
  command = plan
  variables {
    runtime = {
      instance_connection_name = "example-dev-123456:us-central1:app-dev"
      database_name            = "postgresql://example.invalid/app"
      bucket_name              = "example-dev-app-objects"
    }
  }
  expect_failures = [var.runtime]
}

run "reject_x_google_test_secret" {
  command = plan
  variables {
    secret_env = { X_GOOGLE_TEST = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_google_application_credentials_secret" {
  command = plan
  variables {
    secret_env = { GOOGLE_APPLICATION_CREDENTIALS = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_k_service_secret" {
  command = plan
  variables {
    secret_env = { K_SERVICE = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_instance_connection_name_secret" {
  command = plan
  variables {
    secret_env = { INSTANCE_CONNECTION_NAME = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_database_name_secret" {
  command = plan
  variables {
    secret_env = { DATABASE_NAME = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_bucket_name_secret" {
  command = plan
  variables {
    secret_env = { BUCKET_NAME = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_backend_url_secret" {
  command = plan
  variables {
    secret_env = { BACKEND_URL = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  expect_failures = [var.secret_env]
}
