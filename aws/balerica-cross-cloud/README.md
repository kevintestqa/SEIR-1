# Balerica Bank — Cross-Cloud Identity (Microsoft Entra ID → AWS)

A fictional bank, **Balerica**, wants one place to manage who can touch its AWS estate. This lab makes **Microsoft Entra ID the single source of truth** for AWS access: people and groups live in Entra, sign in to AWS over **SAML**, are synced into AWS with **SCIM**, and are authorized by **resource tags (ABAC)**. Revoking access is one change in Entra.

Built over 12 gated stages, proven with automated allow/deny tests, then rebuilt as **Terraform + Python** so the whole environment can be recreated or verified from code.

![Architecture](docs/architecture.svg)

---

## What this demonstrates

| Capability | How it was proven |
|---|---|
| **Federated sign-in** — no AWS passwords or access keys for people | Test user signs in to the AWS access portal and CLI through Entra; CloudTrail records `EXTERNAL_IDP` authentication |
| **Automated lifecycle (SCIM)** | Users, groups and memberships created in Entra appear in AWS automatically; a pre-existing AWS user was *matched*, not duplicated |
| **Group-based access only** | Direct user assignments removed; access comes solely from membership in `AWS_Balerica_Operators` |
| **Least privilege with ABAC** | Operators can Start/Stop/Reboot only instances tagged `Project=BalericaBank` + `Environment=SEIR`; no Terminate, no tag editing |
| **Deny is tested, not assumed** | Same session against a control instance (`Project=OtherProject`) returns `UnauthorizedOperation` for every action |
| **Per-person accountability** | Every action through the shared role is attributed in CloudTrail to the individual (`…/BalericaBank-Operator/chewbacca`) |
| **Single-change revocation** | Removing the user from one Entra group blocks sign-in (`AADSTS50105`) and disables the AWS user via SCIM — nothing in AWS touched |
| **Private-by-default infrastructure** | No internet gateway, NAT, bastion or inbound rules; servers managed through Systems Manager over VPC endpoints |

**Result:** 95 automated checks passed across all 12 gates (the one expected "failure" is a Gate 05 assignment that Gate 07 removes by design).

---

## Architecture

**Identity flow**

1. **Entra ID** holds the user (Chewbacca) and three security groups: Operators, ReadOnly, Admins.
2. The **AWS IAM Identity Center** enterprise app in Entra requires assignment and only accepts groups.
3. **SCIM 2.0** pushes users, groups and memberships one way into Identity Center.
4. **SAML 2.0** handles sign-in. Identity Center maps the Operators group to the **BalericaBank-Operator** permission set (inline policy, 1-hour sessions).
5. The user receives temporary credentials for an auto-provisioned IAM role.
6. The policy allows EC2 power actions **only** where the resource's tags match — `BALBANK-APP01` is allowed, `NOT-BALERICA-TEST01` is denied.

**Infrastructure (us-east-1)**

- Dedicated VPC `10.30.0.0/16` with two private subnets across AZs; local route table only.
- **AWS Managed Microsoft AD** (`corp.balericabank.com`) simulating the bank's legacy domain — kept separate from workforce identity (Entra).
- **BALBANK-APP01** — Windows Server, domain-joined, managed only via SSM Session / Fleet Manager.
- **Interface VPC endpoints** for `ssm`, `ssmmessages`, `ec2messages`, `ds` — a private management path that is cheaper and smaller in attack surface than a NAT gateway.
- **Negative control** instance in the default VPC, tagged for another project and kept stopped.

### The Operator policy

```json
{
  "Sid": "OperateBalericaBankInstances",
  "Effect": "Allow",
  "Action": ["ec2:StartInstances", "ec2:StopInstances", "ec2:RebootInstances"],
  "Resource": "arn:aws:ec2:us-east-1:<account-id>:instance/*",
  "Condition": {
    "StringEquals": {
      "aws:ResourceTag/Project": "BalericaBank",
      "aws:ResourceTag/Environment": "SEIR"
    }
  }
}
```

