# Open vSwitch, the switch of the lab: one card per segment, like the ports of a real switch.
# The segment cards get no address (Ansible makes them OVS ports). The nat card is temporary:
# it lets Ansible configure the VM before its management port exists, and gets the packages.
module "ovs" {
  source = "../../modules/debian_vm"

  name = "ovs"
  vcpu = 1
  ram  = 1024
  disk = 8
  cards = concat(
    [{
      network = libvirt_network.nat.name
      mac     = "02:50:00:00:01:00"
      ip      = "${local.ovs_nat_ip}/${local.nat.prefix}"
      gateway = local.nat.gateway
    }],
    [for segment, mac in local.ovs_ports : { network = libvirt_network.segment[segment].name, mac = mac }],
  )

  pool       = libvirt_pool.lab.name
  base_image = var.base_image
  admin_user = var.admin_user
  ssh_keys   = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
}

locals {
  ovs_nat_ip = "192.168.206.2" # also in ../ansible/inventory.yml
}
