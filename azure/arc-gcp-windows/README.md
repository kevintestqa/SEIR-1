# Azure Arc: GCP Windows Server

A Windows Server VM running in GCP, onboarded to Azure Arc so it can be managed from Azure.

## GCP
- VM: `seir-crosscloud-01` (Windows Server 2025 Datacenter, 50 GB pd-balanced boot disk)
- Zone: `us-central1-a`
- Project: `theowaf-class7-5-kevinwillocks`
- Firewall rule: `seir-allow-rdp` (TCP 3389, restricted to your own public IP (/32); update if your home IP changes)
- Public IP is ephemeral and changes on every start

## Azure
- Resource group: `SEIR-ARC-RG` (East US)
- Resource provider: `Microsoft.HybridCompute`
- Role needed to onboard: Azure Connected Machine Onboarding
- CLI extension: `connectedmachine`

## Commands
```sh
# Start / stop the VM
gcloud compute instances start seir-crosscloud-01 --zone us-central1-a
gcloud compute instances stop  seir-crosscloud-01 --zone us-central1-a

# Current public IP
gcloud compute instances describe seir-crosscloud-01 --zone us-central1-a \
    --format='get(networkInterfaces[0].accessConfigs[0].natIP)'

# Arc status
az connectedmachine list --resource-group SEIR-ARC-RG --output table
```

Onboarding was done on the server with `azcmagent connect` (subscription, resource group `SEIR-ARC-RG`, location `eastus`).
While the VM is stopped, Arc shows it as Disconnected; the agent reconnects on start.

## Lab progress (SEIR-1 Cross-Cloud IAM Lab)
- Gate 2 (Arc onboarding): complete. Managed identity principalId `dbff880d-f307-4218-ac80-35842f1c6a1d`
- Gate 3 (Entra join): complete 2026-11-21. `AADLoginForWindows` 2.2.0.0 installed, AzureAdJoined = YES,
  Entra DeviceId `5a06ae07-e735-4f93-a352-a181961f05c5`. No VM login roles assigned yet.
- Gate 4 (Entra user): complete 2026-11-21. `chewbacca@pawkingdomai.com` (Member, ObjectId `3661ef8d-124e-46a4-a954-8e5645ebadae`),
  password changed by the user, no VM login role assigned.
- Gate 5 (RBAC): `Virtual Machine User Login` assigned to Chewbacca at the Arc machine scope on 2026-11-21.
  Note: `dev@` is only Contributor; role assignments need the subscription Owner account.
- Gate 5 complete 2026-11-21: Entra RDP as `azuread\chewbacca` works (standard user, Remote Desktop Users only).
  Role removed -> login refused; role restored -> login works.
  Mac client: Windows App 11.4.4 has no Entra checkbox; use `seir-crosscloud-01-entra.rdp` (enablerdsaadauth:i:1)
  plus `/etc/hosts` entry `<VM IP>  seir-crosscloud-01`. Update the hosts entry whenever the VM IP changes.
- Gate 6 complete 2026-11-21: security group `SEIR_ARC_Users` (`c01c7c4b-f0b2-4797-86e6-40b5e75e070b`) holds
  `Virtual Machine User Login` on the Arc machine; Chewbacca is a member with no direct role.
  Member removed -> login refused; member restored -> login works.
- Gate 7 complete 2026-11-21: removed the group's `Virtual Machine User Login` assignment (by ID). User, group,
  membership, device, Arc and extension all unchanged; new Entra sign-in refused. Currently NO ONE has a VM login role.
  To restore access: assign `Virtual Machine User Login` to group `c01c7c4b-f0b2-4797-86e6-40b5e75e070b` at the Arc machine scope.

## Homework 2026-12-19: SSO user + MFA + cross-cloud login (BAM 1-3)

| Item | Where | Result |
|---|---|---|
| New user **Link** (`link@pawkingdomai.com`), created entirely by Terraform (BAM 1) | `terraform/users.tf` (`managed_users` map, random first-sign-in password, forced change) | Member of `SEIR_ARC_Users` |
| MFA enforced for Arc server users | `terraform/mfa.tf`: CA policy *SEIR - Require MFA for Arc server users* | Enabled |
| MFA for admin roles (replaces Security Defaults) | `terraform/mfa.tf`: CA policy *SEIR - Require MFA for admin roles* | Enabled |
| Login to a server in another cloud | Entra RDP to the GCP VM via Arc | Link signed in; Authenticator prompt on the RDP sign-in after a session revoke |
| **Bonus:** login to a server in a second cloud (AWS) | `users.tf` `extra_groups = ["AWS_Balerica_Operators"]` → SCIM → IAM Identity Center; Session Manager added to the Operator permission set (`aws/balerica-cross-cloud`, D22) | Authenticator prompt on AWS sign-in; shell on BALBANK-APP01 as `ssm-user` |
| Full evidence (Entra, GCP server log, CloudTrail, IAM simulation) | [`EVIDENCE.md`](EVIDENCE.md) | |
| AI agent permission design (BAM 2) | [`AGENT-PERMISSIONS.md`](AGENT-PERMISSIONS.md) | Observer / Operator / Provisioner |
| BAM 2 in Terraform (BAM 3) | `terraform/agents.tf` | 3 SPs, no credentials, scoped roles + AU |

Evidence (Entra sign-in logs, Link; every sign-in after setup has `authenticationRequirement = multiFactorAuthentication`):
- 17:03:30Z, My Signins: forced password change + "MFA completed in Azure AD" (Authenticator registration).
- 17:05:41Z, Windows App → Microsoft Remote Desktop: **"MFA completed in Azure AD"** (MFA on the RDP sign-in itself;
  error 50206 is the one-time "allow remote desktop connection" device consent). 17:05:45Z: connected, CA `success`.
