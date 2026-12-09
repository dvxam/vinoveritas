# Credentials: Application Default Credentials (gcloud auth application-default login)
provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone

  default_labels = {
    project    = "vinoveritas"
    managed-by = "opentofu"
  }
}
