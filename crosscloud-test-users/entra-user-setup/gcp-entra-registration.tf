resource "azuread_application" "gcp_entra_registration" {
  display_name     = "GCP Entra Registration"
  sign_in_audience = "AzureADMyOrg"
  web {
    redirect_uris = ["https://auth.cloud.google/signin-callback/locations/global/workforcePools/${var.gcp_workforce_pool_id}/providers/entra-oidc"]
    implicit_grant {
      id_token_issuance_enabled = true
    }
  }
  group_membership_claims = ["SecurityGroup"]
}

resource "azuread_service_principal" "gcp_entra_registration_sp" {
  client_id = azuread_application.gcp_entra_registration.client_id
}

resource "google_iam_workforce_pool_provider" "gcp_entra_registration_provider" {
  workforce_pool_id = var.gcp_workforce_pool_id
  provider_id       = "entra-oidc"
  location          = "global"

  attribute_mapping = {
    "google.subject" = "assertion.preferred_username"
    "google.groups"  = "assertion.groups"
  }
  oidc {
    issuer_uri = "https://login.microsoftonline.com/${var.entra_tenant_id}/v2.0"
    client_id  = azuread_application.gcp_entra_registration.client_id
    web_sso_config {
      response_type             = "ID_TOKEN"
      assertion_claims_behavior = "ONLY_ID_TOKEN_CLAIMS"
    }
  }
}

resource "google_project_iam_member" "gcp_entra_registration_member" {
  project = var.gcp_project_id
  role    = "roles/browser"
  member  = "principalSet://iam.googleapis.com/locations/global/workforcePools/${var.gcp_workforce_pool_id}/group/${data.azuread_group.balerica_readonly.object_id}"
}
