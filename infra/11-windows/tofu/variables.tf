# No secrets here. Local values go in terraform.tfvars (ignored by Git).

variable "host_name" {
  description = "Host VM of step 1, reached through IAP"
  type        = string
  default     = "lab-vm-host"
}

variable "windows_iso" {
  description = "Windows 11 Enterprise Evaluation ISO on the host, copied there by hand (docs/labo/etape-11-windows.md)"
  type        = string
  default     = "/var/lib/libvirt/images/base/windows-11-eval.iso"
}
