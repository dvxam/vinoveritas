output "ssh_command" {
  description = "SSH to the host VM through IAP"
  value       = "gcloud compute ssh ${var.ssh_user}@${google_compute_instance.host.name} --project ${var.project_id} --zone ${var.zone} --tunnel-through-iap"
}
