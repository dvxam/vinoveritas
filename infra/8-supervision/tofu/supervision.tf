# SUPERVISION01, monitoring server of the lab (Debian 13, Zabbix, off-domain): single card in
# VLAN 20. DNS: DC01, which forwards the other names to FW01.
module "supervision01" {
  source = "../../modules/debian_vm"

  name = "supervision01"
  vcpu = 2
  ram  = 4096
  disk = 30
  cards = [{
    network    = "seg-supervision"
    mac        = "02:50:00:00:20:40"
    ip         = "${local.supervision01_ip}/24"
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
  pool             = "lab"         # pool and seg-supervision network of step 2
  supervision01_ip = "10.50.20.40" # also in ../../ansible/group_vars/all.yml
}
