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
  tags         = ["lab-vm-host"]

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
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  service_account {
    email  = google_service_account.host.email
    scopes = ["cloud-platform"]
  }

  metadata = {
    ssh-keys               = "${var.ssh_user}:${trimspace(file(pathexpand(var.ssh_public_key_path)))}"
    block-project-ssh-keys = "true"
    enable-oslogin         = "false"
  }

  allow_stopping_for_update = true

  depends_on = [google_project_iam_member.host]
}
