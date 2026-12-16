# No secrets here. Local values go in terraform.tfvars (ignored by Git).

variable "host_name" {
  description = "Host VM of step 1, reached through IAP"
  type        = string
  default     = "lab-vm-host"
}

variable "base_image" {
  description = "Ubuntu 26.04 LTS cloud image on the host, downloaded by step 1 (role images)"
  type        = string
  default     = "/var/lib/libvirt/images/base/ubuntu-26.04-server-cloudimg-amd64.img"
}

variable "admin_user" {
  description = "Local administration account created by cloud-init on CLIENT01"
  type        = string
  default     = "ubuntu"
}

variable "ssh_public_key_path" {
  description = "SSH public key installed by cloud-init for admin_user"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}
