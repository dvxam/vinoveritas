# BACKUP01, backup server of the lab (Debian 13, restic, off-domain): single card in VLAN 40.
# DNS: FW01 (F19), so that a restore never depends on the domain.
module "backup01" {
  source = "../../modules/debian_vm"

  name      = "backup01"
  vcpu      = 2
  ram       = 2048
  disk      = 20
  data_disk = 30 # restic repository, kept apart from the system disk
  cards = [{
    network = "seg-backup"
    mac     = "02:50:00:00:40:10"
    ip      = "${local.backup01_ip}/24"
    gateway = "10.50.40.1"
  }]

  pool       = local.pool
  base_image = var.base_image
  admin_user = var.admin_user
  ssh_keys   = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
}

locals {
  pool        = "lab"         # pool and seg-backup network of step 2
  backup01_ip = "10.50.40.10" # also in ../../ansible/group_vars/all.yml
}
