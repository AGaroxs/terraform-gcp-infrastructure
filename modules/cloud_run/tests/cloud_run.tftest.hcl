mock_provider "google" {
  override_during = plan
  mock_resource "google_cloud_run_v2_service" {
    defaults = { uri = "https://example.run.app" }
  }
}

variables {
  project_id      = "example-dev-123456"
  region          = "us-central1"
  service_name    = "web"
  service_role    = "frontend"
  service_account = "web-dev@example-dev-123456.iam.gserviceaccount.com"
  image           = "us-central1-docker.pkg.dev/example-dev-123456/apps/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
}

run "authenticated_frontend" {
  command = plan

  assert {
    condition = (
      !google_cloud_run_v2_service.this.invoker_iam_disabled &&
      google_cloud_run_v2_service.this.ingress == "INGRESS_TRAFFIC_ALL" &&
      google_cloud_run_v2_service.this.deletion_protection &&
      google_cloud_run_v2_service.this.template[0].service_account == var.service_account &&
      google_cloud_run_v2_service.this.template[0].containers[0].image == var.image &&
      length(google_cloud_run_v2_service.this.template[0].containers[0].env) == 0 &&
      length(google_cloud_run_v2_service.this.template[0].vpc_access) == 0
    )
    error_message = "Keep the frontend authenticated and independent of database networking and secrets."
  }

  assert {
    condition = (
      google_cloud_run_v2_service.this.template[0].scaling[0].min_instance_count == 0 &&
      google_cloud_run_v2_service.this.template[0].scaling[0].max_instance_count == 3 &&
      google_cloud_run_v2_service.this.template[0].max_instance_request_concurrency == 40 &&
      output.service_name == "web" && output.service_url == "https://example.run.app"
    )
    error_message = "Check revision limits and canonical service outputs."
  }
}

run "public_frontend" {
  command = plan
  variables {
    public_access = true
  }
  assert {
    condition     = google_cloud_run_v2_service.this.invoker_iam_disabled && length(google_cloud_run_v2_service.this.template[0].vpc_access) == 0
    error_message = "Honor explicit frontend opt-in without attaching a VPC."
  }
}

