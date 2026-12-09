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

variable "windows_iso" {
  description = "Windows Server 2022 ISO filename inside media_dir (same name in ../ansible/roles/media/defaults/main.yml)"
  type        = string
  default     = "win2022-eval.iso"
}
