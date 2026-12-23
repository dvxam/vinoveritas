# IA01, assistant of the staff (Debian 13, Ollama and Open WebUI, off-domain): single card in VLAN 20.
# DNS: DC01, which forwards the other names to FW01.
module "ia01" {
  source = "../../modules/debian_vm"

  name      = "ia01"
  vcpu      = 4
  ram       = 10240 # up to 6 GiB for the two language models
  disk      = 40
  data_disk = 10 # LUKS2 volume: the assistant keeps a copy of every share (measure 17 / R17)
  tpm       = true
  cards = [{
    network    = "seg-ia"
    mac        = "02:50:00:00:20:50"
    ip         = "${local.ia01_ip}/24"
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
  pool    = "lab"         # pool and seg-ia network of step 2
  ia01_ip = "10.50.20.50" # also in ../../ansible/group_vars/all.yml
}
