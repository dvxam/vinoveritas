# Host VM of the lab: Debian 13 with nested virtualization, KVM/libvirt will run inside it
# (same role as the former OVH server pve). Configuration inside the VM comes in a next step.
#
# Re-creating the VM wipes its disk, so the whole lab: libvirt images, ISOs and VM disks.

# Dedicated service account, with only logs and metrics (no project access by default)
resource "google_service_account" "host" {
  account_id   = var.host_name
  display_name = "Lab host VM"
}

resource "google_project_iam_member" "host" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.host.email}"
}

resource "google_compute_instance" "host" {
  name         = var.host_name
  machine_type = var.machine_type
  zone         = var.zone
  hostname     = "${var.host_name}.vinoveritas.lab"
  tags         = ["lab-host"]

  # KVM inside the VM: exposes VT-x to the guest
  advanced_machine_features {
    enable_nested_virtualization = true
  }

  boot_disk {
    initialize_params {
      image = var.boot_image
      size  = var.boot_disk_size_gb
      type  = var.boot_disk_type
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.host.id

    # No access_config: no public address (outbound through Cloud NAT, network.tf)
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  service_account {
    email  = google_service_account.host.email
    scopes = ["cloud-platform"] # access is limited by the account's roles, not by scopes
  }

  metadata = {
    # Same account as on the OVH server: the guest agent creates it, with sudo
    ssh-keys               = "${var.ssh_user}:${trimspace(file(pathexpand(var.ssh_public_key_path)))}"
    block-project-ssh-keys = "true"
    enable-oslogin         = "false"
    startup-script         = local.startup_script # Tailscale (tailscale.tf)
  }

  # Changing the machine type stops the VM instead of failing
  allow_stopping_for_update = true

  depends_on = [
    google_project_iam_member.host,
    google_secret_manager_secret_iam_member.host_reads_tailscale,
    google_compute_router_nat.lab, # the startup script downloads Tailscale
  ]
}
