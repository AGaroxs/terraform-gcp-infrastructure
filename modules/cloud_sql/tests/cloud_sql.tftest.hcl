mock_provider "google" {
  override_during = plan
  mock_resource "google_sql_database_instance" {
    defaults = {
      connection_name = "example-prod-123456:us-central1:app-prod"
    }
  }
}

variables {
  project_id      = "example-prod-123456"
  environment     = "production"
  region          = "us-central1"
  private_network = "projects/example-prod-123456/global/networks/app-prod"
  instance_name   = "app-prod"
  database_name   = "app"
}

run "protected_defaults" {
  command = plan

  assert {
    condition = (
      !google_sql_database_instance.this.settings[0].ip_configuration[0].ipv4_enabled &&
      length(google_sql_database_instance.this.settings[0].ip_configuration[0].authorized_networks) == 0 &&
      google_sql_database_instance.this.settings[0].ip_configuration[0].private_network == var.private_network &&
      google_sql_database_instance.this.settings[0].ip_configuration[0].ssl_mode == "TRUSTED_CLIENT_CERTIFICATE_REQUIRED" &&
      google_sql_database_instance.this.settings[0].connector_enforcement == "REQUIRED"
    )
    error_message = "Reject public IPv4, authorized networks and direct connections."
  }

  assert {
    condition = (
      google_sql_database_instance.this.project == var.project_id &&
      google_sql_database_instance.this.region == var.region &&
      google_sql_database_instance.this.database_version == "POSTGRES_18" &&
      google_sql_database_instance.this.settings[0].edition == "ENTERPRISE" &&
      google_sql_database_instance.this.settings[0].tier == "db-custom-1-3840" &&
      google_sql_database_instance.this.settings[0].availability_type == "ZONAL" &&
      google_sql_database.application.instance == var.instance_name &&
      output.instance_connection_name == "example-prod-123456:us-central1:app-prod" &&
      output.database_name == "app"
    )
    error_message = "Check instance placement, sizing and database wiring."
  }

  assert {
    condition = (
      google_sql_database_instance.this.deletion_protection && google_sql_database_instance.this.settings[0].deletion_protection_enabled &&
      google_sql_database.application.deletion_policy == "PREVENT" &&
      google_sql_database_instance.this.settings[0].backup_configuration[0].enabled && google_sql_database_instance.this.settings[0].backup_configuration[0].point_in_time_recovery_enabled &&
      google_sql_database_instance.this.settings[0].backup_configuration[0].transaction_log_retention_days == 7 &&
      google_sql_database_instance.this.settings[0].backup_configuration[0].backup_retention_settings[0].retained_backups == 7
    )
    error_message = "Protect the database and instance and retain seven daily backups with PITR."
  }

  assert {
    condition = (
      one([for flag in google_sql_database_instance.this.settings[0].database_flags : flag.value if flag.name == "cloudsql.iam_authentication"]) == "on" &&
      one([for flag in google_sql_database_instance.this.settings[0].database_flags : flag.value if flag.name == "log_statement"]) == "none"
    )
    error_message = "Enable IAM login and keep general SQL statement logging off."
  }
}

run "regional" {
  command = plan
  variables {
    availability_type = "REGIONAL"
    database_version  = "POSTGRES_17"
    tier              = "db-custom-2-7680"
    recovery          = { retained_backups = 14 }
  }
  assert {
    condition = (
      google_sql_database_instance.this.settings[0].availability_type == "REGIONAL" && google_sql_database_instance.this.database_version == "POSTGRES_17" &&
      google_sql_database_instance.this.settings[0].tier == "db-custom-2-7680" && google_sql_database_instance.this.settings[0].backup_configuration[0].transaction_log_retention_days == 7 &&
      google_sql_database_instance.this.settings[0].backup_configuration[0].backup_retention_settings[0].retained_backups == 14
    )
    error_message = "Cap Enterprise WAL retention at seven days independently of longer backup retention."
  }
}

run "disposable_development" {
  command = plan
  variables {
    environment = "development"
    recovery    = { deletion_protection = false, point_in_time_recovery = false, retained_backups = 1 }
  }
  assert {
    condition = (
      !google_sql_database_instance.this.deletion_protection && !google_sql_database_instance.this.settings[0].deletion_protection_enabled &&
      google_sql_database.application.deletion_policy == "DELETE" && google_sql_database_instance.this.settings[0].backup_configuration[0].enabled && !google_sql_database_instance.this.settings[0].backup_configuration[0].point_in_time_recovery_enabled
    )
    error_message = "Keep daily backups even when opting out of protection and PITR."
  }
}

run "reject_project" {
  command = plan
  variables {
    project_id = "BAD"
  }
  expect_failures = [var.project_id]
}

run "reject_zone" {
  command = plan
  variables {
    region = "us-central1-a"
  }
  expect_failures = [var.region]
}

run "reject_unknown_environment" {
  command = plan
  variables {
    environment = "prod"
  }
  expect_failures = [var.environment]
}

run "reject_missing_vpc" {
  command = plan
  variables {
    private_network = ""
  }
  expect_failures = [var.private_network]
}

run "reject_public_address" {
  command = plan
  variables {
    private_network = "203.0.113.1"
  }
  expect_failures = [var.private_network]
}

run "reject_foreign_vpc" {
  command = plan
  variables {
    private_network = "projects/example-other-123456/global/networks/app"
  }
  expect_failures = [var.private_network]
}

run "reject_instance" {
  command = plan
  variables {
    instance_name = "BAD"
  }
  expect_failures = [var.instance_name]
}

run "reject_system_database" {
  command = plan
  variables {
    database_name = "postgres"
  }
  expect_failures = [var.database_name]
}

run "reject_engine" {
  command = plan
  variables {
    database_version = "MYSQL_8_0"
  }
  expect_failures = [var.database_version]
}

run "reject_tier" {
  command = plan
  variables {
    tier = "db-f1-micro"
  }
  expect_failures = [var.tier]
}

run "reject_availability" {
  command = plan
  variables {
    availability_type = "GLOBAL"
  }
  expect_failures = [var.availability_type]
}

run "reject_deletion" {
  command = plan
  variables {
    recovery = { deletion_protection = false }
  }
  expect_failures = [var.recovery]
}

run "reject_no_pitr" {
  command = plan
  variables {
    recovery = { point_in_time_recovery = false }
  }
  expect_failures = [var.recovery]
}

run "reject_short_retention" {
  command = plan
  variables {
    recovery = { retained_backups = 6 }
  }
  expect_failures = [var.recovery]
}

run "reject_no_backups" {
  command = plan
  variables {
    environment = "development"
    recovery    = { retained_backups = 0 }
  }
  expect_failures = [var.recovery]
}

run "reject_fraction" {
  command = plan
  variables {
    recovery = { retained_backups = 7.5 }
  }
  expect_failures = [var.recovery]
}

run "reject_too_many" {
  command = plan
  variables {
    recovery = { retained_backups = 366 }
  }
  expect_failures = [var.recovery]
}

run "reject_regional_without_pitr" {
  command = plan
  variables {
    environment       = "staging"
    availability_type = "REGIONAL"
    recovery          = { point_in_time_recovery = false }
  }
  expect_failures = [var.recovery]
}
