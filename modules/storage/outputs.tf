output "bucket_name" {
  description = "Name of the private application bucket without a URI scheme."
  value       = google_storage_bucket.this.name
}
