# No secrets here. Local values go in terraform.tfvars (ignored by Git).

variable "host_name" {
  description = "Host VM of step 1, reached through IAP"
  type        = string
  default     = "lab-vm-host"
}

variable "media_dir" {
  description = "Installation media on the host, written by ../ansible/media.yml (role media)"
  type        = string
  default     = "/var/lib/libvirt/images/media"
}
