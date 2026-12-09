# DC01, Active Directory and DNS controller (Windows Server 2022, Mission 2 & 4):
# single e1000e card in VLAN 20 (seg-dc), no temporary nat card. Installed unattended from the
# Windows Server 2022 ISO and dc01-unattend.iso prepared by ../ansible/media.yml.
module "dc01" {
  source = "../../modules/windows_vm"

  name         = "dc01"
  vcpu         = 4
  ram          = 4096
  disk         = 40
  pool         = local.pool
  windows_iso  = "${var.media_dir}/${var.windows_iso}"
  unattend_iso = "${var.media_dir}/dc01-unattend.iso"
  network      = "seg-dc"
  mac          = "02:50:00:00:20:10"
}

locals {
  pool    = "lab"         # pool and seg-dc network of step 2
  dc01_ip = "10.50.20.10" # also in ../ansible/group_vars/all.yml
}
