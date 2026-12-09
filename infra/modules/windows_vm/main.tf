# Generic Windows VM (DC01, FS01, CLIENT01): empty SATA disk, Windows installer ISO and
# autounattend.xml ISO, fixed MAC address on a single isolated libvirt segment.
# BIOS is the default (uefi = false): standard Microsoft ISOs prompt "Press any key to boot from CD"
# under UEFI and time out without console input; under BIOS with disk first, SeaBIOS falls back to
# the installer ISO while the disk is empty and boots from disk once installed.

terraform {
  required_providers {
    libvirt = {
      source = "dmacvicar/libvirt"
    }
  }
}

resource "libvirt_volume" "disk" {
  name          = "${var.name}.qcow2"
  pool          = var.pool
  capacity      = var.disk
  capacity_unit = "GiB"

  target = {
    format = { type = "qcow2" }
  }
}

resource "libvirt_domain" "vm" {
  name        = var.name
  type        = "kvm"
  vcpu        = var.vcpu
  memory      = var.ram
  memory_unit = "MiB"
  autostart   = true
  running     = true

  cpu = { mode = "host-passthrough" }

  # firmware = "efi" lets libvirt pick Debian 13's OVMF firmware and NVRAM automatically
  os = merge(
    {
      type         = "hvm"
      type_arch    = "x86_64"
      type_machine = "q35"
    },
    var.uefi ? { firmware = "efi" } : {},
  )

  features = {
    acpi = true
    apic = {}
  }

  devices = merge(
    {
      # Disks by path, not as pool volumes (AppArmor, see modules/debian_vm).
      # Disk first: falls back to windows_iso while empty, then boots from disk after setup.
      disks = [
        {
          source = { file = { file = libvirt_volume.disk.path } }
          target = { bus = "sata", dev = "sda" }
          driver = { name = "qemu", type = "qcow2" }
          boot   = { order = 1 }
        },
        {
          device = "cdrom"
          source = { file = { file = var.windows_iso } }
          target = { bus = "sata", dev = "sdb" }
          boot   = { order = 2 }
        },
        {
          device = "cdrom"
          source = { file = { file = var.unattend_iso } }
          target = { bus = "sata", dev = "sdc" }
        },
      ]

      interfaces = [{
        model  = { type = var.nic_model }
        mac    = { address = var.mac }
        source = { network = { network = var.network } }
      }]

      # Console in Cockpit (Machines page)
      graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]
    },
    var.tpm ? {
      tpms = [{
        model = "tpm-crb"
        backend = {
          emulator = {
            version = "2.0"
          }
        }
      }]
    } : {},
  )

  # A new disk is only read by a new VM: otherwise QEMU keeps running on the deleted old disk
  lifecycle {
    replace_triggered_by = [libvirt_volume.disk]
  }
}
