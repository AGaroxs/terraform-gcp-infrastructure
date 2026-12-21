output "network_id" {
  description = "VPC ID for private service consumers, ordered after the Service Networking connection."
  value       = google_compute_network.this.id

  # Cloud SQL consumes the VPC ID without referencing the connection directly.
  depends_on = [google_service_networking_connection.private_services]
}

output "subnet_id" {
  description = "Regional subnet ID for backend Direct VPC egress."
  value       = google_compute_subnetwork.backend.id
}
