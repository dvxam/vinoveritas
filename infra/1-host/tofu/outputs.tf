output "public_ip" {
  description = "Fixed public address of the host VM (future WireGuard endpoint)"
  value       = google_compute_address.host.address
}

output "ssh_command" {
  description = "SSH to the host VM through IAP"
  value       = "gcloud compute ssh ${var.ssh_user}@${google_compute_instance.host.name} --project ${var.project_id} --zone ${var.zone} --tunnel-through-iap"
}

output "kvm_check_command" {
  description = "Checks that KVM is usable inside the VM (nested virtualization)"
  value       = "gcloud compute ssh ${var.ssh_user}@${google_compute_instance.host.name} --project ${var.project_id} --zone ${var.zone} --tunnel-through-iap --command 'grep -cw vmx /proc/cpuinfo; ls -l /dev/kvm'"
}
