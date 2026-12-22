# SIEM01, SIEM server of the lab (Debian 13, Wazuh, off-domain): single card in VLAN 20.
# DNS: DC01, which forwards the other names to FW01.
module "siem01" {
  source = "../../modules/debian_vm"

  name = "siem01"
  vcpu = 4
  ram  = 8192
  disk = 50
  cards = [{
    network    = "seg-siem"
    mac        = "02:50:00:00:20:30"
    ip         = "${local.siem01_ip}/24"
    gateway    = "10.50.20.1"
    dns        = ["10.50.20.10"]
    dns_search = ["vinoveritas.local"]
  }]

  pool       = local.pool
  base_image = var.base_image
  admin_user = var.admin_user
  ssh_keys   = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
}

locals {
  pool      = "lab"         # pool and seg-siem network of step 2
  siem01_ip = "10.50.20.30" # also in ../../ansible/group_vars/all.yml
}
