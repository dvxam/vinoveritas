# No secrets here. Local values go in terraform.tfvars (ignored by Git).

variable "host_name" {
  description = "Host VM of step 1, reached through IAP"
  type        = string
  default     = "lab-vm-host"
}

variable "base_image" {
  description = "Debian 13 cloud image on the host, downloaded by step 1 (role images)"
  type        = string
  default     = "/var/lib/libvirt/images/base/debian-13-genericcloud-amd64.qcow2"
}

variable "admin_user" {
  description = "Account created by cloud-init on the Debian VMs, same as on the host"
  type        = string
  default     = "debian"
}

variable "ssh_public_key_path" {
  description = "SSH public key installed by cloud-init for admin_user"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}
