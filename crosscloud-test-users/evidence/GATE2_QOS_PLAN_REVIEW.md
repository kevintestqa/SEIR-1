# Gate 2: QoS Precheck + Plan Review (AWS portion)

| Field | Value |
|---|---|
| Date | 2026-12-25 |
| Scope | `entra-user-setup/`: 5 Entra test users, AWS Identity Center access via `AWS_Balerica_ReadOnly` |
| Author of Terraform | Student (all `.tf` / `.tfvars`) |
| Claude role | QoS only: static checks, live lookups (read-only), plan review. No `.tf` edits. |
| Plan file | `entra-user-setup/aws.tfplan` (re-planned 11:55:30 after F1 fix; no `.tf`/`.tfvars` changed after it was made) |

## Environment

| Item | Value |
|---|---|
| Terraform | 1.17.3 |
| Providers (lock) | aws 6.75.0, azuread 3.10.0, google 7.46.2, random 3.9.1 |
| AWS | account 461593447802, us-east-1, Identity Center `ssoins-7223e73cd6c754d8` |
| Entra | tenant 737f0ed3-…, domain `pawkingdomai.com` (verified) |

## Static checks (`qos/precheck.sh`)

| Check | Result |
|---|---|
| terraform fmt | ✅ |
| terraform init | ✅ |
| terraform validate | ✅ (2 expected warnings: `gcp_project`, `azure_subscription_id` reserved for GCP part) |
| tflint (terraform/aws/azurerm/google rulesets) | ✅ |
| checkov | ✅ |
| hard-coded secrets scan | ✅ |

## Plan review: 18 to add, 0 to change, 0 to destroy

| Resource | Count | Verified |
|---|---|---|
| `random_password.temp_password` | 5 | ✅ length 20, values sensitive |
| `azuread_user.cross_cloud_managed` | 5 | ✅ UPN = mail = `<key>@pawkingdomai.com`, given/surname set (SCIM needs them), `force_password_change = true` |
| `azuread_group_member.cross_cloud_group_membership` | 5 | ✅ all into `975bffe6-…` = Entra `AWS_Balerica_ReadOnly` (assigned to AWS SCIM app) |
| `aws_ssoadmin_permission_set.cross_cloud_permission_set` | 1 | ✅ `CrossCloud-TestUser-ViewOnly`, `PT1H` session |
| `aws_ssoadmin_managed_policy_attachment` | 1 | ✅ `job-function/ViewOnlyAccess` (AWS-managed, least privilege, no inline) |
| `aws_ssoadmin_account_assignment` | 1 | ✅ GROUP `f418c488-…` (IdC `AWS_Balerica_ReadOnly`) → account 461593447802; `depends_on` the attachment |
| Output `managed_users` | 1 | ✅ `sensitive = true` |

Pre-flight (live, read-only): all 5 UPNs unused in Entra and AWS Identity Center. Both group lookups resolve (targeted plan, no state written). Nothing existing (Operators, Admins, Arc group, Chewbacca, Link) is touched.

## Findings

| # | Severity | Finding |
|---|---|---|
| F1 | ✅ fixed | Permission set named `CrossCloud-TestUser-ViewOnly` but attaches `ReadOnlyAccess` (which can read data: S3 objects, DynamoDB items, SSM params). Name and policy should agree. **Fixed:** student switched to `ViewOnlyAccess` and re-planned (11:55:30). |
| F2 | ⚠️ | Provider `default_tags` stamp `Project=BalericaBank / Environment=SEIR / Application=BalericaLegacyBank` on the permission set. Gate 09 ABAC policies key on `Project=BalericaBank`; harmless here (permission sets aren't ABAC targets) but mislabels the resource. |
| F3 | info | `aws.tfplan` holds the generated passwords in plaintext. Git-ignored (`*.tfplan`); delete after apply. |
| F4 | ✅ fixed | `variables.tf` descriptions updated to the cross-cloud group. |
| F5 | info (QoS process) | An earlier `precheck.sh` run did `terraform init` inside the student folder and wrote google 4.85.0 into the lock file. Fixed: precheck now runs on a throwaway copy. Student's `init -upgrade` replaced it with 7.46.2. |

## Verdict

**GO for apply** of `aws.tfplan` (18 add / 0 change / 0 destroy). Open: F2 (Balerica default tags, cosmetic), F3 (delete plan file after apply).