- 17:15:36Z: `revokeSignInSessions` for Link. 17:19:15Z: cached token rejected, error `50173` (grant revoked).
- 17:19:39Z, RDP again: success, MFA requirement satisfied by claim.
- 17:47:11Z, AWS IAM Identity Center (SAML, browser): success, MFA required, CA `success`.
- 17:49:37Z, AWS: SSM session `link@pawkingdomai.com-6axsc26o9t5fkay9qx5eh66t38` on `i-0ff582dcff2cb7c5b`, owner
  `assumed-role/AWSReservedSSO_BalericaBank-Operator_…/link@pawkingdomai.com`; `whoami` = `ec2amaz-7tqt077\ssm-user`.
- Gotcha: the AWS console opened in Ohio (us-east-2); the Balerica estate is in N. Virginia (us-east-1).

Prerequisite done by hand: **Security Defaults disabled** (Entra ID > Overview > Properties) — Conditional
Access policies cannot be created while it is on. Read Link's first password in your own terminal with
`terraform output -json managed_user_initial_passwords` (sensitive; forced change at first sign-in).

## Teardown (2026-11-21)
GCP VM `seir-crosscloud-01` and its boot disk were deleted. Its full config is saved in `gcp-vm-config/`.
Still in place: firewall rule `seir-allow-rdp`, Arc resource in `SEIR-ARC-RG` (stale), Entra device (stale),
Chewbacca, group `SEIR_ARC_Users`.

### Rebuild from code (Terraform)

`terraform/` recreates Gates 1-7 end to end (google ~> 7, azurerm ~> 4, azuread ~> 3).

| File | What it manages |
|---|---|
| `gcp.tf` | Gate 1: Windows Server 2025 VM (same shape as `gcp-vm-config/`) and the `seir-allow-rdp` /32 firewall rule |
| `azure.tf` | Gate 2: `SEIR-ARC-RG`, a short-lived onboarding service principal (Azure Connected Machine Onboarding on the RG only). Stage 2: `AADLoginForWindows` (Gate 3) and the group's `Virtual Machine User Login` (Gates 5-7) |
| `entra.tf` | Gate 6: `SEIR_ARC_Users` and its direct members (users themselves stay manual, Gate 4) |
| `templates/arc-onboard.ps1.tftpl` | GCP startup script: installs the Connected Machine agent and runs `azcmagent connect` on first boot; no-op once Connected |

**Two stages**, because the Arc machine only exists after the agent connects:

```sh
cd terraform
cp terraform.tfvars.example terraform.tfvars        # fill in project, IP, subscription, tenant

../scripts/cleanup-stale.sh                         # delete the stale Arc machine + Entra device (asks first)
cp imports.tf.example imports.tf                    # adopt RG, firewall, group, membership (fill in IDs)
terraform apply && rm imports.tf                    # stage 1: VM boots and onboards itself (~10 min)

az connectedmachine list -g SEIR-ARC-RG -o table    # wait for Connected
# set enable_arc_config = true in terraform.tfvars
terraform apply                                     # stage 2: Entra join + group login role
```

Then run `terraform output reset_password_command` in your own terminal, update `/etc/hosts` with `terraform output hosts_entry`, and connect with `seir-crosscloud-01-entra.rdp`.

- **Gate 7 (revoke):** set `grant_group_login = false` and apply; only the group's role assignment is removed.
- **Secret handling:** the onboarding secret is passed to the VM in GCP metadata, so it expires after `onboarding_secret_hours` (default 24). To rebuild the VM later: `terraform apply -replace=time_offset.onboarding_secret`.
- **Not managed:** the Windows password, hand-made Entra users (Chewbacca), Security Defaults, and `/etc/hosts`.
- **Connect with the `.rdp` file itself**, not a saved PC tile in Windows App: the tile does not keep `enablerdsaadauth` and fails with error `0x3107` ("disable Network Level Authentication").
- **Run as the subscription Owner** in az: `dev@` is only Contributor and cannot create role assignments.
- Tested 2026-12-12 with `terraform plan` against the live accounts: 4 import, 6 add, 1 change (firewall description), 0 destroy.
- **Applied 2026-12-19** (VM rebuilt, Arc Connected after ~6.5 min, stage 2 applied).
- **Teardown:** `terraform destroy`, then delete the Entra device for the VM (Entra admin center > Devices).

### Rebuild by hand (original steps)
1. Gate 1: recreate the VM (same as the original):
   ```sh
   gcloud compute instances create seir-crosscloud-01 --zone=us-central1-a --machine-type=e2-standard-2 \
       --image-project=windows-cloud --image-family=windows-2025 --boot-disk-size=50GB \
       --boot-disk-type=pd-balanced --tags=seir-rdp --project=theowaf-class7-5-kevinwillocks
   ```
   Then `gcloud compute reset-windows-password seir-crosscloud-01 --zone us-central1-a --user seir-local-admin`
   (run in your own Terminal) and update `seir-allow-rdp` to your current IP.
2. Before Gate 2: delete the stale Arc resource and stale Entra device:
   `az connectedmachine delete -g SEIR-ARC-RG -n seir-crosscloud-01 --yes` (removes its managed identity), then delete
   the old `seir-crosscloud-01` device in Entra admin center > Devices.
3. Gates 2-3: install the agent and `azcmagent connect`, then install `AADLoginForWindows` (`{"mdmId":""}`).
4. Gates 5-6: assign `Virtual Machine User Login` to group `SEIR_ARC_Users` at the new Arc machine scope
   (Owner account required), update `/etc/hosts` with the new IP, and connect with `seir-crosscloud-01-entra.rdp`.
