# APIs used by this folder. Not disabled on destroy: other folders may use them.

resource "google_project_service" "this" {
  for_each = toset([
    "compute.googleapis.com",
    "iap.googleapis.com", # SSH through IAP, the only way in
  ])

  service            = each.value
  disable_on_destroy = false
}
