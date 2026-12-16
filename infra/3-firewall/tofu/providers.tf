# libvirt of the host VM, through IAP: the provider runs infra/bin/lab-ssh as its ssh command
provider "libvirt" {
  uri = "qemu+sshcmd://${var.host_name}/system?command=${urlencode(abspath("${path.root}/../../bin/lab-ssh"))}"
}
