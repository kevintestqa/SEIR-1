# Evidence — Link SSO + MFA + Cross-Cloud Login (2026-12-19)

New user **Link** (`link@pawkingdomai.com`), created by Terraform in Entra ID, protected by a Conditional
Access MFA policy, signed in to servers in **GCP** (via Azure Arc, Entra RDP) and **AWS** (via IAM Identity
Center, Session Manager). All times UTC. See [README](README.md) for the build and
[AGENT-PERMISSIONS.md](AGENT-PERMISSIONS.md) for BAM 2/3.

| Source | Proves |
|---|---|
| Entra audit log | User, group memberships, CA policies and agent identities created by Terraform |
| Entra sign-in log | MFA required for Link on RDP and AWS sign-ins; MFA completed in the RDP flow; revoked token rejected |
| GCP VM Security log | Link's RDP logons recorded on the server as `AzureAD\link@…`, logon type 10 |
| AWS CloudTrail | Link's `StartSession` / `TerminateSession` on BALBANK-APP01 |
| AWS IAM policy simulator | Tag boundary: allowed on Balerica instances, denied on the control instance |
| AWS SSM / console | Shell as `ec2amaz-7tqt077\ssm-user` |
| Screenshots | Authenticator prompts, RDP desktop, Session Manager window |

## 1. Built by Terraform — Entra audit log

| Time | Activity | Target | User-Agent |
|---|---|---|---|
| 16:49:33 | Add user | link@pawkingdomai.com | HashiCorp Terraform/1.17.3 |
| 16:49:56 | Add member to group | Link → SEIR_ARC_Users | HashiCorp Terraform/1.17.3 |
| 16:57:20 | Add conditional access policy | SEIR - Require MFA for Arc server users | (terraform apply) |
| 17:03:57 | Change user password | Link — forced change at first sign-in | Microsoft password reset service |
| 17:08:31 | Add conditional access policy | SEIR - Require MFA for admin roles | (terraform apply) |
| 17:31:20–24 | Add application / service principal ×3, administrative unit, scoped role ×2, Graph app role ×2 | seir-agent-observer / -operator / -provisioner | HashiCorp Terraform/1.17.3 |
| 17:31:21, 17:31:43 | Add member to administrative unit | SEIR_ARC_Users, Link | HashiCorp Terraform/1.17.3 |
| 17:44:27 | Add member to group | Link → AWS_Balerica_Operators | HashiCorp Terraform/1.17.3 |

The only non-Terraform step for Link is the password change, which the user must do themselves.

## 2. MFA enforced — Entra sign-in log (Link)

| Time | App → resource | Code | CA | Detail |
|---|---|---|---|---|
| 17:03:30 | My Signins | 50055 | success | Password expired (forced change) + **MFA completed in Azure AD** (Authenticator registration) |
| 17:05:41 | Windows App → Microsoft Remote Desktop | 50206 | — | **MFA completed in Azure AD**; 50206 = one-time "allow remote desktop connection" device consent |
| 17:05:45 | Windows App → Microsoft Remote Desktop | 0 | success | Connected; `authenticationRequirement = multiFactorAuthentication` |
| 17:15:36 | — | — | — | `revokeSignInSessions` for Link (admin) |
| 17:19:15 | Windows App → Microsoft Remote Desktop | **50173** | — | Cached token rejected: grant revoked |
| 17:19:39 | Windows App → Microsoft Remote Desktop | 0 | — | MFA required; satisfied by claim |
| 17:47:11 | AWS IAM Identity Center (browser, SAML) | 0 | success | MFA required; CA `success` |

Policies (both enabled, Terraform `mfa.tf`): *SEIR - Require MFA for Arc server users* (group `SEIR_ARC_Users`,
all cloud apps) and *SEIR - Require MFA for admin roles*. Security Defaults was disabled to allow CA.

## 3. GCP server — Windows Security log on `seir-crosscloud-01`

Event 4624 (successful logon), read via Azure Arc Run Command:

| Time | Account | Logon type | Source IP |
|---|---|---|---|
| 17:05:47 / 17:05:49 | `AzureAD\link@pawkingdomai.com` | 3 (network / NLA) | — |
| **17:05:52** | `AzureAD\link@pawkingdomai.com` | **10 (RemoteInteractive — RDP)** | user's IP |
| 17:19:41 / 17:19:43 | `AzureAD\link@pawkingdomai.com` | 3 | — |
| **17:19:45** | `AzureAD\link@pawkingdomai.com` | **10 (RDP)** | user's IP |

Each server logon follows its Entra sign-in by seconds (17:05:45 → 17:05:52, 17:19:39 → 17:19:45).

## 4. AWS server — CloudTrail (Link's Operator session)

Principal: `assumed-role/AWSReservedSSO_BalericaBank-Operator_…/link@pawkingdomai.com`

| Time | Event | Target | Result |
|---|---|---|---|
| 17:49:22 | `DescribeInstances` | — | allowed |
| 17:49:23 | `GetConnectionStatus` | i-0ff582dcff2cb7c5b | allowed |
| **17:49:37** | **`StartSession`** | **i-0ff582dcff2cb7c5b (BALBANK-APP01)** | allowed |
| 17:51:42 | `TerminateSession` | own session | allowed |
| 17:49 | `GetAccountInformation`, `DescribeImages`, `GetDocument`, … | — | AccessDenied (console extras outside least privilege) |

SSM session `link@pawkingdomai.com-6axsc26o9t5fkay9qx5eh66t38`; shell `whoami` = `ec2amaz-7tqt077\ssm-user`.

## 5. AWS tag boundary — IAM policy simulator (Operator role)

| Action | BALBANK-APP01 (`Project=BalericaBank`) | NOT-BALERICA-TEST01 (`Project=OtherProject`) |
|---|---|---|
| `ssm:StartSession` | allowed | **implicitDeny** |
| `ec2:StopInstances` | allowed | **implicitDeny** |
| `ec2:TerminateInstances` | implicitDeny | implicitDeny |

## 6. AI agent identities (BAM 3) — verified after apply

| Agent | Azure RBAC | Graph | Directory roles | Credentials |
|---|---|---|---|---|
| seir-agent-observer | Reader on `SEIR-ARC-RG` | `AuditLog.Read.All`, `Directory.Read.All` | — | 0 |
| seir-agent-operator | SEIR Arc Agent Operator on `seir-crosscloud-01` only | — | — | 0 |
| seir-agent-provisioner | — | — | User Admin + Groups Admin scoped to AU *SEIR Agent-Managed Users* | 0 |

`terraform plan` after all applies: **No changes.**

## Side effect worth noting

The admin-role MFA policy applied to the Global Admin's own Azure CLI session: new Graph tokens failed with
`AADSTS50079` until that account registered MFA in the tenant. Expected behaviour — it is what Security
Defaults used to enforce.
