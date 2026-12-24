variable "name" {
  description = "Name of the VM in libvirt"
  type        = string
}

variable "vcpu" {
  type = number
}

variable "ram" {
  description = "Memory, in MiB"
  type        = number
}

variable "disk" {
  description = "System disk, in GiB"
  type        = number

  validation {
    condition     = var.disk >= 64
    error_message = "Windows 11 needs a disk of at least 64 GiB."
  }
}

variable "network" {
  description = "libvirt network of the only card"
  type        = string
}

variable "mac" {
  description = "Fixed MAC address, for the DHCP reservation"
  type        = string
}

variable "pool" {
  description = "libvirt pool of the disk"
  type        = string
}

variable "windows_iso" {
  description = "Path on the host of the Windows installer ISO"
  type        = string
}

variable "time_zone" {
  description = "Time zone of the hardware clock, the one chosen in Windows"
  type        = string
  default     = "Europe/Paris"
}
