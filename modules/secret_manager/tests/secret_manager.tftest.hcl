mock_provider "google" {}

variables {
  project_id   = "example-dev-123456"
  secret_names = ["service-token", "webhook_key"]
}

run "automatic_metadata_only" {
  command = plan

  assert {
    condition = (
      length(google_secret_manager_secret.this) == 2 &&
      alltrue([for name, secret in google_secret_manager_secret.this :
        secret.project == var.project_id && secret.secret_id == name &&
        secret.deletion_protection &&
        length(one(secret.replication).auto) == 1 &&
        length(one(secret.replication).user_managed) == 0
      ])
    )
    error_message = "Each name must create one protected container with automatic replication."
  }

  assert {
    condition = output.secret_ids == {
      "service-token" = "projects/example-dev-123456/secrets/service-token"
      "webhook_key"   = "projects/example-dev-123456/secrets/webhook_key"
    }
    error_message = "Expose exactly the unversioned resource IDs keyed by name."
  }
}

run "explicit_replicas" {
  command = plan

  variables {
    replication_mode  = "user_managed"
    replica_locations = ["us-east1", "us-central1"]
  }

  assert {
    condition = alltrue([for secret in google_secret_manager_secret.this :
      secret.deletion_protection &&
      length(one(secret.replication).auto) == 0 &&
      toset([for replica in one(one(secret.replication).user_managed).replicas : replica.location]) == toset(var.replica_locations)
    ])
    error_message = "Replicate each container exclusively in the requested regions."
  }
}

run "reject_project" {
  command = plan

  variables {
    project_id = "bad_id"
  }

  expect_failures = [var.project_id]
}

run "reject_empty_list" {
  command = plan

  variables {
    secret_names = []
  }

  expect_failures = [var.secret_names]
}

run "reject_invalid_name" {
  command = plan

  variables {
    secret_names = ["bad/name"]
  }

  expect_failures = [var.secret_names]
}

run "reject_duplicate_names" {
  command = plan

  variables {
    secret_names = ["app", "app"]
  }

  expect_failures = [var.secret_names]
}

run "reject_long_name" {
  command = plan

  variables {
    secret_names = [join("", [for i in range(256) : "a"])]
  }

  expect_failures = [var.secret_names]
}

run "reject_invalid_mode" {
  command = plan

  variables {
    replication_mode = "regional"
  }

  expect_failures = [var.replication_mode]
}

run "reject_automatic_with_regions" {
  command = plan

  variables {
    replica_locations = ["us-east1"]
  }

  expect_failures = [var.replica_locations]
}

run "reject_missing_regions" {
  command = plan

  variables {
    replication_mode = "user_managed"
  }

  expect_failures = [var.replica_locations]
}

run "reject_duplicate_regions" {
  command = plan

  variables {
    replication_mode  = "user_managed"
    replica_locations = ["us-east1", "us-east1"]
  }

  expect_failures = [var.replica_locations]
}

run "reject_multi_region" {
  command = plan

  variables {
    replication_mode  = "user_managed"
    replica_locations = ["us"]
  }

  expect_failures = [var.replica_locations]
}
