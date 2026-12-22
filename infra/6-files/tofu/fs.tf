# FS01, file server of the lab (Debian 13, Samba member of the domain, Mission 5): single card
# in VLAN 20. DNS: DC01, which forwards the other names to FW01.
module "fs01" {
  source = "../../modules/debian_vm"

  name      = "fs01"
  vcpu      = 2
  ram       = 2048
  disk      = 20
  data_disk = 10 # dedicated LUKS2 encrypted volume for /srv/partages (Measure 13 / R11)
  tpm       = true
  cards = [{
    network    = "seg-fs"
    mac        = "02:50:00:00:20:20"
    ip         = "${local.fs01_ip}/24"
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
  pool    = "lab"         # pool and seg-fs network of step 2
  fs01_ip = "10.50.20.20" # also in ../../ansible/group_vars/all.yml
}
