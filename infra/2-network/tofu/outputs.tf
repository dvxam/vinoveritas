output "ovs_nat_ip" {
  description = "Temporary address of OVS on the nat network (mise run ssh ovs)"
  value       = local.ovs_nat_ip
}
