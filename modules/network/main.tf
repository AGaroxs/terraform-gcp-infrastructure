resource "google_compute_network" "this" {
  project                 = var.project_id
  name                    = var.network_name
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"
}

resource "google_compute_subnetwork" "backend" {
  project                  = var.project_id
  name                     = "${var.network_name}-subnet"
  region                   = var.region
  network                  = google_compute_network.this.id
  ip_cidr_range            = var.subnet_cidr
  stack_type               = "IPV4_ONLY"
  private_ip_google_access = true

  lifecycle {
    precondition {
      # Google reserves the first two and last two primary IPv4 addresses.
      condition     = var.required_subnet_ips <= pow(2, 32 - local.subnet_prefix) - 4
      error_message = "The subnet must fit required_subnet_ips after reserving four IPv4 addresses."
    }
  }

  log_config {
    aggregation_interval = "INTERVAL_5_MIN"
    flow_sampling        = 0.1
    metadata             = "EXCLUDE_ALL_METADATA"
  }
}

resource "google_compute_global_address" "private_services" {
  project       = var.project_id
  name          = "${var.network_name}-psa"
  network       = google_compute_network.this.id
  address_type  = "INTERNAL"
  purpose       = "VPC_PEERING"
  address       = local.services_base
  prefix_length = local.services_prefix

  lifecycle {
    precondition {
      # Aligned CIDRs overlap exactly when their bases match at the shorter prefix.
      condition = (
        cidrhost("${local.subnet_base}/${local.common_prefix}", 0) !=
        cidrhost("${local.services_base}/${local.common_prefix}", 0)
      )
      error_message = "The private services allocation and the backend subnet must not overlap."
    }
  }
}

resource "google_compute_firewall" "deny_psa" {
  project            = var.project_id
  name               = "${var.network_name}-no-psa"
  network            = google_compute_network.this.id
  direction          = "EGRESS"
  priority           = 1000
  destination_ranges = [var.private_services_cidr]

  deny {
    protocol = "all"
  }
}

resource "google_compute_firewall" "allow_sql_connector" {
  project            = var.project_id
  name               = "${var.network_name}-sql"
  network            = google_compute_network.this.id
  direction          = "EGRESS"
  priority           = 900
  destination_ranges = [var.private_services_cidr]
  target_tags        = ["cloud-sql-client"]

  allow {
    protocol = "tcp"
    ports    = ["3307"]
  }
}

resource "google_service_networking_connection" "private_services" {
  network                 = google_compute_network.this.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_services.name]
  deletion_policy         = "PREVENT"

  # Install the egress policy before the private services path becomes available.
  depends_on = [
    google_compute_firewall.deny_psa,
    google_compute_firewall.allow_sql_connector,
  ]
}
