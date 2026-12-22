variable "name" {
  description = "Name of the VM in libvirt, also its hostname"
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
  description = "System disk, in GiB: cloud-init grows the partition to it"
  type        = number
}

variable "data_disk" {
  description = "Optional dedicated data disk (vdb), in GiB; null attaches none"
  type        = number
  default     = null
}

variable "tpm" {
  description = "Attach an emulated TPM 2.0 device (swtpm, persistent state) for LUKS unlocking"
  type        = bool
  default     = false
}

variable "cards" {
  description = <<-EOT
    Network cards, in order. Without ip nor dhcp the card is left unconfigured (OVS ports).
    ip in CIDR notation. With a gateway, the card carries the default route and the DNS servers
    (gateway by default, or dns when set). name renames the card (set-name). wait: wait for the
    DHCP lease in libvirt, false when the DHCP server is not libvirt's (FW01's Kea).
  EOT
  type = list(object({
    network    = string
    mac        = string
    ip         = optional(string)
    gateway    = optional(string)
    dns        = optional(list(string))
    dns_search = optional(list(string))
    dhcp       = optional(bool, false)
    wait       = optional(bool, true)
    name       = optional(string)
  }))
}

variable "vlans" {
  description = "802.1Q interfaces, by name: VLAN id, index of the parent card in cards, address in CIDR"
  type = map(object({
    id   = number
    card = number
    ip   = string
  }))
  default = {}
}

variable "pool" {
  description = "libvirt pool of the disks"
  type        = string
}

variable "base_image" {
  description = "Path on the host of the cloud image (Debian, or Ubuntu for CLIENT01), backing file of the system disk"
  type        = string
}

variable "admin_user" {
  description = "Account created by cloud-init, with sudo"
  type        = string
}

variable "ssh_keys" {
  description = "SSH public keys installed by cloud-init for admin_user"
  type        = list(string)
}

variable "video" {
  description = "Model of the video card; null leaves libvirt's default (cirrus), enough for a text console"
  type        = string
  default     = null
}
