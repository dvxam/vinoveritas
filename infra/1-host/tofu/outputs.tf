output "ssh_command" {
  description = "SSH to the host VM through IAP"
  value       = "gcloud compute ssh ${var.ssh_user}@${google_compute_instance.host.name} --project ${var.project_id} --zone ${var.zone} --tunnel-through-iap"
}

output "ssh_config" {
  description = "Block for ~/.ssh/config: plain ssh (and later libvirt, Ansible) to the host VM through IAP"
  value       = <<-EOT
    Host ${google_compute_instance.host.name}
      User ${var.ssh_user}
      StrictHostKeyChecking accept-new
      ProxyCommand gcloud compute start-iap-tunnel ${google_compute_instance.host.name} 22 --listen-on-stdin --project=${var.project_id} --zone=${var.zone} --verbosity=warning
  EOT
}

output "kvm_check_command" {
  description = "Checks that KVM is usable inside the VM (nested virtualization)"
  value       = "ssh ${google_compute_instance.host.name} 'grep -cw vmx /proc/cpuinfo; ls -l /dev/kvm'"
}
