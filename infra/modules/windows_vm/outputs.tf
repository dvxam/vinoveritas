output "uuid" {
  description = "UUID of the domain"
  value       = libvirt_domain.vm.uuid
}

output "name" {
  description = "Name of the domain in libvirt"
  value       = libvirt_domain.vm.name
}
