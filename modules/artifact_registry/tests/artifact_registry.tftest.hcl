mock_provider "google" {}

variables {
  project_id    = "example-dev-123456"
  location      = "us-central1"
  repository_id = "app-images"
}

run "defaults_private_docker_and_safe_cleanup" {
  command = plan

  assert {
    condition     = google_artifact_registry_repository.this.format == "DOCKER"
    error_message = "Repository format must be DOCKER."
  }

  assert {
    condition     = google_artifact_registry_repository.this.mode == "STANDARD_REPOSITORY"
    error_message = "Repository mode must be STANDARD_REPOSITORY."
  }

  assert {
    condition     = google_artifact_registry_repository.this.cleanup_policy_dry_run == true
    error_message = "Cleanup policy dry run must default to true."
  }

  assert {
    condition     = google_artifact_registry_repository.this.kms_key_name == null
    error_message = "kms_key_name must default to null (Google-managed encryption)."
  }

  assert {
    condition     = length(google_artifact_registry_repository.this.cleanup_policies) == 2
    error_message = "Default configuration must define exactly two cleanup policies."
  }

  assert {
    condition = (
      one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "keep-recent-versions"]).action == "KEEP" &&
      one(one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "keep-recent-versions"]).most_recent_versions).keep_count == 10
    )
    error_message = "Default keep-recent-versions policy must KEEP 10 versions."
  }

  assert {
    condition = (
      one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "delete-old-untagged"]).action == "DELETE" &&
      one(one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "delete-old-untagged"]).condition).tag_state == "UNTAGGED" &&
      one(one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "delete-old-untagged"]).condition).older_than == "2592000s"
    )
    error_message = "Default delete-old-untagged policy must DELETE UNTAGGED images older than 30 days (2592000s)."
  }

  assert {
    condition = (
      !contains([for p in google_artifact_registry_repository.this.cleanup_policies : p.id], "delete-old-tagged") &&
      !contains([for p in google_artifact_registry_repository.this.cleanup_policies : p.id], "keep-protected-tags")
    )
    error_message = "Default configuration must not enable tagged deletion or empty protected tag prefixes."
  }

  assert {
    condition     = output.repository_uri == "us-central1-docker.pkg.dev/example-dev-123456/app-images"
    error_message = "repository_uri output must match the canonical Docker registry URI format."
  }
}

run "custom_cleanup_and_rollback_safeguards" {
  command = plan

  variables {
    labels = {
      environment = "development"
      managed_by  = "terraform"
    }
    kms_key_name = "projects/example-dev-123456/locations/us-central1/keyRings/example-ring/cryptoKeys/example-key"
    cleanup_policy = {
      dry_run                  = false
      keep_recent_count        = 5
      untagged_older_than_days = 14
      tagged_older_than_days   = 90
      protected_tag_prefixes   = ["release-", "rollback-"]
    }
  }

  assert {
    condition     = google_artifact_registry_repository.this.cleanup_policy_dry_run == false
    error_message = "cleanup_policy_dry_run must reflect false when explicitly disabled."
  }

  assert {
    condition     = google_artifact_registry_repository.this.kms_key_name == "projects/example-dev-123456/locations/us-central1/keyRings/example-ring/cryptoKeys/example-key"
    error_message = "kms_key_name must pass through when provided."
  }

  assert {
    condition     = google_artifact_registry_repository.this.labels["environment"] == "development" && google_artifact_registry_repository.this.labels["managed_by"] == "terraform"
    error_message = "labels must pass through to the repository."
  }

  assert {
    condition     = length(google_artifact_registry_repository.this.cleanup_policies) == 4
    error_message = "Custom configuration must define all four cleanup policies."
  }

  assert {
    condition = (
      one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "keep-recent-versions"]).action == "KEEP" &&
      one(one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "keep-recent-versions"]).most_recent_versions).keep_count == 5
    )
    error_message = "keep-recent-versions must KEEP 5 versions."
  }

  assert {
    condition = (
      one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "keep-protected-tags"]).action == "KEEP" &&
      one(one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "keep-protected-tags"]).condition).tag_state == "TAGGED" &&
      toset(one(one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "keep-protected-tags"]).condition).tag_prefixes) == toset(["release-", "rollback-"])
    )
    error_message = "keep-protected-tags must KEEP TAGGED images matching release- and rollback-."
  }

  assert {
    condition = (
      one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "delete-old-untagged"]).action == "DELETE" &&
      one(one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "delete-old-untagged"]).condition).older_than == "1209600s"
    )
    error_message = "delete-old-untagged must use 14 days (1209600s)."
  }

  assert {
    condition = (
      one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "delete-old-tagged"]).action == "DELETE" &&
      one(one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "delete-old-tagged"]).condition).tag_state == "TAGGED" &&
      one(one([for p in google_artifact_registry_repository.this.cleanup_policies : p if p.id == "delete-old-tagged"]).condition).older_than == "7776000s"
    )
    error_message = "delete-old-tagged must DELETE TAGGED images older than 90 days (7776000s)."
  }
}

run "reject_invalid_project_id" {
  command = plan

  variables {
    project_id = "Bad_Project"
  }

  expect_failures = [var.project_id]
}

run "reject_multi_region_location" {
  command = plan

  variables {
    location = "us"
  }

  expect_failures = [var.location]
}

run "reject_invalid_repository_id" {
  command = plan

  variables {
    repository_id = "App_Images"
  }

  expect_failures = [var.repository_id]
}

run "reject_empty_description" {
  command = plan

  variables {
    description = "   "
  }

  expect_failures = [var.description]
}

run "reject_keep_recent_count_below_rollback_minimum" {
  command = plan

  variables {
    cleanup_policy = {
      keep_recent_count = 1
    }
  }

  expect_failures = [var.cleanup_policy]
}

run "reject_non_integer_keep_recent_count" {
  command = plan

  variables {
    cleanup_policy = {
      keep_recent_count = 2.5
    }
  }

  expect_failures = [var.cleanup_policy]
}

run "reject_tagged_older_than_shorter_than_untagged" {
  command = plan

  variables {
    cleanup_policy = {
      untagged_older_than_days = 30
      tagged_older_than_days   = 7
    }
  }

  expect_failures = [var.cleanup_policy]
}

run "reject_duplicate_protected_tag_prefixes" {
  command = plan

  variables {
    cleanup_policy = {
      protected_tag_prefixes = ["release-", "release-"]
    }
  }

  expect_failures = [var.cleanup_policy]
}

run "reject_invalid_kms_key_name" {
  command = plan

  variables {
    kms_key_name = "invalid-kms-key"
  }

  expect_failures = [var.kms_key_name]
}

run "reject_invalid_labels" {
  command = plan

  variables {
    labels = {
      "InvalidKey" = "ok"
    }
  }

  expect_failures = [var.labels]
}
