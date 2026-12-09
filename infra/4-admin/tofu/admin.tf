# ADMIN01, administration workstation of the lab (Debian 13, off-domain, Mission 2):
# single card in VLAN 10 (seg-admin), no temporary nat card. Outbound updates go through
# pfSense (F18, SORTIE_ADMIN); target DNS is DC01 (F12), not pfSense (F19 is OVS/BACKUP01 only).
module "admin01" {
  source = "../../modules/debian_vm"

  name = "admin01"
  vcpu = 2
  ram  = 2048
  disk = 20
  cards = [{
    network    = "seg-admin"
    mac        = "02:50:00:00:10:10"
    ip         = "${local.admin01_ip}/24"
    gateway    = "10.50.10.1"
    dns        = ["10.50.20.10"]
    dns_search = ["vinoveritas.local"]
  }]

  pool       = local.pool
  base_image = var.base_image
  admin_user = var.admin_user
  ssh_keys   = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
}

locals {
  pool       = "lab"         # pool and seg-admin network of step 2
  admin01_ip = "10.50.10.10" # also in ../ansible/group_vars/all.yml
}
