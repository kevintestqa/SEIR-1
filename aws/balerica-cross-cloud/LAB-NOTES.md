# Balerica Bank Cross-Cloud IAM (AWS) — Lab Notes

Working notes for `SEIR-1_AWS_Cross_Cloud_lab/`. No passwords in this file.

## Environment
- AWS account: `461593447802`, region `us-east-1`
- VPC: `balerica-vpc` `vpc-0cccbe5848705dc94` (10.30.0.0/16, default tenancy, DNS support + hostnames on)
- Subnet A: `balerica-private-a` `subnet-08b2c5b12cf9c83e7` (us-east-1a / use1-az2, 10.30.10.0/24)
- Subnet B: `balerica-private-b` `subnet-0e7f7696aa5cbc901` (us-east-1b / use1-az4, 10.30.20.0/24)
- Route table: `balerica-private-rt` `rtb-05c757df698c8268b` (local route only, no internet gateway)
- Interface endpoints in subnet A (private DNS on, ~$0.04/hr total): ssm `vpce-067efe2469ab2301d`,
  ssmmessages `vpce-0da13968db66da0d1`, ec2messages `vpce-019f2c757e0dff97c`, ds `vpce-0df6b25faadf3ec7d`
- Security groups: `balerica-endpoints-sg` `sg-070790655b0cfce01` (443 from 10.30.0.0/16),
  `balerica-app-sg` `sg-0ff0c0f3414c58eab` (no inbound; manage via Systems Manager / Fleet Manager)
- IAM role + instance profile: `BalericaLegacyBankEC2Role` (AmazonSSMManagedInstanceCore, AmazonSSMDirectoryServiceAccess)
- Tags on all: `Project=BalericaBank`, `Environment=SEIR`
- Avoid us-east-1e (use1-az3): Directory Service does not support it.

## Progress
- Gate 01 pre-checks (01.1-01.11) passed 2026-11-28 on the new VPC.
- Gate 01 complete 2026-11-28: directory `d-90666676c2` (corp.balericabank.com / BALBANK, Standard) Active at 22:12 UTC.
  DNS servers `10.30.10.57` (1a), `10.30.20.130` (1b). Controllers SG `sg-069ac7bb1bf23dece` (inbound from 10.30.0.0/16 only).
  Evidence: `gate01-evidence.json`. Billing ~$0.12/hr since 21:42 UTC; delete the directory between sessions.
- Gate 02 complete 2026-11-28: `BALBANK-APP01` (`i-0ff582dcff2cb7c5b`, Windows name `EC2AMAZ-7TQT077`) joined corp.balericabank.com.
  Connect: Fleet Manager > Remote Desktop as BALBANK\Admin. Evidence: `gate02-evidence.txt`.
- Gate 03 complete 2026-11-28: IAM Identity Center org instance `ssoins-7223e73cd6c754d8`, Identity Store `d-9066667d3b`
  (NOT the Managed AD ID `d-90666676c2`), single-region us-east-1, AWS owned key. Portal https://d-9066667d3b.awsapps.com/start.
  Issuer URL https://identitycenter.amazonaws.com/ssoins-7223e73cd6c754d8. Identity source: Identity Center directory. Evidence: `gate03-evidence.json`.
- Gate 04 complete 2026-11-28: Entra enterprise app `AWS IAM Identity Center (successor to AWS Single Sign-On)`,
  SP object `65fe1187-94ce-4d40-b275-cfc937981b9d`, app ID `21f47184-2a25-450a-be07-900e1f41befa`, SAML selected, nothing configured.
  Evidence: `gate04-evidence.json`.
- Gate 05 complete 2026-11-28: SAML federation Entra -> Identity Center; identity source = external IdP. Chewbacca signed in to the portal
  (CloudTrail UserAuthentication EXTERNAL_IDP). Entra signing cert `C423FABD...` exp 2029-11-28. Evidence: `gate05-evidence.json`.
