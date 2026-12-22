# External access of the travelling sales staff: two Debian 13 VMs, off-domain, in the DMZ (VLAN 60).
# FW01 forwards HTTPS to the portal only (F30); Nextcloud is never reached directly.
module "portail01" {
  source = "../../modules/debian_vm"

  name = "portail01"
  vcpu = 1
  ram  = 1024
  disk = 10
  cards = [{
    network = "seg-portail"
    mac     = "02:50:00:00:60:10"
    ip      = "${local.portail01_ip}/24"
    gateway = local.gateway
  }]

  pool       = local.pool
  base_image = var.base_image
  admin_user = var.admin_user
  ssh_keys   = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
}

module "nextcloud01" {
  source = "../../modules/debian_vm"

  name = "nextcloud01"
  vcpu = 2
  ram  = 4096
  disk = 30
  cards = [{
    network = "seg-nextcloud"
    mac     = "02:50:00:00:60:20"
    ip      = "${local.nextcloud01_ip}/24"
    gateway = local.gateway
  }]

  pool       = local.pool
  base_image = var.base_image
  admin_user = var.admin_user
  ssh_keys   = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
}

locals {
  pool = "lab" # pool and segments of step 2
  # Also in ../../ansible/group_vars/all.yml
  gateway        = "10.50.60.1"
  portail01_ip   = "10.50.60.10"
  nextcloud01_ip = "10.50.60.20"
}
