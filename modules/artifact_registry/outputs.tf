output "repository_uri" {
  description = "Canonical Docker repository URI for publishing and referencing container images by digest."
  value       = "${google_artifact_registry_repository.this.location}-docker.pkg.dev/${google_artifact_registry_repository.this.project}/${google_artifact_registry_repository.this.repository_id}"
}
