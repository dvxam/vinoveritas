# The school network of the subject: FW01's WAN, and the temporary links of the Debian VMs.
# libvirt NATs it behind the host, which goes out through Cloud NAT.
resource "libvirt_network" "nat" {
  name      = "nat"
  autostart = true

  bridge = {
    name = "lab-nat"
  }

  forward = {
    mode = "nat"
  }

  # MTU of the GCP network: larger frames would not leave the host
  mtu = {
    size = 1460
  }

  ips = [{
    address = local.nat.gateway
    prefix  = local.nat.prefix

    dhcp = {
      ranges = [{
        start = local.nat.dhcp_from
        end   = local.nat.dhcp_to
      }]
    }
  }]
}

# One isolated network per machine, wired to a port of OVS: no address on the host, no DHCP,
# no way out (the VMware LAN Segments of the subject). The bridge does not filter VLANs,
# so seg-trunk carries the tagged frames between FW01 and OVS.
resource "libvirt_network" "segment" {
  for_each = local.ovs_ports

  name      = each.key
  autostart = true

  bridge = {
    name = each.key
  }
}

locals {
  nat = {
    gateway   = "192.168.206.1" # the host
    prefix    = 24
    dhcp_from = "192.168.206.100"
    dhcp_to   = "192.168.206.199"
  }

  # Segment => MAC of its card on OVS. Same table in ../ansible/group_vars/all.yml, with the VLANs.
  ovs_ports = {
    "seg-trunk"       = "02:50:00:00:01:01"
    "seg-admin"       = "02:50:00:00:01:10"
    "seg-dc"          = "02:50:00:00:01:20"
    "seg-fs"          = "02:50:00:00:01:21"
    "seg-siem"        = "02:50:00:00:01:22"
    "seg-supervision" = "02:50:00:00:01:23"
    "seg-ia"          = "02:50:00:00:01:24"
    "seg-cli"         = "02:50:00:00:01:30"
    "seg-backup"      = "02:50:00:00:01:40"
    "seg-portail"     = "02:50:00:00:01:60"
    "seg-nextcloud"   = "02:50:00:00:01:61"
  }
}
