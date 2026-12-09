# pfSense, firewall and router of the lab (Mission 2):
#   - WAN em0 on nat, by DHCP: the school network;
#   - LAN em1 on seg-trunk, 802.1Q trunk towards OVS: VLAN 10, 20, 30, 40.
# OpenTofu creates the VM. pfSense is installed at the console (README), from the installation ISO;
# the bootstrap ISO then sets the minimum Ansible needs. Both ISOs come from ../ansible/media.yml.

# Empty disk: pfSense's installer partitions it
resource "libvirt_volume" "pfsense" {
  name          = "pfsense.qcow2"
  pool          = local.pool
  capacity      = 16
  capacity_unit = "GiB"

  target = {
    format = { type = "qcow2" }
  }
}

resource "libvirt_domain" "pfsense" {
  name        = "pfsense"
  type        = "kvm"
  vcpu        = 2
  memory      = 2048
  memory_unit = "MiB"
  autostart   = true
  running     = true

  cpu = { mode = "host-passthrough" }

  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = "q35"
  }

  # The provider adds neither by default. Linux copes, FreeBSD does not: without ACPI,
  # pfSense finds no network card at all on q35 (and panics on i440fx).
  features = {
    acpi = true
    apic = {}
  }

  devices = {
    # Disk first: while it is empty, the VM falls back to the installation ISO; once installed,
    # it boots on the disk. By path, not as pool volumes (AppArmor, see modules/debian_vm).
    disks = [
      {
        source = { file = { file = libvirt_volume.pfsense.path } }
        target = { bus = "sata", dev = "sda" }
        driver = { name = "qemu", type = "qcow2" }
        boot   = { order = 1 }
      },
      {
        device = "cdrom"
        source = { file = { file = "${var.media_dir}/${local.installer_iso}" } }
        target = { bus = "sata", dev = "sdb" }
        boot   = { order = 2 }
      },
      # Mounted by its label (iso9660/BOOTSTRAP), whatever cd number FreeBSD gives it
      {
        device = "cdrom"
        source = { file = { file = "${var.media_dir}/pfsense-bootstrap.iso" } }
        target = { bus = "sata", dev = "sdc" }
      },
    ]

    # e1000: pfSense names them em0 and em1, as in the report (Mission 2)
    interfaces = [
      {
        model  = { type = "e1000" }
        mac    = { address = "02:50:00:00:00:00" }
        source = { network = { network = "nat" } }
      },
      {
        model  = { type = "e1000" }
        mac    = { address = "02:50:00:00:00:01" }
        source = { network = { network = "seg-trunk" } }
      },
    ]

    # Console in Cockpit (Machines page): the installation is done there
    graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]
  }

  # A new disk is only read by a new VM: otherwise QEMU keeps running on the deleted old disk
  lifecycle {
    replace_triggered_by = [libvirt_volume.pfsense]
  }
}

locals {
  pool = "lab" # pool and networks (nat, seg-trunk) of step 2

  # Same name in ../ansible/roles/media/defaults/main.yml
  installer_iso = "pfSense-CE-2.7.2-RELEASE-amd64.iso"
}
