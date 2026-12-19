output "vm_public_ip" {
  description = "Ephemeral; changes on every stop/start."
  value       = google_compute_instance.vm.network_interface[0].access_config[0].nat_ip
}

output "hosts_entry" {
  description = "Add to /etc/hosts for seir-crosscloud-01-entra.rdp."
  value       = "${google_compute_instance.vm.network_interface[0].access_config[0].nat_ip}  ${var.vm_name}"
}

output "reset_password_command" {
  description = "Run in your own terminal; the password is shown once and never stored."
  value       = "gcloud compute reset-windows-password ${var.vm_name} --zone ${var.gcp_zone} --project ${var.gcp_project} --user seir-local-admin"
}

output "onboarding_log" {
  value = "On the VM: C:\\ProgramData\\seir-arc-onboard.log"
}

output "arc_machine_id" {
  value = var.enable_arc_config ? data.azurerm_arc_machine.vm[0].id : "stage 2 not enabled"
}

output "managed_user_upns" {
  value = { for k, u in azuread_user.managed : k => u.user_principal_name }
}

output "managed_user_initial_passwords" {
  description = "First sign-in only (force change). Read with: terraform output -json managed_user_initial_passwords"
  value       = { for k, p in random_password.user : k => p.result }
  sensitive   = true
}

output "agent_client_ids" {
  description = "Agent app (client) IDs, for attaching a federated credential at runtime."
  value       = { for k, a in azuread_application.agent : k => a.client_id }
}