Plus `Describe*` on `*` for visibility. Deliberately **absent**: `TerminateInstances`, and `CreateTags`/`DeleteTags` — without the tag block, an operator could re-tag the control instance into scope and escape the boundary. Full policy: [`balerica_operator_policy.json`](balerica_operator_policy.json).

---

## Key design decisions

The full list (21 decisions with trade-offs) is in [PRINCIPALS-AND-DECISIONS.md](PRINCIPALS-AND-DECISIONS.md). Highlights:

- **Revoke at the source of truth only.** Access is removed by changing one Entra group membership. The AWS group, permission set and policy stay intact for everyone else. Already-issued sessions expire within the 1-hour session window.
- **Match, don't duplicate.** A user created manually in AWS before SCIM was adopted by filling in Entra's given/family name so SCIM matched it, keeping the same AWS `UserId`.
- **Tags as the authorization boundary.** Only resources dedicated to Balerica were tagged; shared buckets and secrets were deliberately left out.
- **SSM over VPC endpoints instead of NAT or bastions.** No public IPs anywhere in the Balerica VPC.
- **Secrets never leave the operator.** Directory admin password and SCIM token are entered by hand and never stored in code, chat or the repo.
- **Known deviation:** the permission set is assigned in the management account because the lab org has one account. In production, workloads live in member accounts.

---

## Infrastructure as code

```text
terraform/            AWS + Entra resources (aws ~> 6.0, azuread ~> 3.0)
scripts/balerica.py   verify · scim-sync · access grant|revoke · bootstrap
```

- **Two-stage Terraform.** The account assignment needs the AWS group ID that only exists after SCIM provisions it, so stage 2 is gated by `enable_account_assignment`.
- **Adopt, don't rebuild.** `imports.tf.example` brings the hand-built environment under Terraform: 32 imports, 1 add, 3 tag changes, **0 destroys**.
- **Verifier.** `balerica.py verify` prints a ✅/❌ table of every gate and exits non-zero on failure — usable as a CI check. It passed 51/51 on the live environment.
- **Honest about limits.** Enabling Identity Center, the SAML metadata exchange and the SCIM token are manual console steps; `bootstrap` pauses for them.

Setup, rebuild and day-to-day commands: [IAC-README.md](IAC-README.md).

---

## Tech stack

**AWS:** IAM Identity Center · IAM · EC2 · VPC & interface endpoints · Directory Service (Managed Microsoft AD) · Systems Manager · CloudTrail · Resource Groups Tagging API
**Microsoft:** Entra ID · Enterprise applications · Microsoft Graph API
**Standards:** SAML 2.0 · SCIM 2.0 · ABAC
**Tooling:** Terraform · Python (stdlib) · AWS CLI · Azure CLI

---

## Repo map

| File | Contents |
|---|---|
| [`PRINCIPALS-AND-DECISIONS.md`](PRINCIPALS-AND-DECISIONS.md) | Every principal (who) and architecture decision (why) |
| [`IAC-README.md`](IAC-README.md) | Terraform + Python usage, rebuild and teardown |
| [`LAB-NOTES.md`](LAB-NOTES.md) | Gate-by-gate working notes with resource IDs |
| `gateNN-evidence.*`, `checker-*.json` | Raw evidence and checker output for each gate |
| [`docs/architecture.svg`](docs/architecture.svg) | Architecture diagram (PNG version alongside) |

---

## What I'd harden next

- Move workloads into a member account; keep the management account for org and billing only.
- Replace the long-lived automation IAM user with Identity Center access.
- Customer-managed KMS key for Identity Center.
- Lower the SCIM accidental-deletion threshold and add a notification address.
- Permission sets for the ReadOnly and Admins groups; add SSM access to Operators.
- Conditional Access and PIM (Entra ID P2) for just-in-time elevation of the Admins group.

---

*Part of the SEIR-1 cross-cloud IAM course. Balerica Bank is fictional; personal identifiers are redacted.*
