output "service_name" {
  description = "Service name for service-scoped IAM grants."
  value       = google_cloud_run_v2_service.this.name
}

output "service_url" {
  description = "Canonical service URI for invocation and ID token audience."
  value       = google_cloud_run_v2_service.this.uri
}
