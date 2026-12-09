# Dedicated network for the host VM (not the project's default network, whose rules are too open).

resource "google_compute_network" "lab" {
  name                    = "lab"
  auto_create_subnetworks = false

  depends_on = [google_project_service.this]
}

resource "google_compute_subnetwork" "host" {
  name          = "host"
  network       = google_compute_network.lab.id
  region        = var.region
  ip_cidr_range = var.subnet_cidr
}

# Fixed public address: it will be the WireGuard endpoint, it must survive a re-creation of the VM.
resource "google_compute_address" "host" {
  name   = "${var.host_name}-ip"
  region = var.region

  depends_on = [google_project_service.this]
}

# SSH only from Google's IAP range (gcloud compute ssh --tunnel-through-iap).
# Port 22 is not reachable from the Internet. Every other inbound flow is refused
# (implicit rule of a VPC).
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
