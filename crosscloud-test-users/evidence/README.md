# evidence/

Proof for the HW *"using terraform, deploy 5 cross cloud test users"* (SEIR-1, 2026-12-25).

**Who did what:** the student wrote and applied all Terraform in `../entra-user-setup/`.
Claude only did environment setup, QoS checks, plan reviews and read-only post-apply
verification. The reports below are Claude's. The screenshots are the student's.

## Reports (read in this order)

| File | Gate | What it covers |
|---|---|---|
| `GATE2_QOS_PLAN_REVIEW.md` | 2 (AWS) | Review of the 18-resource plan: 5 Entra users + passwords + group membership, Identity Center permission set (ViewOnlyAccess), account assignment. Findings F1–F5, incl. F5 = precheck touched the lock file (fixed). |
| `GATE4_AWS_VERIFICATION.md` | 4 (AWS) | 14 checks after apply: state/drift, Entra users, SCIM sync to Identity Center, permission set, IAM role, **5/5 user sign-ins** (Entra log + CloudTrail). |
| `GATE2_GCP_PLAN_REVIEW.md` | 2 (GCP) | Review of the 4-resource plan: Entra app registration + SP, Workforce Identity pool provider `entra-oidc`, project IAM `roles/browser` for the Entra group. |
| `GATE4_GCP_VERIFICATION.md` | 4 (GCP) | 10 checks: provider ACTIVE, IAM binding, Entra app config, barret's federated sign-in. #10 ⚠️ no GCP audit entry (Data Access logs are off by default; explained in F1). |

Gates 0/1/3 (env setup, writing the TF, applying) have no separate report: Gate 0 was
Claude's environment prep, and 1 and 3 were the student's work, shown in git history and the screenshots.

## Screenshots (`screenshots/`)

The timestamped ones were matched to the sign-in logs by time (screenshot clock = UTC-6).
**Inferred, not confirmed.** Rename them if a mapping is wrong.

| File | Likely shows | Matches |
|---|---|---|
| `aws-tfplan.png` | `terraform plan` output (18 to add) | Gate 2 AWS |
| `aws-apply-sucessful.png` | `terraform apply` complete | Gate 4 AWS #1 |
| `…12.47.27 PM.png` | cloud signs in to the AWS access portal | Entra success 18:46:57Z |
| `…12.51.24 PM.png` | barret, AWS portal | 18:51:12Z |
| `…12.54.24 PM.png` | red, AWS portal | 18:54:14Z |
| `…12.57.19 PM.png` | tifa, AWS portal | 18:57:09Z |
| `…12.59.38 PM.png` | yuffie, AWS portal | 18:59:26Z |
| `…1.00.47 PM.png` | follow-up from the yuffie session (unclear) | ~19:00Z |
| `…1.48.04 PM.png` / `…1.51.34 PM.png` / `…1.53.39 PM.png` | barret in GCP: federated console, project picker, compute/storage denied | Entra success 19:49:28Z; Gate 4 GCP #8–#9 |

## Key URLs / IDs (for the demo)

- AWS access portal: `https://d-9066667d3b.awsapps.com/start`
- GCP federated sign-in: `https://auth.cloud.google/signin/locations/global/workforcePools/willocks/providers/entra-oidc?continueUrl=https://console.cloud.google/`
- Entra group used on both clouds: `AWS_Balerica_ReadOnly` (975bffe6-be44-4cb4-846c-50bc8c3d03fb)

## Never put in this folder

Passwords, `terraform output` JSON, `*.tfstate` or `*.tfplan`. They all contain the users'
temp passwords in plain form. Crop screenshots that show them.
