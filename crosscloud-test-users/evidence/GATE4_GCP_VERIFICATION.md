# Gate 4 (GCP): Post-Apply Verification

| Field | Value |
|---|---|
| Date | 2026-12-25 |
| Apply | Student ran `terraform apply gcp.tfplan`: 4 added, 0 changed, 0 destroyed |
| Claude role | QoS only: read-only verification (gcloud, Graph, Terraform state/plan) |
| Test user | barret@pawkingdomai.com (member of Entra `AWS_Balerica_ReadOnly`, 975bffe6-…) |

## Results

| # | Check | Evidence | Result |
|---|---|---|---|
| 1 | 4 new resources in state | `azuread_application`, `azuread_service_principal`, `google_iam_workforce_pool_provider`, `google_project_iam_member` (22 total) | ✅ |
| 2 | No drift | `terraform plan`: "No changes" | ✅ |
| 3 | Provider live | `willocks/providers/entra-oidc` ACTIVE; issuer `https://login.microsoftonline.com/737f0ed3-…/v2.0`; clientId 5ab7541f-…; ID_TOKEN + ONLY_ID_TOKEN_CLAIMS; mapping `google.subject=assertion.preferred_username`, `google.groups=assertion.groups` | ✅ |
| 4 | Entra app config | "GCP Entra Registration": `AzureADMyOrg`, groupMembershipClaims `SecurityGroup`, ID token issuance on, redirect `https://auth.cloud.google/signin-callback/locations/global/workforcePools/willocks/providers/entra-oidc` | ✅ |
| 5 | Project IAM | `roles/browser` → `principalSet://…/willocks/group/975bffe6-…`; existing `roles/owner` bindings (user + terraform-service SA) unchanged | ✅ |
| 6 | Entra issued token to GCP | Entra sign-in log, app 5ab7541f-…: barret **65001** (consent required) 19:49:17Z → **0** success 19:49:28Z | ✅ |
| 7 | User consent | oauth2PermissionGrant `openid email profile`, consentType Principal, principal = barret | ✅ |
| 8 | Lands in federated console, sees project | Student observed: barret on `console.cloud.google`, project `theowaf-class7-5-kevinwillocks` selectable (screenshot) | ✅ |
| 9 | Least privilege (negative test) | Student observed: Compute Engine and Cloud Storage show "no permission" (screenshot) | ✅ |
| 10 | GCP-side audit record of federated principal | Cloud Audit Logs (project + org), policy-denied and all logs, principalSubject `*willocks*` since 19:40Z: **no entries** | ⚠️ not captured |

## Findings

| # | Severity | Finding |
|---|---|---|
| F1 | ⚠️ evidence gap | No GCP audit entry for barret. Expected: the console pre-checks permissions (`testIamPermissions`) and renders "no permission" without making the denied call, so no policy-denied log; project reads by a Browser-only user are Data Access logs, which are off by default. GCP-side proof therefore rests on student screenshots (#8, #9) plus Entra success (#6). Optional: enable Data Access audit logs for `sts.googleapis.com` at the org and repeat one sign-in to capture `principal://…/willocks/subject/barret@pawkingdomai.com`. |
| F2 | info | First sign-in required user consent (65001). Tenant allows user consent for low-risk scopes. Admin consent (or a delegated-permission grant in Terraform) would remove the prompt for all users. |
| F3 | info | Group `AWS_Balerica_ReadOnly` now grants AWS ViewOnly **and** GCP Browser (shared cross-cloud group). |
| F4 | info | `gcp.tfplan` still present at check time; delete. |
| F5 | info | Only barret tested on GCP; the other 4 share the same group, so the same path applies. |

## Cleanup (when graded)

`terraform destroy` in `entra-user-setup/` removes all 22 resources (GCP provider + binding, Entra app/SP, users, memberships, AWS permission set/assignment). The workforce pool `willocks` is not managed by this config and remains.

## Verdict

**GCP portion: PASS** (9/9 functional checks; GCP-side audit record not captured, see F1).
**Homework overall:** 5 Entra test users created by student-written Terraform; all 5 signed in to AWS (ViewOnly) via Identity Center; GCP federated sign-in proven for barret with Browser-only access.
