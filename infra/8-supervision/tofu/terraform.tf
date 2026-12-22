terraform {
  required_version = ">= 1.8"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.9.9"
    }
  }

  backend "gcs" {
    bucket = "vinoveritas-1312-tofu-state"
    prefix = "infra/8-supervision/tofu"
  }
}
