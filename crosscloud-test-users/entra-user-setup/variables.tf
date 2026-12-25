variable "managed_users" {
  description = "Users Terraform creates in Entra and adds to the Cross Cloud login group, keyed by UPN prefix."
  type = map(object({
    given_name   = string
    surname      = string
    job_title    = optional(string)
    extra_groups = optional(list(string), [])
  }))
  default = {}
}

variable "entra_domain" {
  description = "Verified domain for new user UPNs."
  type        = string
  default     = "pawkingdomai.com"
}

variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "tag_project" {
  type    = string
  default = "CrossCloudTestUsers"
}

variable "tag_environment" {
  type    = string
  default = "SEIR"
}

variable "tag_application" {
  type    = string
  default = "CrossCloudTestUsers"
}

variable "entra_tenant_id" {
  type = string
}

variable "balerica_readonly_group_name" {
  type    = string
  default = "AWS_Balerica_ReadOnly"
}

variable "gcp_workforce_pool_id" {
  type    = string
  default = "willocks"
}

variable "gcp_project_id" { 
  type    = string
  default = "theowaf-class7-5-kevinwillocks"
}