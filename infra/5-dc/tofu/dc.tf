# DC01, domain controller of the lab (Debian 13, Samba AD DC, Mission 4): single card in VLAN 20.
# DNS: Samba itself once provisioned (127.0.0.1); FW01 until then, for the packages (F9).
module "dc01" {
  source = "../../modules/debian_vm"

  name = "dc01"
  vcpu = 2
  ram  = 2048
  disk = 16
  cards = [{
    network    = "seg-dc"
    mac        = "02:50:00:00:20:10"
    ip         = "${local.dc01_ip}/24"
    gateway    = "10.50.20.1"
    dns        = ["127.0.0.1", "10.50.20.1"]
    dns_search = ["vinoveritas.local"]
  }]

  pool       = local.pool
  base_image = var.base_image
  admin_user = var.admin_user
  ssh_keys   = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
}

locals {
  pool    = "lab"         # pool and seg-dc network of step 2
  dc01_ip = "10.50.20.10" # also in ../../ansible/group_vars/all.yml
}
