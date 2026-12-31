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

## Sign-in (student test, verified by Claude)

| # | Check | Evidence | Result |
|---|---|---|---|
| 10 | First sign-in: temp password changed + Authenticator registered | Student completed password change and "More information required" → Microsoft Authenticator registration (screenshots) | ✅ |
| 11 | MFA required and satisfied | Entra sign-in log 02:08:52Z, Microsoft Azure CLI → Azure Resource Manager, interactive, errorCode 0, **"MFA requirement satisfied by claim in the token"**; portal Conditional Access tab shows *New Year Conditional Access Policy* (student screenshots). Also 02:17:45Z Azure Portal, same detail | ✅ |
| 12 | SSH into the VM as the Entra user | `az ssh vm --ip 20.42.99.94` from 107.140.98.215. VM journal 02:24:33Z: `pam_aad: Login granted for newyear@pawkingdomai.com as a non-admin`; `aaduseradd: new user … home=/home/newyear`; `sshd: Accepted publickey … RSA-CERT … ID b6a1da17-…@737f0ed3-…` (Entra-issued short-lived cert); `last`: newyear@pawkingdomai.com pts/0 still logged in | ✅ |
| 13 | Least privilege on the VM | `pam_aad` "as a non-admin" (User Login, not Administrator Login → no sudo); uid 14391028 only in its own group | ✅ |

## Findings

| # | Severity | Finding |
|---|---|---|
| F1 | info | `az ssh vm -g … -n …` fails with AuthorizationFailed on `Microsoft.Network/networkInterfaces/read`: *Virtual Machine User Login* covers only the VM, so the CLI cannot look up the NIC/IP. Worked around with `az ssh vm --ip`. Optional: Reader on the RG for name-based connect. |
| F2 | info | Claude's CLI token lacks Policy.Read.All, so `appliedConditionalAccessPolicies` is empty via Graph; CA result evidence = portal screenshots. |
| F3 | info | Portal sign-in logs returned 401 while the browser was signed in as New Year (no directory role); viewed as Global Admin instead. Use separate browser profiles for admin vs test user. |
| F4 | info | "Azure Linux VM Sign-In" row not yet in the sign-in log at verification time (log latency); VM-side journal is the primary proof for #12. |
| F5 | cost | D2as_v4 + Standard public IP ≈ $0.10/hr; destroy after the demo (14 resources). CA needs the P2 trial (converts to paid 2027-01-06). |

**Homework verdict: ✅ COMPLETE**: holiday-named Entra user **New Year** with enforced MFA has Entra-authenticated, non-admin SSH access to holiday-named Azure VM **new-year-vm**, which is registered in Entra ID as a managed-identity service principal.
