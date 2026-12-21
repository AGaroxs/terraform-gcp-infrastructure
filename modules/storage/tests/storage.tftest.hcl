mock_provider "google" {}

variables {
  access_log_bucket_name = "example-dev-logs-123456"
  project_id             = "example-dev-123456"
  bucket_name            = "example-dev-assets-123456"
  location               = "us-central1"
}

run "private_regional_bucket" {
  command = plan

  assert {
    condition = (
      google_storage_bucket.this.uniform_bucket_level_access &&
      google_storage_bucket.this.public_access_prevention == "enforced" &&
      !google_storage_bucket.this.force_destroy
    )
    error_message = "Require uniform access and public access prevention, and forbid force deletion."
  }

  assert {
    condition = (
      google_storage_bucket.this.project == var.project_id &&
      google_storage_bucket.this.location == "US-CENTRAL1" &&
      google_storage_bucket.this.storage_class == "STANDARD" &&
      output.bucket_name == var.bucket_name
    )
    error_message = "Use the caller's project, region and bucket name with Standard storage."
  }

  assert {
    condition = (
      one(google_storage_bucket.this.logging).log_bucket == var.access_log_bucket_name &&
      one(google_storage_bucket.this.logging).log_object_prefix == var.bucket_name
    )
    error_message = "Send access logs to the separate destination under the application bucket prefix."
  }

  assert {
    condition = (
      one(google_storage_bucket.this.versioning).enabled &&
      one(google_storage_bucket.this.soft_delete_policy).retention_duration_seconds == 604800 &&
      one(one(google_storage_bucket.this.lifecycle_rule).action).type == "Delete" &&
      one(one(google_storage_bucket.this.lifecycle_rule).condition).with_state == "ARCHIVED" &&
      one(one(google_storage_bucket.this.lifecycle_rule).condition).days_since_noncurrent_time == 30
    )
    error_message = "Only noncurrent versions should expire after 30 days, with seven days of soft deletion."
  }
}

run "custom_noncurrent_retention" {
  command = plan

  variables {
    noncurrent_retention_days = 1
  }

  assert {
    condition = (
      one(one(google_storage_bucket.this.lifecycle_rule).condition).days_since_noncurrent_time == 1 &&
      one(one(google_storage_bucket.this.lifecycle_rule).condition).with_state == "ARCHIVED"
    )
    error_message = "A custom interval must still protect live objects."
  }
}

run "reject_project" {
  command = plan

  variables {
    project_id = "bad_id"
  }

  expect_failures = [var.project_id]
}

run "reject_multi_region" {
  command = plan

  variables {
    location = "us"
  }

  expect_failures = [var.location]
}

run "reject_short_name" {
  command = plan

  variables {
    bucket_name = "ab"
  }

  expect_failures = [var.bucket_name]
}

run "reject_invalid_name" {
  command = plan

  variables {
    bucket_name = "App_Assets"
  }

  expect_failures = [var.bucket_name]
}

run "reject_reserved_prefix" {
  command = plan

  variables {
    bucket_name = "goog-assets"
  }

  expect_failures = [var.bucket_name]
}

run "reject_reserved_spelling" {
  command = plan

  variables {
    bucket_name = "example-g00gle-assets"
  }

  expect_failures = [var.bucket_name]
}

run "reject_zero_days" {
  command = plan

  variables {
    noncurrent_retention_days = 0
  }

  expect_failures = [var.noncurrent_retention_days]
}

run "reject_fractional_days" {
  command = plan

  variables {
    noncurrent_retention_days = 1.5
  }

  expect_failures = [var.noncurrent_retention_days]
}

run "reject_excessive_days" {
  command = plan

  variables {
    noncurrent_retention_days = 3651
  }

  expect_failures = [var.noncurrent_retention_days]
}

run "reject_self_logging" {
  command = plan

  variables {
    access_log_bucket_name = "example-dev-assets-123456"
  }

  expect_failures = [var.access_log_bucket_name]
}

run "reject_log_bucket_uri" {
  command = plan

  variables {
    access_log_bucket_name = "gs://example-dev-logs"
  }

  expect_failures = [var.access_log_bucket_name]
}