run "authenticated_backend" {
  command = plan
  variables {
    service_role    = "backend"
    service_name    = "api"
    service_account = "api-dev@example-dev-123456.iam.gserviceaccount.com"
    image           = "us-central1-docker.pkg.dev/example-dev-123456/apps/api@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    scaling         = { min_instances = 1, max_instances = 20, concurrency = 10 }
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
    }
    secret_env = { APP_TOKEN = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  assert {
    condition = (
      !google_cloud_run_v2_service.this.invoker_iam_disabled &&
      google_cloud_run_v2_service.this.ingress == "INGRESS_TRAFFIC_ALL" &&
      google_cloud_run_v2_service.this.template[0].service_account == var.service_account &&
      google_cloud_run_v2_service.this.template[0].containers[0].image == var.image &&
      google_cloud_run_v2_service.this.template[0].scaling[0].min_instance_count == 1 &&
      google_cloud_run_v2_service.this.template[0].scaling[0].max_instance_count == 20 &&
      google_cloud_run_v2_service.this.template[0].max_instance_request_concurrency == 10
    )
    error_message = "Enforce backend authentication and apply the runtime and revision settings."
  }
  assert {
    condition = (
      google_cloud_run_v2_service.this.template[0].vpc_access[0].egress == "PRIVATE_RANGES_ONLY" &&
      google_cloud_run_v2_service.this.template[0].vpc_access[0].network_interfaces[0].network == var.network.network_id &&
      google_cloud_run_v2_service.this.template[0].vpc_access[0].network_interfaces[0].subnetwork == var.network.subnet_id &&
      one(google_cloud_run_v2_service.this.template[0].vpc_access[0].network_interfaces[0].tags) == "cloud-sql-client"
    )
    error_message = "Use the supplied VPC and subnet with the SQL connector tag."
  }
  assert {
    condition = (
      one(google_cloud_run_v2_service.this.template[0].containers[0].env).name == "APP_TOKEN" && one(google_cloud_run_v2_service.this.template[0].containers[0].env).value == null &&
      one(google_cloud_run_v2_service.this.template[0].containers[0].env).value_source[0].secret_key_ref[0].secret == "app_token" &&
      one(google_cloud_run_v2_service.this.template[0].containers[0].env).value_source[0].secret_key_ref[0].version == "3"
    )
    error_message = "Pass only a pinned Secret Manager reference."
  }
}

run "reject_role" {
  command = plan
  variables {
    service_role = "worker"
  }
  expect_failures = [var.service_role]
}

run "reject_service_name" {
  command = plan
  variables {
    service_name = "Bad_name"
  }
  expect_failures = [var.service_name]
}

run "reject_project" {
  command = plan
  variables {
    project_id = "BAD"
  }
  expect_failures = [var.project_id]
}

run "reject_region" {
  command = plan
  variables {
    region = "us-central1-a"
  }
  expect_failures = [var.region]
}

run "reject_tag" {
  command = plan
  variables {
    image = "us-central1-docker.pkg.dev/example-dev-123456/apps/web:latest"
  }
  expect_failures = [var.image]
}

run "reject_digest" {
  command = plan
  variables {
    image = "us-central1-docker.pkg.dev/example-dev-123456/apps/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  }
  expect_failures = [var.image]
}

run "reject_foreign_image" {
  command = plan
  variables {
    image = "us-central1-docker.pkg.dev/example-other-123456/apps/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  }
  expect_failures = [var.image]
}

run "reject_identity" {
  command = plan
  variables {
    service_account = "default"
  }
  expect_failures = [var.service_account]
}

run "reject_foreign_identity" {
  command = plan
  variables {
    service_account = "web-dev@example-other-123456.iam.gserviceaccount.com"
  }
  expect_failures = [var.service_account]
}

run "reject_negative_min" {
  command = plan
  variables {
    scaling = { min_instances = -1 }
  }
  expect_failures = [var.scaling]
}

run "reject_inverted_bounds" {
  command = plan
  variables {
    scaling = { min_instances = 4 }
  }
  expect_failures = [var.scaling]
}

run "reject_zero_max" {
  command = plan
  variables {
    scaling = { max_instances = 0 }
  }
  expect_failures = [var.scaling]
}

run "reject_excess_capacity" {
  command = plan
  variables {
    scaling = { max_instances = 21 }
  }
  expect_failures = [var.scaling]
}

run "reject_fractional_max" {
  command = plan
  variables {
    scaling = { max_instances = 1.5 }
  }
  expect_failures = [var.scaling]
}

run "reject_zero_concurrency" {
  command = plan
  variables {
    scaling = { concurrency = 0 }
  }
  expect_failures = [var.scaling]
}

run "reject_excess_concurrency" {
  command = plan
  variables {
    scaling = { concurrency = 1001 }
  }
  expect_failures = [var.scaling]
}

run "reject_fractional_concurrency" {
  command = plan
  variables {
    scaling = { concurrency = 1.5 }
  }
  expect_failures = [var.scaling]
}

run "reject_frontend_vpc" {
  command = plan
  variables {
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
    }
  }
  expect_failures = [var.network]
}

run "reject_frontend_secrets" {
  command = plan
  variables {
    secret_env = { APP_TOKEN = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_public_backend" {
  command = plan
  variables {
    service_role = "backend"
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
    }
    public_access = true
  }
  expect_failures = [var.public_access]
}

run "reject_missing_vpc" {
  command = plan
  variables {
    service_role = "backend"
    network      = null
  }
  expect_failures = [var.network]
}

run "reject_wrong_region" {
  command = plan
  variables {
    service_role = "backend"
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = "projects/example-dev-123456/regions/us-east1/subnetworks/app-dev-subnet"
    }
  }
  expect_failures = [var.network]
}

run "reject_mismatched_subnet" {
  command = plan
  variables {
    service_role = "backend"
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = "projects/example-dev-123456/regions/us-central1/subnetworks/other-subnet"
    }
  }
  expect_failures = [var.network]
}

run "reject_foreign_network" {
  command = plan
  variables {
    service_role = "backend"
    network = {
      network_id = "projects/example-other-123456/global/networks/app-dev"
      subnet_id  = "projects/example-other-123456/regions/us-central1/subnetworks/app-dev-subnet"
    }
  }
  expect_failures = [var.network]
}

run "reject_missing_subnet" {
  command = plan
  variables {
    service_role = "backend"
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = null
    }
  }
  expect_failures = [var.network]
}

run "reject_foreign_secret" {
  command = plan
  variables {
    service_role = "backend"
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
    }
    secret_env = { APP_TOKEN = { secret_id = "projects/example-other-123456/secrets/app_token", version = 3 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_versioned_id" {
  command = plan
  variables {
    service_role = "backend"
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
    }
    secret_env = { APP_TOKEN = { secret_id = "projects/example-dev-123456/secrets/app_token/versions/3", version = 3 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_reserved_name" {
  command = plan
  variables {
    service_role = "backend"
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
    }
    secret_env = { PORT = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 3 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_zero_version" {
  command = plan
  variables {
    service_role = "backend"
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
    }
    secret_env = { APP_TOKEN = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 0 } }
  }
  expect_failures = [var.secret_env]
}

run "reject_fractional_version" {
  command = plan
  variables {
    service_role = "backend"
    network = {
      network_id = "projects/example-dev-123456/global/networks/app-dev"
      subnet_id  = "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
    }
    secret_env = { APP_TOKEN = { secret_id = "projects/example-dev-123456/secrets/app_token", version = 1.5 } }
  }
  expect_failures = [var.secret_env]
}