- Gate 06 2026-11-28: SCIM on. scimtest + AWS_SCIM_Gate06_Test + membership created in AWS by SCIM; Chewbacca matched (externalId set).
  Accidental-deletion prevention enabled (threshold 500). Evidence: `gate06-evidence.json`.

## Gate 07 — Balerica Entra access groups (2026-11-28)
- Groups created: AWS_Balerica_ReadOnly / Operators / Admins (IDs in gate07-evidence.json); Chewbacca = direct member of Operators only
- All 3 assigned to the AWS enterprise app via Graph appRoleAssignedTo (no P1 → portal can't assign groups)
- Chewbacca's direct app assignment removed — access is now group-based
- SCIM provisioned all 3 groups; AWS shows Chewbacca in Operators only
- Membership test: removing from Operators disabled the AWS user (only assignment path); restore re-enabled same UserId
- Step 19: SAML sign-in as Chewbacca works via group only; portal shows 0 accounts (expected)

## Gate 08 — Tag the Balerica estate (2026-11-28)
- Tags: Project=BalericaBank / Environment=SEIR / Application=BalericaLegacyBank on instance, volume, VPC, subnets, 3 SGs, endpoints, directory (17 resources via Tagging API)
- Control: NOT-BALERICA-TEST01 i-06a05d2303c10777a (t3.micro, default VPC, no public IP, STOPPED), Project=OtherProject
- S3/Secrets inventoried — none Balerica-owned, left untagged

## Gate 09 — BalericaBank-Operator permission set (2026-11-28)
- Permission set ps-904a434dfae0c81f, PT1H, inline policy only (balerica_operator_policy.json)
- Assigned to group AWS_Balerica_Operators on account 461593447802 → role AWSReservedSSO_BalericaBank-Operator_e2976a5988b7488b
- Simulation: Start/Stop/Reboot allowed only on Project=BalericaBank; Terminate/CreateTags/DeleteTags/IAM/S3/SSM implicitly denied
- See PRINCIPALS-AND-DECISIONS.md for the identity map and architecture decisions

## Gate 10 — Positive test (2026-11-28)
- CLI profile `balerica-operator` (IAM Identity Center SSO, no static keys) — caller = AWSReservedSSO_BalericaBank-Operator/chewbacca
- Dry-run stop → DryRunOperation; real stop + start of BALBANK-APP01 as Chewbacca succeeded (CloudTrail confirms principal)
- After restart: SSM Online, domain joined, secure channel True, DC located; tags intact

## Gate 11 — Negative test (2026-11-28)
- Same Chewbacca Operator session: BALBANK-APP01 dry-run → DryRunOperation; NOT-BALERICA-TEST01 start/stop/reboot/terminate → UnauthorizedOperation
- CreateTags/DeleteTags and Terminate denied everywhere (no tag-escape route); real start on control also denied; control unchanged
- Master checker: 95 PASS / 1 expected FAIL (Gate 05 direct assignment, removed by design in Gate 07) / 0 ERROR

## Gate 12 — Revocation (2026-11-28) — LAB COMPLETE
- Only change: Chewbacca removed from AWS_Balerica_Operators **in Entra**; SCIM removed AWS membership and disabled the AWS user (last assignment path)
- Group, permission set, account assignment, policy, BALBANK-APP01 all unchanged
- Fresh login → AADSTS50105 (not assigned); CLI cannot obtain an Operator session; Entra log shows 50105
- Final checker: Gate 12 PASS ×3; remaining FAIL/ERRORs are expected consequences of revocation (see gate12-evidence.json)
- To restore access: add Chewbacca back to AWS_Balerica_Operators in Entra + provision on demand (group sync twice)

## Rebuild & verify code (2026-11-28)
- `terraform/` — full AWS + Entra build (two stages); `imports.tf.example` adopts the current environment (plan: 32 import / 1 add / 3 tag changes / 0 destroy)
- `scripts/balerica.py` — `verify` (51 PASS / 0 FAIL on the live revoked state), `scim-sync`, `access grant|revoke`, `bootstrap`
- Details: IAC-README.md
