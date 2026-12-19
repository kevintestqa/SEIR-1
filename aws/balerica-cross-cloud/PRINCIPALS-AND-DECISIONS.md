# Balerica Bank Cross-Cloud IAM — Principals & Architecture Decisions

SEIR-1 AWS Cross-Cloud lab, Gates 01–12 (complete). This file explains **who** (which principals) can do **what**, and **why** the environment was built the way it was. Resource IDs live in `LAB-NOTES.md` and the `gateNN-evidence.*` files.

---

## 1. Identity & authorization chain

```text
Microsoft Entra ID (tenant 737f0ed3-…)            ← source of truth for people & groups
   │  user: Chewbacca  ──member of──►  group: AWS_Balerica_Operators
   │
   │  Enterprise app "AWS IAM Identity Center"  (assignment required; groups assigned)
   │      ├── SAML 2.0  ──────────────► authentication   (Gate 05)
   │      └── SCIM 2.0  ──────────────► user/group sync  (Gates 06–07)
   ▼
AWS IAM Identity Center (org instance ssoins-7223e73cd6c754d8, Identity Store d-9066667d3b)
   │  group AWS_Balerica_Operators  ──assigned──►  permission set BalericaBank-Operator
   ▼
AWS account 461593447802
   │  role AWSReservedSSO_BalericaBank-Operator_…   (auto-provisioned, 1h session)
   ▼
EC2 instances where  Project=BalericaBank  AND  Environment=SEIR   (Gate 08 tags)
   ✅ BALBANK-APP01        ❌ NOT-BALERICA-TEST01 (Project=OtherProject)
```

**Authentication** happens in Entra. **Identity lifecycle** (create, disable, group membership) flows one way, Entra → AWS, via SCIM. **Authorization** is decided in AWS by the permission set + resource tags.

---

## 2. Principals

### Microsoft Entra ID

