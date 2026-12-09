# No secrets here. Local values go in terraform.tfvars (ignored by Git).

variable "project_id" {
  description = "GCP project hosting the lab"
  type        = string
  default     = "vinoveritas-1312"
}

variable "region" {
  description = "GCP region (europe-west9 = Paris)"
  type        = string
  default     = "europe-west9"
}

variable "zone" {
  description = "GCP zone of the host VM"
  type        = string
  default     = "europe-west9-a"
}

# --- Network ----------------------------------------------------------------------

variable "subnet_cidr" {
  description = "Subnet of the host VM. Must not overlap the lab (10.50.0.0/16), the Tailscale range (100.64.0.0/10) or the libvirt nat network (192.168.206.0/24)"
  type        = string
  default     = "10.10.0.0/24"
}

# --- Host VM ----------------------------------------------------------------------

variable "host_name" {
  description = "Name of the host VM (replaces the OVH server pve)"
  type        = string
  default     = "lab-host"
}

variable "machine_type" {
  description = "Machine type. Nested virtualization needs an Intel series (N1, N2, C2, C3...). The lab VMs add up to about 26 GiB of RAM: n2-highmem-8 (8 vCPU, 64 GiB) leaves room for the host and later VMs"
  type        = string
  default     = "n2-highmem-8"

  validation {
    condition     = can(regex("^(n1|n2|c2|c3|c4)-", var.machine_type))
    error_message = "Nested virtualization (KVM inside the VM) needs an Intel machine series: n1, n2, c2, c3 or c4."
  }
}

variable "boot_image" {
  description = "Boot image of the host VM, as project/family: always the latest image of the family (= --image-project=debian-cloud --image-family=debian-13)"
  type        = string
  default     = "debian-cloud/debian-13"
}

variable "boot_disk_size_gb" {
  description = "Boot disk size, which also holds the libvirt pool (images, ISOs, VM disks)"
  type        = number
  default     = 250
}

variable "boot_disk_type" {
  description = "Boot disk type"
  type        = string
  default     = "pd-balanced"
}

# --- SSH access -------------------------------------------------------------------

variable "ssh_user" {
  description = "SSH account on the VM, same as on the former OVH server (sudo without password, created by the guest agent)"
  type        = string
  default     = "debian"
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key installed for ssh_user"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

# --- Tailscale --------------------------------------------------------------------

variable "tailscale_secret_id" {
  description = "Secret Manager secret holding the Tailscale auth key (created by hand, see README.md)"
  type        = string
  default     = "tailscale-auth-key"
}

variable "tailscale_tag" {
  description = "Tailscale tag of the host VM: must be declared in the tailnet policy (tagOwners)"
  type        = string
  default     = "tag:lab-host"
}
