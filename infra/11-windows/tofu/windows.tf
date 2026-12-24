# WIN01, Windows 11 workstation of the SIEM project: single card in VLAN 30, next to CLIENT01.
# Created empty, with the installer ISO attached: Windows is installed by hand (Cockpit console).
module "win01" {
  source = "../../modules/windows_vm"

  name    = "win01"
  vcpu    = 2
  ram     = 8192
  disk    = 80
  network = "seg-cli"
  mac     = "02:50:00:00:30:11" # win01_mac in ../../ansible/group_vars/all.yml

  pool        = "lab" # pool and seg-cli network of step 2
  windows_iso = var.windows_iso
}
