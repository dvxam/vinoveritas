# Tailscale on the host VM: admin access from the Mac, without any open port.
# The VM joins the tailnet on its first boot (startup script, scripts/startup.sh.tftpl),
# so a re-created VM comes back on its own.
#
# The auth key is a secret: it is never in this code nor in the state. It is stored by hand
# in Secret Manager (README.md, "Premier lancement"); only the VM's service account can read it.

data "google_secret_manager_secret" "tailscale" {
  secret_id = var.tailscale_secret_id

  depends_on = [google_project_service.this]
}

resource "google_secret_manager_secret_iam_member" "host_reads_tailscale" {
  secret_id = data.google_secret_manager_secret.tailscale.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.host.email}"
}

locals {
  startup_script = templatefile("${path.module}/scripts/startup.sh.tftpl", {
    project_id = var.project_id
    secret_id  = var.tailscale_secret_id
    hostname   = var.host_name
    tag        = var.tailscale_tag
  })
}
