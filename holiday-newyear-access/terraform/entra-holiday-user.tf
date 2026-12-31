resource "random_password" "temp_password" {
  for_each = var.new_year_user

  length           = 20
  min_upper        = 10
  min_lower        = 5
  min_numeric      = 3
  min_special      = 2
  override_special = "!@#%^*-_=+"
}

resource "azuread_user" "new_year_user" {
  for_each = var.new_year_user

  user_principal_name   = "${each.key}@${var.entra_domain}"
  display_name          = "${var.new_year_user[each.key].given_name} ${var.new_year_user[each.key].surname}"
  given_name            = var.new_year_user[each.key].given_name
  surname               = var.new_year_user[each.key].surname
  mail_nickname         = each.key
  job_title             = var.new_year_user[each.key].job_title
  usage_location        = "US"
  password              = random_password.temp_password[each.key].result
  force_password_change = true
  mail                  = "${each.key}@${var.entra_domain}"
}

resource "azuread_conditional_access_policy" "new_year_policy" {
  display_name = "New Year Conditional Access Policy"
  state        = "enabled"

  conditions {
    client_app_types = ["all"]


    applications {
      included_applications = ["All"]
    }

    users {
      included_users = [azuread_user.new_year_user["newyear"].object_id]
    }
  }

  grant_controls {
    operator          = "OR"
    built_in_controls = ["mfa"]
  }
}
