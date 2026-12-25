# Gates 4 and 6 — Entra users are created and passworded by hand; Terraform only manages the
# login group and its membership.

data "azuread_user" "members" {
  for_each = toset(var.arc_login_member_upns)

  user_principal_name = each.value
}

resource "azuread_group" "arc_login" {
  display_name     = var.arc_login_group_name
  description      = "Users authorized for standard login to SEIR Azure Arc servers"
  security_enabled = true
  mail_enabled     = false

  # AU membership is managed by azuread_administrative_unit_member in agents.tf.
  lifecycle {
    ignore_changes = [administrative_unit_ids]
  }
}

resource "azuread_group" "arc_login" {
  display_name     = var.arc_login_group_name
  description      = "Users authorized for standard login to SEIR Azure Arc servers"
  security_enabled = true
  mail_enabled     = false

  # AU membership is managed by azuread_administrative_unit_member in agents.tf.
  lifecycle {
    ignore_changes = [administrative_unit_ids]
  }
}


resource "azuread_group_member" "arc_login" {
  for_each = data.azuread_user.members

  group_object_id  = azuread_group.arc_login.object_id
  member_object_id = each.value.object_id
}
