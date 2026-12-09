# APIs used by this folder. Not disabled on destroy: other folders may use them.
# secretmanager.googleapis.com is enabled by hand before the first apply (README.md, "Premier lancement"):
# the Tailscale secret must exist before the VM boots.

resource "google_project_service" "this" {
  for_each = toset([
    "compute.googleapis.com",
    "iap.googleapis.com", # SSH through IAP, fallback when Tailscale is down
    "secretmanager.googleapis.com",
  ])

  service            = each.value
  disable_on_destroy = false
}
