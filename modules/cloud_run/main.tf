resource "google_cloud_run_v2_service" "this" {
  project              = var.project_id
  location             = var.region
  name                 = var.service_name
  ingress              = "INGRESS_TRAFFIC_ALL"
  invoker_iam_disabled = var.public_access
  deletion_protection  = true

  template {
    service_account                  = var.service_account
    max_instance_request_concurrency = var.scaling.concurrency

    scaling {
      min_instance_count = var.scaling.min_instances
      max_instance_count = var.scaling.max_instances
    }

    dynamic "vpc_access" {
      for_each = var.network[*]
      content {
        egress = "PRIVATE_RANGES_ONLY"
        network_interfaces {
          network    = vpc_access.value.network_id
          subnetwork = vpc_access.value.subnet_id
          tags       = ["cloud-sql-client"]
        }
      }
    }

    containers {
      image = var.image

      dynamic "env" {
        for_each = var.runtime == null ? {} : var.service_role == "frontend" ? {
          BACKEND_URL = var.runtime.backend_url
          } : {
          INSTANCE_CONNECTION_NAME = var.runtime.instance_connection_name
          DATABASE_NAME            = var.runtime.database_name
          BUCKET_NAME              = var.runtime.bucket_name
        }
        content {
          name  = env.key
          value = env.value
        }
      }

      dynamic "env" {
        for_each = var.secret_env
        content {
          name = env.key
          value_source {
            secret_key_ref {
              secret  = basename(env.value.secret_id)
              version = tostring(env.value.version)
            }
          }
        }
      }
    }
  }
}
