# Balerica Bank — Rebuild & Verify (Terraform + Python)

Code for the SEIR-1 AWS Cross-Cloud lab (Gates 01–12). See `PRINCIPALS-AND-DECISIONS.md` for the *why*.

```text
terraform/            AWS + Entra resources (aws ~> 6.0, azuread ~> 3.0)
scripts/balerica.py   verify · scim-sync · access grant|revoke · bootstrap   (stdlib only; uses aws/az/terraform CLIs)
```

## What is automated vs manual

| Gate | Item | How |
|---|---|---|
| 01 | VPC, 2 private subnets, local-only route table, Managed AD (Standard) | Terraform |
| 02 | Endpoints (ssm, ssmmessages, ec2messages, ds), SGs, EC2 role, BALBANK-APP01, SSM domain join | Terraform |
| 03 | Enable IAM Identity Center (organization instance) | **Manual** — no API to create it; Terraform reads it |
| 04 | Entra gallery app "AWS IAM Identity Center" | **Manual** (object ID goes in `terraform.tfvars`) |
| 05 | SAML metadata exchange, identity source = external IdP | **Manual** |
| 06 | Automatic provisioning: SCIM endpoint + token | **Manual** — the token is never handled by code |
| 07 | Entra groups, Operators membership, group → app assignments | Terraform (`azuread`) |
| 07 | Push groups to AWS | `balerica.py scim-sync` / `bootstrap` |
| 08 | Canonical tags (provider `default_tags`), control instance (stopped) | Terraform |
| 09 | Permission set, inline policy, group account assignment | Terraform (assignment = stage 2) |
| 10–11 | Allow / deny proof | `balerica.py verify --operator-profile …` (dry-run only) |
| 12 | Revoke at source of truth | `balerica.py access revoke` then `verify --expect-revoked` |

**Why two Terraform stages?** The account assignment needs the AWS group ID of `AWS_Balerica_Operators`, which only exists after SCIM has provisioned the group from Entra. Stage 1 runs with `enable_account_assignment=false`; stage 2 sets it to `true`.

## Prerequisites

- Signed in: `aws` (admin for the account), `az login` (Entra admin who can manage groups and app assignments), Terraform ≥ 1.6, Python ≥ 3.9.
- `cp terraform/terraform.tfvars.example terraform/terraform.tfvars` and fill in the tenant ID and the app's service principal object ID.
- `export TF_VAR_directory_admin_password='…'` — never put it in a file. It **is** stored in Terraform state, so keep state local and private (or use an encrypted remote backend).

## Rebuild from scratch

```bash
cd ~/SEIR-1/aws/balerica-cross-cloud
python3 scripts/balerica.py --user-upn chewbacca@<domain> bootstrap
```

`bootstrap` runs stage 1 (~30–45 min, mostly Managed AD), pauses for the manual Gates 03–06 steps, provisions the three groups via SCIM, runs stage 2, then tells you to verify.

## Adopt the existing (hand-built) environment instead

```bash
cd terraform
cp imports.tf.example imports.tf      # IDs of the current lab resources
terraform plan                        # expect: 32 to import, 1 to add, 3 to change, 0 to destroy
terraform apply && rm imports.tf
```

The 1 add is the `AWS-JoinDirectoryServiceDomain` association (a no-op on the already-joined server); the 3 changes add the missing `Application` tag.

## Day-to-day

```bash
S=scripts/balerica.py; U=chewbacca@<domain>

python3 $S --user-upn $U verify                                   # Gates 01–09 + 12 (read-only)
python3 $S --user-upn $U verify --windows                         # + domain checks via SSM Run Command
aws sso login --profile balerica-operator                         # as the test user, in a private window
python3 $S --user-upn $U --operator-profile balerica-operator verify --gates 10-11

python3 $S --user-upn $U access grant                             # add to Operators in Entra + SCIM sync ×2
python3 $S --user-upn $U access revoke                            # remove + sync (AWS user is disabled if it was the only path)
aws sso logout
python3 $S --user-upn $U --operator-profile balerica-operator verify --expect-revoked
```

The `verify` output is a ✅ / ❌ / ⚠️ / ⏭️ table; exit code is non-zero if anything FAILs.

### Differences from the lab's `Final_All_Gates_Checker.py`

- Finds the Entra app with `startswith`, so the gallery name "… (successor to AWS Single Sign-On)" matches.
- Treats "no direct user assignment" as **correct** (Gate 07 removes it on purpose).
- In `--expect-revoked` mode, a profile that can't get credentials is a **PASS** for Gate 12, not an error for Gates 10–11.

## Teardown order (when the lab is finished)

```bash
cd terraform && terraform destroy
```

Then manually: disable automatic provisioning and delete the Entra gallery app, and (optionally) delete the IAM Identity Center instance. Remove the `balerica-operator` profile and `sso-session balerica` from `~/.aws/config`.
