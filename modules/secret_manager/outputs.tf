output "secret_ids" {
  description = "Map of secret names to unversioned projects/PROJECT/secrets/NAME resource IDs."
  value = {
    for name, secret in google_secret_manager_secret.this :
    name => "projects/${secret.project}/secrets/${secret.secret_id}"
  }
}
