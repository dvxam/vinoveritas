# FW01, firewall and router of the lab (Mission 2), Debian 13:
#   - wan on nat, by DHCP: the school network;
#   - trunk on seg-trunk, 802.1Q trunk towards OVS, one VLAN interface per zone (gateway .1).
# cloud-init sets the whole network; Ansible (../ansible) sets nftables, DHCP, DNS, NTP and logs.
module "fw01" {
  source = "../../modules/debian_vm"

  name = "fw01"
  vcpu = 2
  ram  = 1024
  disk = 8
  cards = [
    { network = "nat", mac = "02:50:00:00:00:00", dhcp = true, name = "wan" },
    { network = "seg-trunk", mac = "02:50:00:00:00:01", name = "trunk" },
  ]
  # Same addresses in ../../ansible/group_vars/all.yml (zones)
  vlans = {
    admin      = { id = 10, card = 1, ip = "10.50.10.1/24" }
    serveurs   = { id = 20, card = 1, ip = "10.50.20.1/24" }
    postes     = { id = 30, card = 1, ip = "10.50.30.1/24" }
    sauvegarde = { id = 40, card = 1, ip = "10.50.40.1/24" }
    dmz        = { id = 60, card = 1, ip = "10.50.60.1/24" }
  }

  pool       = "lab" # pool and networks (nat, seg-trunk) of step 2
  base_image = var.base_image
  admin_user = var.admin_user
  ssh_keys   = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
}
