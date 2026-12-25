resource "random_password" "temp_password" {
  for_each = var.managed_users

  length           = 20
  min_upper        = 10
  min_lower        = 5
  min_numeric      = 3
  min_special      = 2
  override_special = "!@#%^*-_=+"
}

resource "azuread_user" "cross_cloud_managed" {
  for_each = var.managed_users

  user_principal_name   = "${each.key}@${var.entra_domain}"
  display_name          = "${each.value.given_name} ${each.value.surname}"
  given_name            = each.value.given_name
  surname               = each.value.surname
  mail_nickname         = each.key
  job_title             = each.value.job_title
  usage_location        = "US"
  password              = random_password.temp_password[each.key].result
  force_password_change = true
  mail                  = "${each.key}@${var.entra_domain}"
}

resource "azuread_group_member" "cross_cloud_group_membership" {
  for_each = var.managed_users

  group_object_id  = data.azuread_group.balerica_readonly.object_id
  member_object_id = azuread_user.cross_cloud_managed[each.key].object_id
}


data "azuread_group" "balerica_readonly" {
  display_name = var.balerica_readonly_group_name
}