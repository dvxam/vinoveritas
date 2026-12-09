output "console" {
  description = "Where to install pfSense: the VM's console in Cockpit (mise run cockpit)"
  value       = "Cockpit, Machines page, ${libvirt_domain.pfsense.name}, Console"
}
