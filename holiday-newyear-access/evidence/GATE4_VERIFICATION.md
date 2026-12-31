# Gate 4: Post-Apply Verification (Holiday New Year access HW)

| Field | Value |
|---|---|
| Date | 2026-12-31 (UTC) / 2026-12-30 local |
| Apply | Student ran `terraform apply newyear.tfplan`: 14 added. User created 01:59:26Z, CA policy 01:59:49Z |
| Claude role | Read-only verification |

## Infrastructure (verified by Claude)

| # | Check | Evidence | Result |
|---|---|---|---|
| 1 | State = plan, no drift | `terraform state list` = 14 resources; `terraform plan` → "No changes" | ✅ |
| 2 | Holiday user exists | Graph: `newyear@pawkingdomai.com` "New Year", accountEnabled true, mail set, usageLocation US, jobTitle Party Coordinator, objectId b6a1da17-80a3-4bbb-a11c-ccf2141fa991 | ✅ |
| 3 | Holiday asset running | `new-year-vm`: VM running, Standard_D2as_v4, ubuntu-24_04-lts, provisioning Succeeded, public IP 20.42.99.94 | ✅ |
| 4 | **Resource added to Entra ID** | VM system-assigned identity → Entra service principal `new-year-vm`, type **ManagedIdentity**, id a95b9f85-2bba-4831-9a59-98a73f109db6, alternativeName = the VM's ARM ID | ✅ |
| 5 | Entra sign-in enabled on the VM | Extension `Microsoft.Azure.ActiveDirectory/AADSSHLoginForLinux` 1.0: Succeeded | ✅ |
| 6 | **User has access** | Role assignment at VM scope: *Virtual Machine User Login* → newyear@pawkingdomai.com (User) | ✅ |
| 7 | **MFA policy** | CA "New Year Conditional Access Policy": enabled, includeUsers = [b6a1da17-…] only, apps All, grant mfa | ✅ |
| 8 | Existing CA policies untouched | "SEIR - Require MFA for Arc server users" (2026-12-19) and "…admin roles" (2026-12-19) unchanged | ✅ |
| 9 | Network exposure | NSG `new-year-security-group` on NIC; only rule allow-ssh TCP 22 from 107.140.98.215; `nc -z 20.42.99.94 22` from the Mac succeeded | ✅ |

## Sign-in (pending: student test)

| # | Check | Evidence | Result |
|---|---|---|---|
| 10 | First sign-in: password change + MFA registration | _pending_ | ⏳ |
| 11 | MFA satisfied on sign-in (Entra sign-in log) | _pending_ | ⏳ |
| 12 | `az ssh vm` lands in a shell as the Entra user | _pending_ | ⏳ |
