output "ssh_command" {
  description = "SSH to the host VM through Tailscale (MagicDNS name)"
  value       = "ssh ${var.ssh_user}@${var.host_name}"
}

output "ssh_iap_command" {
  description = "Fallback SSH through IAP, when Tailscale does not work"
  value       = "gcloud compute ssh ${var.ssh_user}@${google_compute_instance.host.name} --project ${var.project_id} --zone ${var.zone} --tunnel-through-iap"
}

output "kvm_check_command" {
  description = "Checks that KVM is usable inside the VM (nested virtualization)"
  value       = "ssh ${var.ssh_user}@${var.host_name} 'grep -cw vmx /proc/cpuinfo; ls -l /dev/kvm'"
}

output "startup_log_command" {
  description = "Startup script log (Tailscale install), through IAP"
  value       = "gcloud compute ssh ${var.ssh_user}@${google_compute_instance.host.name} --project ${var.project_id} --zone ${var.zone} --tunnel-through-iap --command 'sudo journalctl -u google-startup-scripts --no-pager'"
}
