mock_provider "google" {
  override_during = plan
}

variables {
  accounts = {
    frontend  = "web-dev@example-dev-123456.iam.gserviceaccount.com"
    backend   = "api-dev@example-dev-123456.iam.gserviceaccount.com"
    migration = "migrate-dev@example-dev-123456.iam.gserviceaccount.com"
    publisher = "publish-dev@example-dev-123456.iam.gserviceaccount.com"
    deployer  = "deploy-dev@example-dev-123456.iam.gserviceaccount.com"
  }
  backend_invoker = "serviceAccount:web-dev@example-dev-123456.iam.gserviceaccount.com"
}

run "least_privilege" {
  command = plan
  assert {
    condition     = length(google_storage_bucket_iam_member.objects) == 0 && length(google_secret_manager_secret_iam_member.read) == 0
    error_message = "No object or secret access by default."
  }
  assert {
    condition = (
      google_artifact_registry_repository_iam_member.publisher.project == "example-dev-123456" && google_artifact_registry_repository_iam_member.publisher.location == "us-central1" &&
      google_artifact_registry_repository_iam_member.publisher.repository == "apps" && google_artifact_registry_repository_iam_member.publisher.role == "roles/artifactregistry.writer" &&
      google_artifact_registry_repository_iam_member.publisher.member == "serviceAccount:publish-dev@example-dev-123456.iam.gserviceaccount.com"
    )
    error_message = "Only the publisher writes to the application repository."
  }
  assert {
    condition = (
      google_cloud_run_v2_service_iam_member.invoke.project == "example-dev-123456" && google_cloud_run_v2_service_iam_member.invoke.location == "us-central1" &&
      google_cloud_run_v2_service_iam_member.invoke.name == "api" && google_cloud_run_v2_service_iam_member.invoke.role == "roles/run.invoker" &&
      google_cloud_run_v2_service_iam_member.invoke.member == "serviceAccount:web-dev@example-dev-123456.iam.gserviceaccount.com"
    )
    error_message = "Scope frontend invocation to the backend service."
  }
  assert {
    condition = (
      toset([for grant in google_project_iam_member.database : "${grant.member} ${grant.role}"]) == toset([
        "serviceAccount:api-dev@example-dev-123456.iam.gserviceaccount.com roles/cloudsql.client",
        "serviceAccount:api-dev@example-dev-123456.iam.gserviceaccount.com roles/cloudsql.instanceUser",
        "serviceAccount:migrate-dev@example-dev-123456.iam.gserviceaccount.com roles/cloudsql.client",
        "serviceAccount:migrate-dev@example-dev-123456.iam.gserviceaccount.com roles/cloudsql.instanceUser",
      ]) &&
      alltrue([for grant in google_project_iam_member.database :
        grant.project == "example-dev-123456" &&
        one(grant.condition).expression == "resource.type == 'sqladmin.googleapis.com/Instance' && resource.name == 'projects/example-dev-123456/instances/app-dev'"
      ])
    )
    error_message = "Limit connection and login to both approved database clients on one instance."
  }
  assert {
    condition = (
      toset([for login in google_sql_user.login : login.name]) == toset(["api-dev@example-dev-123456.iam", "migrate-dev@example-dev-123456.iam"]) &&
      alltrue([for login in google_sql_user.login :
        login.instance == "app-dev" && login.project == "example-dev-123456" &&
        login.type == "CLOUD_IAM_SERVICE_ACCOUNT" && login.deletion_policy == "PREVENT"
      ])
    )
    error_message = "Use separate protected IAM database users without passwords."
  }
}

run "approved_data_access" {
  command = plan
  variables {
    object_roles    = ["roles/storage.objectViewer", "roles/storage.objectCreator"]
    secret_versions = { "projects/example-dev-123456/secrets/app_token" = 3 }
  }
  assert {
    condition = (
      toset([for grant in google_storage_bucket_iam_member.objects : grant.role]) == var.object_roles &&
      alltrue([for grant in google_storage_bucket_iam_member.objects :
        grant.bucket == "example-dev-app-objects" && grant.member == "serviceAccount:api-dev@example-dev-123456.iam.gserviceaccount.com"
      ])
    )
    error_message = "Bind only requested object roles on the application bucket."
  }
  assert {
    condition = (
      length(google_secret_manager_secret_iam_member.read) == 1 &&
      alltrue([for grant in google_secret_manager_secret_iam_member.read :
        grant.project == "example-dev-123456" && grant.secret_id == "app_token" &&
        grant.member == "serviceAccount:api-dev@example-dev-123456.iam.gserviceaccount.com" &&
        grant.role == "roles/secretmanager.secretAccessor" &&
        one(grant.condition).expression == "resource.name == 'projects/123456789012/secrets/app_token/versions/3'"
      ])
    )
    error_message = "Limit backend payload access to the approved secret version."
  }
}

run "reject_anonymous" {
  command = plan
  variables {
    backend_invoker = "allUsers"
  }
  expect_failures = [var.backend_invoker]
}

run "reject_any_authenticated" {
  command = plan
  variables {
    backend_invoker = "allAuthenticatedUsers"
  }
  expect_failures = [var.backend_invoker]
}

