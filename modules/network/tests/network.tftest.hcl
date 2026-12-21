mock_provider "google" {
  override_during = plan

  mock_resource "google_compute_network" {
    defaults = {
      id = "projects/example-dev-123456/global/networks/app-dev"
    }
  }

  mock_resource "google_compute_subnetwork" {
    defaults = {
      id = "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
    }
  }
}

variables {
  project_id            = "example-dev-123456"
  network_name          = "app-dev"
  region                = "us-central1"
  subnet_cidr           = "10.40.0.0/25"
  required_subnet_ips   = 112
  private_services_cidr = "10.41.0.0/16"
}

run "development_address_plan" {
  command = plan

  assert {
    condition = (
      google_compute_network.this.project == var.project_id &&
      google_compute_network.this.name == var.network_name &&
      !google_compute_network.this.auto_create_subnetworks &&
      google_compute_network.this.routing_mode == "REGIONAL"
    )
    error_message = "Create a custom-mode VPC with regional dynamic routing."
  }

  assert {
    condition = (
      google_compute_subnetwork.backend.project == var.project_id &&
      google_compute_subnetwork.backend.name == "app-dev-subnet" &&
      google_compute_subnetwork.backend.network == google_compute_network.this.id &&
      google_compute_subnetwork.backend.region == var.region &&
      google_compute_subnetwork.backend.ip_cidr_range == var.subnet_cidr &&
      google_compute_subnetwork.backend.stack_type == "IPV4_ONLY" &&
      google_compute_subnetwork.backend.private_ip_google_access
    )
    error_message = "Attach the regional IPv4 subnet to the VPC with Private Google Access."
  }

  assert {
    condition = (
      one(google_compute_subnetwork.backend.log_config).aggregation_interval == "INTERVAL_5_MIN" &&
      one(google_compute_subnetwork.backend.log_config).flow_sampling == 0.1 &&
      one(google_compute_subnetwork.backend.log_config).metadata == "EXCLUDE_ALL_METADATA"
    )
    error_message = "Keep flow logs sampled with metadata annotations excluded."
  }

  assert {
    condition = (
      google_compute_global_address.private_services.project == var.project_id &&
      google_compute_global_address.private_services.network == google_compute_network.this.id &&
      google_compute_global_address.private_services.address_type == "INTERNAL" &&
      google_compute_global_address.private_services.purpose == "VPC_PEERING" &&
      google_compute_global_address.private_services.address == "10.41.0.0" &&
      google_compute_global_address.private_services.prefix_length == 16
    )
    error_message = "Reserve the specified internal VPC peering range in the workload project."
  }

  assert {
    condition = (
      google_service_networking_connection.private_services.network == google_compute_network.this.id &&
      google_service_networking_connection.private_services.service == "servicenetworking.googleapis.com" &&
      one(google_service_networking_connection.private_services.reserved_peering_ranges) == "app-dev-psa" &&
      google_service_networking_connection.private_services.deletion_policy == "PREVENT"
    )
    error_message = "Protect the connection and assign it exactly the named PSA allocation."
  }

  assert {
    condition = (
      google_compute_firewall.deny_psa.project == var.project_id &&
      google_compute_firewall.deny_psa.disabled != true &&
      google_compute_firewall.deny_psa.target_tags == null &&
      google_compute_firewall.deny_psa.target_service_accounts == null &&
      google_compute_firewall.deny_psa.network == google_compute_network.this.id &&
      google_compute_firewall.deny_psa.direction == "EGRESS" &&
      one(google_compute_firewall.deny_psa.destination_ranges) == var.private_services_cidr &&
      one(google_compute_firewall.deny_psa.deny).protocol == "all" &&
      google_compute_firewall.deny_psa.priority == 1000
    )
    error_message = "Deny egress to the PSA allocation by default."
  }

  assert {
    condition = (
      google_compute_firewall.allow_sql_connector.project == var.project_id &&
      google_compute_firewall.allow_sql_connector.disabled != true &&
      google_compute_firewall.allow_sql_connector.network == google_compute_network.this.id &&
      google_compute_firewall.allow_sql_connector.direction == "EGRESS" &&
      one(google_compute_firewall.allow_sql_connector.destination_ranges) == var.private_services_cidr &&
      one(google_compute_firewall.allow_sql_connector.target_tags) == "cloud-sql-client" &&
      one(google_compute_firewall.allow_sql_connector.allow).protocol == "tcp" &&
      one(one(google_compute_firewall.allow_sql_connector.allow).ports) == "3307" &&
      google_compute_firewall.allow_sql_connector.priority < google_compute_firewall.deny_psa.priority
    )
    error_message = "Only tagged clients should receive a higher-priority TCP 3307 exception."
  }

  assert {
    condition = (
      output.network_id == "projects/example-dev-123456/global/networks/app-dev" &&
      output.subnet_id == "projects/example-dev-123456/regions/us-central1/subnetworks/app-dev-subnet"
    )
    error_message = "Return the provider's network and subnet IDs."
  }
}

