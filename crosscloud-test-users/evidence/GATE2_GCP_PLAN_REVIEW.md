# Gate 2 (GCP): QoS Precheck + Plan Review

| Field | Value |
|---|---|
| Date | 2026-12-25 |
| Scope | `entra-user-setup/gcp-entra-registration.tf`: Entra OIDC app → GCP workforce pool `willocks` provider → project role for the test-user group |
| Author of Terraform | Student |
| Claude role | QoS only: static checks, schema/live lookups (read-only), plan review |
| Plan file | `entra-user-setup/gcp.tfplan` (13:46:14; no `.tf`/`.tfvars` changed after it) |

## Static checks (`qos/precheck.sh`)

| Check | Result |
|---|---|
| fmt | ⚠️ `variables.tf` trailing whitespace (cosmetic) |
| init / validate / tflint / checkov / secrets | ✅ |

checkov CKV_GCP_117 (basic roles at project level) failed on an earlier draft using `roles/viewer`; the student replaced it with predefined `roles/browser`, so it passes now.

## Plan review: 4 to add, 0 to change, 0 to destroy (18 existing resources no-op)

| Resource | Verified |
|---|---|
| `azuread_application.gcp_entra_registration` | ✅ `AzureADMyOrg` (single tenant), `group_membership_claims = ["SecurityGroup"]`, ID token issuance on, redirect `https://auth.cloud.google/signin-callback/locations/global/workforcePools/willocks/providers/entra-oidc` |
| `azuread_service_principal.gcp_entra_registration_sp` | ✅ |
| `google_iam_workforce_pool_provider.gcp_entra_registration_provider` | ✅ `entra-oidc` in existing pool `willocks` (pool not recreated), issuer `https://login.microsoftonline.com/737f0ed3-…/v2.0`, `ID_TOKEN` + `ONLY_ID_TOKEN_CLAIMS` (no client secret), mapping `google.subject = assertion.preferred_username`, `google.groups = assertion.groups` |
| `google_project_iam_member.gcp_entra_registration_member` | ✅ non-authoritative `_member` (owner binding untouched), `roles/browser` on `theowaf-class7-5-kevinwillocks`, member `principalSet://…/willocks/group/975bffe6-…` |

## Issues found and fixed during review

| # | Issue | Resolution |
|---|---|---|
| 1 | `attribute_mapping` written as a block, then with unquoted/invalid keys and a principal URL as value | Map with quoted keys and `assertion.*` values |
| 2 | `web_sso_config` outside `oidc` | Nested inside `oidc` |
| 3 | `provider_id` started with reserved `gcp-` | `entra-oidc` |
| 4 | Invalid `redirect_uri` arg in `web_sso_config` | Removed; redirect set on Entra app |
| 5 | `project = "willocks"` (pool name) | `var.gcp_project_id` |
| 6 | Non-existent role `roles/iam.workforceIdentityPoolMember` | `roles/viewer`, then `roles/browser` (least privilege) |
| 7 | Entra app missing redirect URI, ID-token issuance, groups claim | Added |
| 8 | `AzureADandPersonalMicrosoftAccount` (any tenant + personal accounts) | `AzureADMyOrg` |
| 9 | Member `…/willocks/*` (whole pool), then missing `/group/` segment | `…/willocks/group/<object_id>` via data source reference |

## Findings (open)

| # | Severity | Finding |
|---|---|---|
| F1 | info | Student reused Entra group `AWS_Balerica_ReadOnly` (option B) for GCP access. One group now grants AWS ViewOnly **and** GCP Browser; membership changes affect both clouds. |
| F2 | info | No explicit `provider "google"` block; relies on ADC quota project `theowaf-class7-5-kevinwillocks`. |
| F3 | info | tfvars key `gcp_project` doesn't match variable `gcp_project_id` (ignored; default used). |
| F4 | info | `entra-oidc` is hard-coded in both the redirect URI and `provider_id`; drift would cause AADSTS50011. |
| F5 | info | `gcp.tfplan` contains no secrets (no client secret), but delete after apply for hygiene. |

## Verdict

**GO for apply** of `gcp.tfplan`.
