output "portail01_ip" {
  description = "Address of PORTAIL01 in the DMZ (mise run ssh portail01)"
  value       = local.portail01_ip
}

output "nextcloud01_ip" {
  description = "Address of NEXTCLOUD01 in the DMZ (mise run ssh nextcloud01)"
  value       = local.nextcloud01_ip
}
