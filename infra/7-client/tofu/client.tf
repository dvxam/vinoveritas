# CLIENT01, user workstation of the lab (Ubuntu Desktop, Mission 6): single card in VLAN 30.
# Address from FW01's DHCP (Kea), reserved for this MAC so that Ansible can find it:
# libvirt does not see that lease, hence wait = false.
module "client01" {
  source = "../../modules/debian_vm"

  name  = "client01"
  vcpu  = 2
  ram   = 4096
  disk  = 25
  video = "virtio" # the desktop needs more than the default card (848 x 480)
  cards = [{
    network = "seg-cli"
    mac     = "02:50:00:00:30:10" # client01_mac in ../../ansible/group_vars/all.yml
    dhcp    = true
    wait    = false
  }]

  pool       = local.pool
  base_image = var.base_image
  admin_user = var.admin_user
  ssh_keys   = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
}

locals {
  pool = "lab" # pool and seg-cli network of step 2
}
