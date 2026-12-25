#
# AWS
#
variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "tag_project" {
  description = "Gate 08 authorization tag. Gate 09 policy is scoped to this value."
  type        = string
  default     = "BalericaBank"
}

variable "tag_environment" {
  type    = string
  default = "SEIR"
}

variable "tag_application" {
  type    = string
  default = "BalericaLegacyBank"
}

variable "vpc_cidr" {
  type    = string
  default = "10.30.0.0/16"
}

variable "private_subnets" {
  description = "Two private subnets in different AZs (Managed AD requires two). Avoid us-east-1e (use1-az3)."
  type = map(object({
    cidr = string
    az   = string
  }))
  default = {
    a = { cidr = "10.30.10.0/24", az = "us-east-1a" }
    b = { cidr = "10.30.20.0/24", az = "us-east-1b" }
  }
}

variable "directory_name" {
  type    = string
  default = "corp.balericabank.com"
}

variable "directory_short_name" {
  type    = string
  default = "BALBANK"
}

variable "directory_admin_password" {
  description = "Managed AD 'Admin' password. Supply via TF_VAR_directory_admin_password; never commit it. Note: it is stored in Terraform state."
  type        = string
  sensitive   = true
}

variable "app_instance_name" {
  type    = string
  default = "BALBANK-APP01"
}

variable "app_instance_type" {
  type    = string
  default = "t3.medium"
}

variable "control_instance_name" {
  type    = string
  default = "NOT-BALERICA-TEST01"
}

#
# IAM Identity Center
#
variable "permission_set_name" {
  type    = string
  default = "BalericaBank-Operator"
}

variable "permission_set_session_duration" {
  type    = string
  default = "PT1H"
}

variable "enable_account_assignment" {
  description = <<-EOT
    Stage 2 switch. The AWS_Balerica_Operators group only exists in the IAM Identity Center
    identity store after SCIM has provisioned it from Entra, so the account assignment
    must be created in a second apply (see scripts/balerica.py bootstrap).
  EOT
  type        = bool
  default     = false
}

#
# Microsoft Entra ID
#
variable "entra_tenant_id" {
  type = string
}

variable "aws_app_service_principal_object_id" {
  description = "Object ID of the 'AWS IAM Identity Center' enterprise app service principal (created manually from the gallery in Gate 04)."
  type        = string
}

variable "aws_app_role_id" {
  description = "App role used for assignments. The gallery app's 'User' role."
  type        = string
  default     = "8774f594-1d59-4279-b9d9-59ef09a23530"
}

variable "entra_groups" {
  description = <<-EOT
    Gate 07 access groups:
      ReadOnly  - inspect Balerica resources, no operational rights (no permission set yet)
      Operators - approved operational actions (BalericaBank-Operator permission set)
      Admins    - future scoped Balerica admin, NOT AdministratorAccess (no permission set yet)
  EOT
  type        = set(string)
  default     = ["AWS_Balerica_ReadOnly", "AWS_Balerica_Operators", "AWS_Balerica_Admins"]
}

variable "operator_member_object_ids" {
  description = "Entra user object IDs that are DIRECT members of AWS_Balerica_Operators (nested groups are not provisioned). Empty list = revoked (Gate 12)."
  type        = list(string)
  default     = []
}

variable "lab_paused" {
  description = "true = stop BALBANK-APP01 and remove the VPC endpoints to save money. Managed AD keeps running (it cannot be stopped). Set by ../../../lab-power.sh."
  type        = bool
  default     = false
}
