output "instance_connection_name" {
  description = "Instance connection name for a private-IP Cloud SQL connector."
  value       = google_sql_database_instance.this.connection_name
}

output "database_name" {
  description = "Application database name for the runtime and migration runner."
  value       = google_sql_database.application.name
}
