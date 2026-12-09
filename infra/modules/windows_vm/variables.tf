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
}

variable "pool" {
  description = "libvirt storage pool for the system disk"
  type        = string
}

variable "windows_iso" {
  description = "Path on the host to the Windows installation ISO"
  type        = string
}

variable "unattend_iso" {
  description = "Path on the host to the ISO containing autounattend.xml and bootstrap scripts"
  type        = string
}

variable "network" {
  description = "libvirt segment network the VM attaches to"
  type        = string
}

variable "mac" {
  description = "Fixed MAC address of the network card"
  type        = string
}

variable "nic_model" {
  description = "Emulated NIC model (e1000e has native drivers in Windows Server 2022 and Windows 11)"
  type        = string
  default     = "e1000e"
}

variable "tpm" {
  description = "Attach an emulated TPM 2.0 (swtpm, required for Windows 11 CLIENT01)"
  type        = bool
  default     = false
}

variable "uefi" {
  description = "Use OVMF UEFI firmware instead of BIOS (BIOS is default for unattended Windows Server 2022 boot)"
  type        = bool
  default     = false
}
