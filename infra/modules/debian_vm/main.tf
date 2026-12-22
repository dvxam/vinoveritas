# Debian 13 VM built from the cloud image: cloud-init sets the hostname, addresses, account and SSH key.
# MAC addresses are fixed: cloud-init uses them to recognise each card, and they survive a rebuild.

terraform {
  required_providers {
    libvirt = {
      source = "dmacvicar/libvirt"
    }
  }
}

# Only the VM's writes are stored: the Debian image is the backing file
resource "libvirt_volume" "system" {
  name          = "${var.name}.qcow2"
  pool          = var.pool
  capacity      = var.disk
  capacity_unit = "GiB"

  target = {
    format = { type = "qcow2" }
  }

  backing_store = {
    path   = var.base_image
    format = { type = "qcow2" }
  }
}

resource "libvirt_volume" "data" {
  count         = var.data_disk == null ? 0 : 1
  name          = "${var.name}-data.qcow2"
  pool          = var.pool
  capacity      = var.data_disk
  capacity_unit = "GiB"

  target = {
    format = { type = "qcow2" }
  }
}

locals {
  vlan_parents = distinct([for vlan in values(var.vlans) : vlan.card])
  card_names   = { for i, card in var.cards : "card${i}" => card.name if card.name != null }
}

resource "libvirt_cloudinit_disk" "init" {
  name = "${var.name}-cloudinit"

  meta_data = yamlencode({
    instance-id    = var.name
    local-hostname = var.name
  })

  user_data = join("\n", ["#cloud-config", yamlencode({
    users = [{
      name                = var.admin_user
      groups              = ["sudo"]
      shell               = "/bin/bash"
      sudo                = "ALL=(ALL) NOPASSWD:ALL"
      ssh_authorized_keys = var.ssh_keys
    }]
  })])

  # One map per kind of card, because each kind has different keys
  network_config = yamlencode(merge({
    version = 2
    ethernets = { for key, card in merge(
      {
        for i, card in var.cards : "card${i}" => {
          match = { macaddress = card.mac }
          dhcp4 = true
        } if card.dhcp
      },
      {
        for i, card in var.cards : "card${i}" => {
          match     = { macaddress = card.mac }
          addresses = [card.ip]
        } if card.ip != null && card.gateway == null
      },
      {
        for i, card in var.cards : "card${i}" => {
          match     = { macaddress = card.mac }
          addresses = [card.ip]
          routes    = [{ to = "default", via = card.gateway }]
          nameservers = merge(
            { addresses = coalesce(card.dns, [card.gateway]) },
            card.dns_search != null ? { search = card.dns_search } : {},
          )
        } if card.ip != null && card.gateway != null
      },
      # Parent of a VLAN, without address of its own
      {
        for i, card in var.cards : "card${i}" => {
          match = { macaddress = card.mac }
        } if contains(local.vlan_parents, i)
      },
    ) : key => merge(card, lookup(local.card_names, key, null) != null ? { set-name = local.card_names[key] } : {}) }
    }, length(var.vlans) > 0 ? {
    vlans = { for name, vlan in var.vlans : name => {
      id        = vlan.id
      link      = "card${vlan.card}"
      addresses = [vlan.ip]
    } }
  } : {}))
}

resource "libvirt_volume" "cloudinit" {
  name = "${var.name}-cloudinit.iso"
  pool = var.pool

  # The provider detects the ISO and records "iso": any other value fails after apply
  target = {
    format = { type = "iso" }
  }

  create = {
    content = {
      url = libvirt_cloudinit_disk.init.path
    }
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

  # TPM 2.0 (tpm-crb) is discovered by Linux through the ACPI TPM2 table
  features = var.tpm ? { acpi = true } : null

  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = "q35"
  }

  devices = {
    # Disks by path, not as pool volumes: libvirt leaves pool volumes out of the AppArmor
    # profile it writes for the VM, and QEMU then gets "Permission denied"
    # discard: fstrim in the VM gives the freed blocks back to the host
    disks = concat(
      [
        {
          source = { file = { file = libvirt_volume.system.path } }
          target = { bus = "virtio", dev = "vda" }
          driver = { name = "qemu", type = "qcow2", discard = "unmap" }
        },
        {
          device = "cdrom"
          source = { file = { file = libvirt_volume.cloudinit.path } }
          target = { bus = "sata", dev = "sda" }
        },
      ],
      var.data_disk == null ? [] : [{
        source = { file = { file = libvirt_volume.data[0].path } }
        target = { bus = "virtio", dev = "vdb" }
        driver = { name = "qemu", type = "qcow2", discard = "unmap" }
      }],
    )

    interfaces = [for card in var.cards : {
      model  = { type = "virtio" }
      mac    = { address = card.mac }
      source = { network = { network = card.network } }

      # Only libvirt's own DHCP (the nat network) gives a lease that libvirt can read
      wait_for_ip = card.dhcp && card.wait ? { timeout = 300, source = "lease" } : null
    }]

    # Emulated TPM 2.0 (swtpm on host) for automatic LUKS2 unlocking at boot
    tpms = var.tpm ? [{
      model = "tpm-crb"
      backend = {
        emulator = {
          version          = "2.0"
          persistent_state = "yes"
        }
      }
    }] : null

    # Console in Cockpit (Machines page)
    graphics = [{ vnc = { auto_port = true, listen = "127.0.0.1" } }]
    videos   = var.video == null ? null : [{ model = { type = var.video } }]
  }

  # A new disk is only read by a new VM: otherwise QEMU keeps running on the deleted old disk
  lifecycle {
    replace_triggered_by = [
      libvirt_volume.system,
      libvirt_volume.cloudinit,
    ]
  }
}