| Principal | Type | Purpose | Notes |
|---|---|---|---|
| Tenant Global Admin (external account) | User (admin) | Ran Graph / `az` operations: groups, app assignments, provisioning | Owner on the Azure subscription as well |
| `dev@` | User (admin) | Lab operator account in the Entra portal | Kept as Global Admin (decision D14) |
| **Chewbacca** | User | The test "bank operator" | givenName/surname set so SCIM could match the pre-existing AWS user |
| scimtest | User | Gate 06 SCIM smoke test | Can be removed after the lab |
| AWS IAM Identity Center | Enterprise app / service principal `65fe1187-…` | SAML relying party + SCIM provisioning target | App role **User** `8774f594-…` used for assignments |
| **AWS_Balerica_Operators** | Security group | Operational access | Chewbacca is a **direct** member (nested groups don't sync) |
| AWS_Balerica_ReadOnly | Security group | Future read-only access | Empty, provisioned, no permission set yet |
| AWS_Balerica_Admins | Security group | Future scoped admin | Empty, provisioned — **not** AdministratorAccess |
| AWS_SCIM_Gate06_Test | Security group | Gate 06 group-sync test | Still assigned to the app |

### AWS

| Principal | Type | Purpose | Notes |
|---|---|---|---|
| IAM user `Cloud` | IAM user | Build/verify automation (CLI/API) | Long-lived credential — lab only; humans should use Identity Center |
| Chewbacca (`949844d8-…`) | Identity Center user | SCIM-managed mirror of the Entra user | `ExternalId` = Entra object ID |
| AWS_Balerica_* (3 groups) | Identity Center groups | SCIM-managed mirrors of the Entra groups | Edit in Entra only |
| **BalericaBank-Operator** | Permission set | Start/Stop/Reboot tagged Balerica EC2; Describe-only elsewhere | Inline policy, PT1H, no managed policies |
| `AWSReservedSSO_BalericaBank-Operator_…` | IAM role (IdC-managed) | What Chewbacca actually assumes | **Never edit directly** — change the permission set and re-provision |
| `BalericaLegacyBankEC2Role` | IAM role + instance profile | BALBANK-APP01's machine identity | `AmazonSSMManagedInstanceCore` + `AmazonSSMDirectoryServiceAccess` |
| `corp.balericabank.com` \Admin | Managed AD account | Domain admin for the legacy bank domain | Password held by the user only, never stored |
| Service-linked roles (SSO, Directory Service, SSM) | AWS-managed | Let AWS services act in the account | Created automatically |

---

## 3. Architecture decisions

Format: **decision** — why — trade-off / follow-up.

**D1. Dedicated Balerica VPC in us-east-1 (`10.30.0.0/16`)** — No Balerica VPC existed; the only candidate (`liberdade-vpc01`) is in sa-east-1 and belongs to another project. A dedicated VPC makes the tag boundary honest (D11). — Slight duplication of networking.

**D2. Private subnets only — no IGW, no NAT** — A legacy bank app server should have no internet path. — Requires VPC endpoints for management (D3).

**D3. SSM via interface endpoints (`ssm`, `ssmmessages`, `ec2messages`) + `ds` endpoint** — Enables Session Manager / Fleet Manager RDP without public IPs, bastions or NAT. Cheaper and smaller attack surface than a NAT gateway. — Endpoints cost ~$0.01/hr each per AZ; only deployed in subnet A.

**D4. Avoid `us-east-1e` (use1-az3)** — Limited service/instance availability in that AZ. Subnets in use1-az2 and use1-az4.

**D5. AWS Managed Microsoft AD (Standard) for `corp.balericabank.com`** — Simulates the bank's legacy on-prem domain; BALBANK-APP01 is domain-joined. It is **not** the Identity Center identity source — workforce identity comes from Entra (D6). Keeps "legacy server auth" and "cloud console access" as separate concerns.

**D6. IAM Identity Center organization instance, single region, AWS-owned key** — Organization instance is required for multi-account permission-set assignment; single region and AWS-owned KMS key keep the lab simple. — Customer-managed KMS key is the hardening option.

**D7. Entra ID as external IdP (SAML) + SCIM provisioning** — One source of truth for people; joiner/mover/leaver handled in Entra and pushed to AWS. Avoids maintaining users in two places.

**D8. Match, don't duplicate** — Chewbacca was created manually in AWS before SCIM. Entra's givenName/surname were filled in so SCIM matched on userName and adopted the existing AWS user (same `UserId`) instead of creating a duplicate.

**D9. "Assignment required" + provisioning scope "assigned users and groups only"** — Only explicitly assigned principals can sign in or be provisioned. Prevents syncing the whole tenant.

**D10. Group-based access; direct user assignment removed (Gate 07)** — Access is granted by group membership, not per-user. Verified consequence: removing Chewbacca from their only assigned group **disabled** the AWS user on the next sync — revocation is automatic. — Restoring needed a second group sync for membership to reappear.

**D11. Tags as the authorization boundary (ABAC)** — `Project=BalericaBank` + `Environment=SEIR` decide which instances Operators may act on. Only resources **dedicated** to Balerica were tagged; shared/unrelated S3 buckets and secrets were deliberately left untagged.

**D12. Negative control resource `NOT-BALERICA-TEST01`** — Proves the boundary denies, not just allows. Placed in the **default VPC** (not the Balerica VPC) with `Project=OtherProject`, no public IP, IMDSv2, and kept **stopped** (~$0.65/mo).

**D13. Least-privilege Operator permission set** — Describe on `*` (EC2 Describe APIs don't support resource-level scoping); Start/Stop/Reboot only on tagged instances; **no** Terminate, **no** CreateTags/DeleteTags (otherwise an operator could re-tag the control instance into scope), **no** SSM yet (deliberately deferred to a later gate — added in D22). 1-hour sessions. IAM policy simulation confirmed every allow/deny.

**D14. Single-account org: permission set assigned in the management account** — The org has only one account (`461593447802`), which is the management account. — **Deviation from AWS best practice**; in production, workloads and permission-set assignments belong in member accounts, and the management account is reserved for org/billing administration.

**D15. Group assignment to the enterprise app via Microsoft Graph** — The tenant has no Entra ID P1 licence, so the portal can't assign groups to apps. `appRoleAssignedTo` via Graph works regardless. — In production, P1 would normally be present.

**D16. Secrets never leave the user** — Managed AD Admin password, user passwords and the SCIM bearer token were generated/entered by the user (or into `chmod 600` files) and never shown in chat, screenshots or the repo. Repo is public: personal emails and IPs are redacted.

**D17. SCIM accidental-deletion prevention on (threshold 500)** — Guards against a mass deprovision. — Follow-up: lower to ~5 and add a notification email for a tenant this small.

**D18. Keep the environment running between gates** — Many cross-dependencies (directory DNS IPs, domain join, SAML metadata, SCIM token). Rebuilding mid-lab costs more time than the ~$0.22/hr run cost. Teardown order will be documented at the end of the lab.

**D19. Operator actions run only through a federated CLI session (Gate 10)** — Profile `balerica-operator` uses IAM Identity Center (`aws sso login` → Entra) and short-lived role credentials; no access keys. Admin credentials (`Cloud`) were used **only** for independent verification (SSM health, CloudTrail), never for the operation being tested. CloudTrail attributes each action to `AWSReservedSSO_BalericaBank-Operator_…/chewbacca@…`, giving per-person accountability through a shared role.

**D20. Prove denial, not just access (Gate 11)** — The same Operator session was tested against the control instance: start/stop/reboot/terminate and tag changes all returned `UnauthorizedOperation` (implicit deny — no Allow matches `Project=OtherProject`). Dry-run was used for every destructive action; only a harmless real `start` on the control was attempted. Visibility (`Describe*` on `*`) is intentionally broader than control. Authentication success + authorization denial is the expected, correct outcome.

**D21. Revoke at the source of truth only (Gate 12)** — Access was removed by changing **one thing**: Chewbacca's membership of `AWS_Balerica_Operators` in Entra. The AWS group, permission set, account assignment and policy were left intact so they keep working for everyone else. Because "assignment required" is on and Operators was Chewbacca's only path, Entra now blocks sign-in (AADSTS50105) and SCIM disabled the AWS user — authentication *and* authorization are both gone. — Already-issued role sessions stay valid until their 1-hour `PT1H` expiry; short session duration bounds that window. For emergency revocation, disable the user in Entra and/or revoke active sessions in IAM Identity Center.

**D22. Session Manager added to the Operator permission set (2026-12-19, Link homework)** — Closes the SSM deferral in D13. `ssm:StartSession` is allowed only on instances tagged `Project=BalericaBank` + `Environment=SEIR` (`ssm:resourceTag/*`), plus the `SSM-SessionManagerRunShell` / `AWS-StartInteractiveCommand` documents (untagged, so a separate statement); Terminate/Resume only for the caller's own sessions. Link (Terraform-managed in the Arc lab, member of `AWS_Balerica_Operators`) opened a shell on BALBANK-APP01 as `ssm-user` after an Entra MFA prompt. — The session runs as `ssm-user`, a **local Administrator** on Windows by default, so Session Manager effectively makes an Operator an admin on tagged servers. Hardening: a Session Manager preference that runs sessions as a non-admin OS user, plus session logging to S3/CloudWatch.

---

## 4. Open items / hardening backlog

- Move workloads to a member account (D14).
- Replace IAM user `Cloud` with Identity Center access for humans; scope or rotate its keys.
- Customer-managed KMS key for Identity Center (D6).
- Lower the SCIM deletion threshold + notification email (D17).
- Permission sets for ReadOnly and Admins groups (later gates).
- Remove Gate 06 test objects (scimtest, AWS_SCIM_Gate06_Test) once no longer needed — in Entra, not AWS.
