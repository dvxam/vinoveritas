# Dedicated network for the host VM (not the project's default network, whose rules are too open).
# The VM has no public address: it goes out through Cloud NAT, and is reached through
# Tailscale (outbound connections only) or, as a fallback, SSH through IAP.

resource "google_compute_network" "lab" {
  name                    = "lab"
  auto_create_subnetworks = false

  depends_on = [google_project_service.this]
}

resource "google_compute_subnetwork" "host" {
  name                     = "host"
  network                  = google_compute_network.lab.id
  region                   = var.region
  ip_cidr_range            = var.subnet_cidr
  private_ip_google_access = true # Google APIs (Secret Manager, logs) without going through the NAT
}

# --- Outbound: Cloud NAT -----------------------------------------------------------

resource "google_compute_router" "lab" {
  name    = "lab"
  network = google_compute_network.lab.id
  region  = var.region
}

resource "google_compute_router_nat" "lab" {
  name   = "lab"
  router = google_compute_router.lab.name
  region = var.region

  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  # Same public port for every destination: lets Tailscale make direct connections
  # instead of going through its relays (DERP)
  enable_endpoint_independent_mapping = true

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# --- Inbound: SSH from IAP only ---------------------------------------------------

# Fallback access (gcloud compute ssh --tunnel-through-iap) when Tailscale does not work.
# Every other inbound flow is refused (implicit rule of a VPC); Tailscale needs none.
resource "google_compute_firewall" "ssh_from_iap" {
  name      = "allow-ssh-from-iap"
  network   = google_compute_network.lab.id
  direction = "INGRESS"

  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["lab-host"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}
