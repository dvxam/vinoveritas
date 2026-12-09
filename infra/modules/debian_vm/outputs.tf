output "uuid" {
  description = "UUID of the domain"
  value       = libvirt_domain.vm.uuid
}
