output "dc01_ip" {
  description = "Address of DC01 in the SERVEURS zone (VLAN 20)"
  value       = local.dc01_ip
}

output "console" {
  description = "Where to watch the unattended Windows Server 2022 setup: Cockpit (mise run cockpit)"
  value       = "Cockpit, Machines page, ${module.dc01.name}, Console"
}
