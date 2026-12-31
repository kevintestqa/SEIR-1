variable "new_year_user" {
  description = "Holiday users to be created in Entra ID."
  type = map(object({
    given_name = string
    surname    = string
    job_title  = optional(string)
  }))
  default = {}
}

variable "entra_domain" {
  description = "Verified domain for new user UPNs."
  type        = string
  default     = "pawkingdomai.com"
}

variable "mac_ip_address" {
  description = "IP address of the Mac machine."
  type        = string
}

variable "entra_tenant_id" {
  description = "Tenant ID of the Entra ID instance."
  type        = string
}

variable "azure_subscription_id" {
  description = "Subscription ID of the Azure account."
  type        = string
}