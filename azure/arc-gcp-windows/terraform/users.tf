# HW / BAM 1 — Entra users created end to end by Terraform (unlike Chewbacca, made by hand in Gate 4).
# Each user gets a random first-sign-in password and must change it and register MFA on first login.

resource "random_password" "user" {
  for_each = var.managed_users

  length           = 20
  min_upper        = 2
  min_lower        = 2
  min_numeric      = 2
  min_special      = 2
  override_special = "!@#%^*-_=+"
}

resource "azuread_user" "managed" {
  for_each = var.managed_users

  user_principal_name   = "${each.key}@${var.entra_domain}"
  display_name          = "${each.value.given_name} ${each.value.surname}"
  given_name            = each.value.given_name
  surname               = each.value.surname
  mail_nickname         = each.key
  job_title             = each.value.job_title
  usage_location        = "US"
  password              = random_password.user[each.key].result
  force_password_change = true
}

# Access still comes from the group (Gate 6 pattern), never a direct role assignment.
resource "azuread_group_member" "managed" {
  for_each = var.managed_users

  group_object_id  = azuread_group.arc_login.object_id
  member_object_id = azuread_user.managed[each.key].object_id
}

# Other existing groups (e.g. the AWS SSO groups from the Balerica lab), looked up by name.
locals {
  managed_user_extra_groups = merge([
    for user, cfg in var.managed_users : {
      for group in cfg.extra_groups : "${user}/${group}" => { user = user, group = group }
    }
  ]...)
}

data "azuread_group" "extra" {
  for_each = toset([for m in local.managed_user_extra_groups : m.group])

  display_name     = each.value
  security_enabled = true
}

resource "azuread_group_member" "managed_extra" {
  for_each = local.managed_user_extra_groups

  group_object_id  = data.azuread_group.extra[each.value.group].object_id
  member_object_id = azuread_user.managed[each.value.user].object_id
}
