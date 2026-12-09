terraform {
  required_version = ">= 1.8"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }

  # State in a GCS bucket, created once by hand (see README.md, "Premier lancement").
  # A backend cannot read variables: the bucket name is written here.
  backend "gcs" {
    bucket = "vinoveritas-1312-tofu-state"
    prefix = "infra/1-host/tofu"
  }
}
