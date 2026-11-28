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

## Teardown (2026-11-21)
GCP VM `seir-crosscloud-01` and its boot disk were deleted. Its full config is saved in `gcp-vm-config/`.
Still in place: firewall rule `seir-allow-rdp`, Arc resource in `SEIR-ARC-RG` (stale), Entra device (stale),
Chewbacca, group `SEIR_ARC_Users`.

### Rebuild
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