run "reject_backend_invoker" {
  command = plan
  variables {
    backend_invoker = "serviceAccount:api-dev@example-dev-123456.iam.gserviceaccount.com"
  }
  expect_failures = [var.backend_invoker]
}

run "reject_migration_invoker" {
  command = plan
  variables {
    backend_invoker = "serviceAccount:migrate-dev@example-dev-123456.iam.gserviceaccount.com"
  }
  expect_failures = [var.backend_invoker]
}

run "reject_objectadmin" {
  command = plan
  variables {
    object_roles = ["roles/storage.objectAdmin"]
  }
  expect_failures = [var.object_roles]
}

run "reject_admin" {
  command = plan
  variables {
    object_roles = ["roles/storage.admin"]
  }
  expect_failures = [var.object_roles]
}

run "reject_owner" {
  command = plan
  variables {
    object_roles = ["roles/owner"]
  }
  expect_failures = [var.object_roles]
}

run "reject_serviceaccounttokencreator" {
  command = plan
  variables {
    object_roles = ["roles/iam.serviceAccountTokenCreator"]
  }
  expect_failures = [var.object_roles]
}

run "reject_wrong_version" {
  command = plan
  variables {
    secret_versions = { "projects/example-dev-123456/secrets/app_token" = 4 }
  }
  expect_failures = [var.secret_versions]
}

run "reject_unselected_secret" {
  command = plan
  variables {
    secret_versions = { "projects/example-dev-123456/secrets/other_token" = 3 }
  }
  expect_failures = [var.secret_versions]
}

run "reject_foreign_secret" {
  command = plan
  variables {
    secret_versions = { "projects/example-stg-123456/secrets/app_token" = 3 }
  }
  expect_failures = [var.secret_versions]
}

run "reject_shared_backend" {
  command = plan
  variables {
    accounts = {
      frontend  = "web-dev@example-dev-123456.iam.gserviceaccount.com"
      backend   = "web-dev@example-dev-123456.iam.gserviceaccount.com"
      migration = "migrate-dev@example-dev-123456.iam.gserviceaccount.com"
      publisher = "publish-dev@example-dev-123456.iam.gserviceaccount.com"
      deployer  = "deploy-dev@example-dev-123456.iam.gserviceaccount.com"
    }
  }
  expect_failures = [var.accounts]
}

run "reject_shared_migration" {
  command = plan
  variables {
    accounts = {
      frontend  = "web-dev@example-dev-123456.iam.gserviceaccount.com"
      backend   = "api-dev@example-dev-123456.iam.gserviceaccount.com"
      migration = "api-dev@example-dev-123456.iam.gserviceaccount.com"
      publisher = "publish-dev@example-dev-123456.iam.gserviceaccount.com"
      deployer  = "deploy-dev@example-dev-123456.iam.gserviceaccount.com"
    }
  }
  expect_failures = [var.accounts]
}

run "reject_frontend_as_migration" {
  command = plan
  variables {
    accounts = {
      frontend  = "web-dev@example-dev-123456.iam.gserviceaccount.com"
      backend   = "api-dev@example-dev-123456.iam.gserviceaccount.com"
      migration = "web-dev@example-dev-123456.iam.gserviceaccount.com"
      publisher = "publish-dev@example-dev-123456.iam.gserviceaccount.com"
      deployer  = "deploy-dev@example-dev-123456.iam.gserviceaccount.com"
    }
  }
  expect_failures = [var.accounts]
}

run "reject_shared_publisher" {
  command = plan
  variables {
    accounts = {
      frontend  = "web-dev@example-dev-123456.iam.gserviceaccount.com"
      backend   = "api-dev@example-dev-123456.iam.gserviceaccount.com"
      migration = "migrate-dev@example-dev-123456.iam.gserviceaccount.com"
      publisher = "deploy-dev@example-dev-123456.iam.gserviceaccount.com"
      deployer  = "deploy-dev@example-dev-123456.iam.gserviceaccount.com"
    }
  }
  expect_failures = [var.accounts]
}

run "reject_shared_deployer" {
  command = plan
  variables {
    accounts = {
      frontend  = "web-dev@example-dev-123456.iam.gserviceaccount.com"
      backend   = "api-dev@example-dev-123456.iam.gserviceaccount.com"
      migration = "migrate-dev@example-dev-123456.iam.gserviceaccount.com"
      publisher = "publish-dev@example-dev-123456.iam.gserviceaccount.com"
      deployer  = "migrate-dev@example-dev-123456.iam.gserviceaccount.com"
    }
  }
  expect_failures = [var.accounts]
}

run "reject_foreign_account" {
  command = plan
  variables {
    accounts = {
      frontend  = "web-dev@example-dev-123456.iam.gserviceaccount.com"
      backend   = "api-dev@example-stg-123456.iam.gserviceaccount.com"
      migration = "migrate-dev@example-dev-123456.iam.gserviceaccount.com"
      publisher = "publish-dev@example-dev-123456.iam.gserviceaccount.com"
      deployer  = "deploy-dev@example-dev-123456.iam.gserviceaccount.com"
    }
  }
  expect_failures = [var.accounts]
}
