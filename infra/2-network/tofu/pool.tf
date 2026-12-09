# Disks of the lab VMs, on the host. Base images are elsewhere (step 1, role images).
resource "libvirt_pool" "lab" {
  name = "lab"
  type = "dir"

  target = {
    path = "/var/lib/libvirt/images/lab"
  }

  create = {
    build     = true
    start     = true
    autostart = true
  }
}
