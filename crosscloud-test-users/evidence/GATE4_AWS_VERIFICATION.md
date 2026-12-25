# Gate 4: Post-Apply Verification (AWS portion)

| Field | Value |
|---|---|
| Date | 2026-12-25 |
| Apply | Student ran `terraform apply aws.tfplan` at ~18:01Z: 18 added, 0 changed, 0 destroyed |
| Claude role | QoS only: read-only verification + one on-demand SCIM sync (Entra `provisionOnDemand`) to avoid waiting for the 40-min cycle |
| Plan file | Deleted after apply ✅ (held plaintext passwords) |

## Results

| # | Check | Evidence | Result |
|---|---|---|---|
| 1 | State has 18 managed resources | `terraform state list`: 5 random_password, 5 azuread_user, 5 azuread_group_member, permission set, policy attachment, account assignment | ✅ |
| 2 | No drift | `terraform plan -detailed-exitcode`: "No changes", exit 0 | ✅ |
| 3 | 5 Entra users exist, enabled, created 18:01:15Z | Graph: cloud/tifa/barret/red/yuffie @pawkingdomai.com, givenName/surname/mail/jobTitle/usageLocation=US all set | ✅ |
| 4 | Users in Entra `AWS_Balerica_ReadOnly` (975bffe6-…) | Graph `/groups/{id}/members` = exactly the 5 users | ✅ |
| 5 | SCIM provisioning to AWS | `provisionOnDemand` (rule 03f7d90d-…) at 18:03:53Z: 5× User **Create** Success, 5× Group membership **Update** Success, 0 errors | ✅ |
| 6 | 5 users in Identity Center (d-9066667d3b) | `identitystore list-users`: UserName, GivenName, FamilyName, Email all match Entra | ✅ |
| 7 | IdC group `AWS_Balerica_ReadOnly` (f418c488-…) membership | `list-group-memberships` = exactly the 5 users | ✅ |
| 8 | Permission set | `CrossCloud-TestUser-ViewOnly` (ps-daaf44a7cf466706), session `PT1H` | ✅ |
| 9 | Least-privilege policy | Only `arn:aws:iam::aws:policy/job-function/ViewOnlyAccess` attached; no inline policy | ✅ |
| 10 | Tags | Project=CrossCloudTestUsers, Environment=SEIR, Application=CrossCloudTestUsers | ✅ |
| 11 | Account assignment | GROUP f418c488-… → account 461593447802; provisioning SUCCEEDED 18:01:15Z | ✅ |
| 12 | Role landed in account | IAM `AWSReservedSSO_CrossCloud-TestUser-ViewOnly_d90cb4fc04bc4651` created 18:01:21Z | ✅ |
| 13 | Blast radius | `BalericaBank-Operator` still assigned only to Operators group (74f864f8-…); permission set provisioned only to 461593447802 | ✅ |
| 14 | Interactive sign-in: all 5 test users reach the AWS access portal | Entra sign-in log (app "AWS IAM Identity Center"), per user: **50055** password expired (forced change) → **50140** "stay signed in" prompt → **0** success. Success: cloud 18:46:57Z, barret 18:51:12Z, red 18:54:14Z, tifa 18:57:09Z, yuffie 18:59:26Z. Matching CloudTrail `sso.amazonaws.com` Authenticate + ListApplications for each (yuffie 18:59:28Z). Entra lastPasswordChangeDateTime set for all 5 (18:46–18:59Z). Barret had one 50126 (wrong password) at 18:49:20Z before succeeding. | ✅ 5/5 |

## Findings

| # | Severity | Finding |
|---|---|---|
| F1 | info | First SCIM cycle after apply would have been ~18:20Z (last ran 17:42Z). On-demand provisioning used instead; the regular cycle will see the users as already in sync. |
| F2 | info | Group `AWS_Balerica_ReadOnly` previously had **no** permission set; this deployment gives the whole group ViewOnly on the account. Any future member of that group inherits it. |
| F3 | info (QoS process) | zsh treats `GID` as a readonly builtin; QoS scripts use `GRP`. |

## Cleanup (when the homework is graded)

`terraform destroy` in `entra-user-setup/` removes all 18 resources. Entra user deletion is soft-delete (30-day recycle bin); SCIM then disables/removes the AWS users on its next cycle. The `AWSReservedSSO_CrossCloud-TestUser-ViewOnly_*` role is removed when the assignment is deleted.

## Verdict

**AWS portion: PASS (13/13 automated checks + interactive portal sign-in for 5 of 5 users).** Next: GCP portion (workforce pool `willocks` provider + Entra app + IAM binding).