run "adjacent_ranges_at_minimum_sizes" {
  command = plan

  variables {
    subnet_cidr           = "172.31.254.192/26"
    required_subnet_ips   = 60
    private_services_cidr = "172.31.255.0/24"
  }

  assert {
    condition = (
      google_compute_subnetwork.backend.ip_cidr_range == "172.31.254.192/26" &&
      google_compute_global_address.private_services.address == "172.31.255.0" &&
      google_compute_global_address.private_services.prefix_length == 24
    )
    error_message = "Accept adjacent blocks with exactly 60 usable subnet addresses."
  }
}

run "allocation_precedes_subnet" {
  command = plan

  variables {
    subnet_cidr           = "192.168.1.0/25"
    required_subnet_ips   = 124
    private_services_cidr = "192.168.0.0/24"
  }

  assert {
    condition = (
      google_compute_subnetwork.backend.ip_cidr_range == "192.168.1.0/25" &&
      google_compute_global_address.private_services.address == "192.168.0.0"
    )
    error_message = "Accept a preceding allocation and all 124 usable addresses in a /25."
  }
}

run "reject_invalid_project" {
  command = plan

  variables {
    project_id = "Bad_Project"
  }

  expect_failures = [var.project_id]
}

run "reject_name_too_long_for_suffix" {
  command = plan

  variables {
    network_name = "network-name-longer-than-fifty-six-characters-by-a-few-letters"
  }

  expect_failures = [var.network_name]
}

run "reject_zone_as_region" {
  command = plan

  variables {
    region = "us-central1-a"
  }

  expect_failures = [var.region]
}

run "reject_malformed_subnet" {
  command = plan

  variables {
    subnet_cidr = "10.40.0.0"
  }

  expect_failures = [var.subnet_cidr]
}

run "reject_subnet_host_bits" {
  command = plan

  variables {
    subnet_cidr = "10.40.0.1/25"
  }

  expect_failures = [var.subnet_cidr]
}

run "reject_noncanonical_subnet" {
  command = plan

  variables {
    subnet_cidr = "010.40.0.0/25"
  }

  expect_failures = [var.subnet_cidr]
}

run "reject_subnet_extending_outside_private_space" {
  command = plan

  variables {
    subnet_cidr = "192.168.0.0/15"
  }

  expect_failures = [var.subnet_cidr]
}

run "reject_ipv6_subnet" {
  command = plan

  variables {
    subnet_cidr = "fd00::/64"
  }

  expect_failures = [var.subnet_cidr]
}

run "reject_small_subnet_even_for_low_demand" {
  command = plan

  variables {
    subnet_cidr         = "10.40.0.0/27"
    required_subnet_ips = 16
  }

  expect_failures = [var.subnet_cidr]
}

run "reject_malformed_allocation" {
  command = plan

  variables {
    private_services_cidr = "10.256.0.0/16"
  }

  expect_failures = [var.private_services_cidr]
}

run "reject_allocation_host_bits" {
  command = plan

  variables {
    private_services_cidr = "10.41.1.0/16"
  }

  expect_failures = [var.private_services_cidr]
}

run "reject_public_allocation" {
  command = plan

  variables {
    private_services_cidr = "203.0.113.0/24"
  }

  expect_failures = [var.private_services_cidr]
}

run "reject_allocation_extending_outside_private_space" {
  command = plan

  variables {
    private_services_cidr = "10.0.0.0/7"
  }

  expect_failures = [var.private_services_cidr]
}

run "reject_small_allocation" {
  command = plan

  variables {
    private_services_cidr = "10.41.0.0/25"
  }

  expect_failures = [var.private_services_cidr]
}

run "reject_zero_demand" {
  command = plan

  variables {
    required_subnet_ips = 0
  }

  expect_failures = [var.required_subnet_ips]
}

run "reject_fractional_demand" {
  command = plan

  variables {
    required_subnet_ips = 1.5
  }

  expect_failures = [var.required_subnet_ips]
}

run "reject_one_address_over_budget" {
  command = plan

  variables {
    required_subnet_ips = 125
  }

  expect_failures = [google_compute_subnetwork.backend]
}

run "reject_rollout_demand_on_minimum_subnet" {
  command = plan

  variables {
    subnet_cidr = "10.40.0.0/26"
  }

  expect_failures = [google_compute_subnetwork.backend]
}

run "reject_equal_ranges" {
  command = plan

  variables {
    subnet_cidr = "10.41.0.0/16"
  }

  expect_failures = [google_compute_global_address.private_services]
}

run "reject_subnet_inside_allocation" {
  command = plan

  variables {
    subnet_cidr = "10.41.255.128/25"
  }

  expect_failures = [google_compute_global_address.private_services]
}

run "reject_allocation_inside_subnet" {
  command = plan

  variables {
    subnet_cidr = "10.40.0.0/15"
  }

  expect_failures = [google_compute_global_address.private_services]
}
