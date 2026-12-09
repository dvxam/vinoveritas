terraform {
  required_version = ">= 1.8"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }

  backend "gcs" {
    bucket = "vinoveritas-1312-tofu-state"
    prefix = "infra/1-host/tofu"
  }
}
