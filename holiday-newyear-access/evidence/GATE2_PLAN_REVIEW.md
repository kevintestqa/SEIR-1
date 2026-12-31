# Gate 2: Plan Review (Holiday New Year access HW)

| Field | Value |
|---|---|
| Date | 2026-12-30 |
| Mode | Pair: student wrote all Terraform; Claude did env setup, QoS (`qos/precheck.sh`), review |
| Plan | `newyear.tfplan` (19:57 local): **14 to add, 0 to change, 0 to destroy** |
| Precheck | init ✅ validate ✅ tflint ✅ no-secrets ✅; fmt 🟡 (cosmetic); checkov 🟡 CKV_AZURE_50 (extension is required by design) |

## Gate 0 environment changes (Claude)

- Registered resource provider `Microsoft.Network` (was NotRegistered)
- Installed Azure CLI `ssh` extension 2.0.10 (for `az ssh vm`)
- Scaffolded this folder: `.gitignore`, `.tflint.hcl`, `qos/precheck.sh`, `evidence/`

## Plan results

| # | Check | Evidence | Result |
|---|---|---|---|
| 1 | Only creates, nothing outside HW | 14× `create`; RG `new-year-resources` does not exist; no CA policy with the same name | ✅ |
| 2 | Holiday-named user | `newyear@pawkingdomai.com`, display "New Year", enabled, `force_password_change`, usage US | ✅ |
| 3 | Holiday-named asset | `new-year-vm` (+ `-nic`, `-pip`, `-vpc`, `-subnet`, `-security-group`, `-resources`) | ✅ |
| 4 | Resource added to Entra | VM `identity { SystemAssigned }` (service principal in Entra) + extension `Microsoft.Azure.ActiveDirectory/AADSSHLoginForLinux` 1.0 (Entra sign-in) | ✅ |
| 5 | Access for the user | `azurerm_role_assignment` *Virtual Machine User Login*, scope = VM, principal = new user (computed) | ✅ |
| 6 | MFA | `azuread_conditional_access_policy` state `enabled`, grant `mfa`, apps `All`, `included_users` = new user only (computed) | ✅ |
| 7 | Network exposure | Standard static public IP; NSG on NIC; inbound 22 only from 107.140.98.215/32 | ✅ |
| 8 | VM | `Standard_D2as_v4`, Ubuntu 24.04 LTS (Gen2), password auth disabled (default), admin key from `tls_private_key` (unused; Entra login) | ✅ |
| 9 | Quota | `standardDASv4Family` 0/10 in eastus | ✅ |
| 10 | Secrets | Password/key unknown until apply → not in plan file; `*.tfplan` git-ignored | ✅ |

## Findings fixed during review (student)

| Area | Was | Fixed to |
|---|---|---|
| Providers | none declared | `versions.tf` azurerm ~>4 (`features {}`, `subscription_id`), azuread ~>3, random ~>3, tls ~>4 |
| Variables | undeclared tenant/subscription; then duplicate `entra_tenant_id` | declared once |
| Password | no `for_each` but indexed by key | `for_each = var.new_year_user` |
| Admin key | `file("~/.ssh/id_rsa.pub")` (missing) | `tls_private_key` |
| Size | `SB2ats_v2` typo → B2ats_v2 had **0 quota** (B1s/B2s NotAvailableForSubscription) | `Standard_D2as_v4` |
| Image | Ubuntu 18.04 (EOL, Gen1, unsupported by Entra extension) | Ubuntu 24.04 LTS |
| User | key `cloud` (collides with existing cloud@ from prior HW, not a holiday) | `newyear` |
| Network | no public IP; NSG unattached; placeholder DNS 10.0.0.4/5; wrong IP (Private Relay 146.75.x) | PIP + NIC association; Azure DNS; 107.140.98.215 |
| Extension | docs CustomScript with dead URL | AADSSHLoginForLinux |
| Role | Contributor for the VM's own identity | Virtual Machine User Login for the user |
| CA policy | docs example: disabled, **All users**, risk/platform/device filters, MCAS session controls | enabled, newyear only, MFA |

## Open (non-blocking)

- F1 🟡 `terraform fmt` on `virtual-machine.tf`
- F2 🟡 optional `#checkov:skip=CKV_AZURE_50:...` comment to document the extension
- F3 ℹ️ Cost ~$0.10/hr (D2as_v4 + Standard IP); destroy after the demo
- F4 ℹ️ CA requires Entra P2/P1: trial converts to paid 2027-01-06; capture MFA evidence before any cancellation

**Gate 2 verdict: ✅ GO for apply.**
