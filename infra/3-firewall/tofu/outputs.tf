output "admin_ip" {
  description = "Address of FW01 in the ADMIN zone, the only one where SSH listens (mise run firewall:ssh)"
  value       = "10.50.10.1"
}
