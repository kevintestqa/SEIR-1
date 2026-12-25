#
# GCP (Gate 1)
#
variable "gcp_project" {
  type = string
}

variable "gcp_region" {
  type    = string
  default = "us-central1"
}

variable "gcp_zone" {
  type    = string
  default = "us-central1-a"
}

variable "vm_name" {
  description = "Used for the GCP VM, the Windows hostname and the Arc resource name."
  type        = string
  default     = "seir-crosscloud-01"
}

variable "machine_type" {
  type    = string
  default = "e2-standard-2"
}

variable "rdp_source_cidr" {
  description = "Your current public IP as /32. Update when your home IP changes."
  type        = string

  validation {
    condition     = endswith(var.rdp_source_cidr, "/32")
    error_message = "Restrict RDP to a single address (/32)."
  }
}

#
# Azure / Entra (Gates 2-7)
#
variable "azure_subscription_id" {
  type = string
}

variable "entra_tenant_id" {
  type = string
}

variable "resource_group_name" {
  type    = string
  default = "SEIR-ARC-RG"
}

variable "azure_location" {
  type    = string
  default = "eastus"
}

variable "onboarding_secret_hours" {
  description = "Lifetime of the onboarding service principal secret. It is passed to the VM in GCP metadata, so keep it short."
  type        = number
  default     = 24
}

variable "arc_login_group_name" {
  type    = string
  default = "SEIR_ARC_Users"
}

variable "arc_login_member_upns" {
  description = "Users who get Entra RDP via group membership (Gate 6). Direct members only."
  type        = list(string)
  default     = []
}

#
# Stages
#
variable "enable_arc_config" {
  description = "Stage 2: set true once the VM shows as Connected in Azure Arc."
  type        = bool
  default     = false
}

variable "grant_group_login" {
  description = "Gate 6 vs Gate 7: whether the group holds Virtual Machine User Login on the Arc machine."
  type        = bool
  default     = true
}

#
# Terraform-managed users (HW / BAM 1)
#
variable "entra_domain" {
  description = "Verified domain for new user UPNs."
  type        = string
  default     = "pawkingdomai.com"
}

variable "managed_users" {
  description = "Users Terraform creates in Entra and adds to the Arc login group, keyed by UPN prefix."
  type = map(object({
    given_name = string
    surname    = string
    job_title  = optional(string)
    # Existing Entra groups to join, by display name (e.g. AWS_Balerica_Operators for AWS SSO).
    extra_groups = optional(list(string), [])
  }))
  default = {}
}

variable "mfa_policy_state" {
  description = "Conditional Access state: enabled, disabled, or enabledForReportingButNotEnforced."
  type        = string
  default     = "enabled"

  validation {
    condition     = contains(["enabled", "disabled", "enabledForReportingButNotEnforced"], var.mfa_policy_state)
    error_message = "Must be enabled, disabled, or enabledForReportingButNotEnforced."
  }
}

variable "break_glass_user_object_ids" {
  description = "Emergency-access accounts excluded from the admin MFA policy. Keep these few and monitored."
  type        = list(string)
  default     = []
}

variable "lab_paused" {
  description = "true = stop the GCP VM to save money (the public IP changes on resume). Set by ../../../lab-power.sh."
  type        = bool
  default     = false
}
