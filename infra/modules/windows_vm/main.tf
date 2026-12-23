# Windows 11 VM, empty: Windows is installed by hand from the ISO, through the Cockpit console.
# UEFI with Secure Boot and a TPM 2.0 are required by Windows 11. The disk (SATA) and the card
# (e1000e) use drivers included in Windows, which has none for VirtIO.

terraform {
  required_providers {
    libvirt = {
      source = "dmacvicar/libvirt"
    }
  }
}

resource "libvirt_volume" "system" {
  name          = "${var.name}.qcow2"
  pool          = var.pool
  capacity      = var.disk
  capacity_unit = "GiB"

  target = {
    format = { type = "qcow2" }
  }

  # Windows was installed by hand: code cannot rebuild what this disk holds
  lifecycle {
    prevent_destroy = true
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

  # libvirt picks the OVMF firmware that has these features: enrolled-keys means that the
  # Microsoft keys are in place, without which Secure Boot is available but not enforced
  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = "q35"
    firmware     = "efi"
    firmware_info = {
      # Alphabetical, as libvirt returns them: any other order fails after apply
      features = [
        { name = "enrolled-keys", enabled = "yes" },
        { name = "secure-boot", enabled = "yes" },
      ]
    }
  }

  # SMM protects the Secure Boot variables from the guest
  features = {
    acpi = true
    apic = {}
    smm  = { state = "on" }
  }

  # Windows reads the hardware clock as local time, not UTC
  clock = {
    offset    = "timezone"
    time_zone = var.time_zone
  }

  devices = {
    # Disks by path, not as pool volumes (AppArmor, see modules/debian_vm).
    # Disk first: while it is empty the firmware falls through to the ISO, later boots use the disk
    disks = [
      {
        source = { file = { file = libvirt_volume.system.path } }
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
    ]

    interfaces = [{
      model  = { type = "e1000e" }
      mac    = { address = var.mac }
      source = { network = { network = var.network } }
    }]

    tpms = [{
      model = "tpm-crb"
      backend = {
        emulator = {
          version          = "2.0"
          persistent_state = "yes"
        }
      }
    }]

    # Console in Cockpit (Machines page). The tablet sends absolute positions: without it, the
    # pointer of the guest drifts away from the one of the browser
    graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]
    inputs   = [{ type = "tablet", bus = "usb" }]

    # libvirt's default card (cirrus) is too old for UEFI and Windows 11
    videos = [{ model = { type = "vga" } }]
  }
}
