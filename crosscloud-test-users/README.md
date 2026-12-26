# Cross-Cloud Test Users

**HW (SEIR-1):** *"Using Terraform, deploy 5 cross-cloud test users, using Claude Code only as Quality of Service and initial environmental modifications."*

Five test users are created once in **Microsoft Entra ID**. They sign in to **AWS** through IAM Identity Center and to **GCP** through Workforce Identity Federation, using the same Entra account on both clouds.

| Who | Did what |
|---|---|
| Student | Wrote and applied all Terraform in `entra-user-setup/` |
| Claude | Environment prep (CLI auth, enabled GCP APIs), QoS tooling in `qos/`, plan reviews and verification reports in `evidence/`. Never edited the `.tf` files. |

---

## How it fits together

```mermaid
flowchart LR
  subgraph Entra["Microsoft Entra ID (source of truth)"]
    U["5 users<br/>azuread_user"] -->|member of| G["AWS_Balerica_ReadOnly<br/>(existing group)"]
    APP["GCP Entra Registration<br/>azuread_application + SP"]
  end

  subgraph AWS["AWS Organization / IAM Identity Center"]
    IG["IdC group (SCIM copy)"] --> PS["Permission set<br/>CrossCloud-TestUser-ViewOnly"]
    PS --> ACC["Account 461593447802<br/>ViewOnlyAccess"]
  end

  subgraph GCP["GCP Organization 805531827328"]
    POOL["Workforce pool willocks<br/>(existing)"] --> PROV["Provider entra-oidc"]
    PROV --> IAM["Project IAM<br/>roles/browser"]
  end

  G -- "SCIM provisioning (existing enterprise app, ~40 min cycle)" --> IG
  U -- "OIDC sign-in (ID token + groups claim)" --> APP
  APP -- "client_id / issuer" --> PROV
  G -. "group object id in principalSet" .-> IAM
```

**AWS path:** user → Entra group → SCIM copies the user and group into Identity Center → the group gets the permission set on the account → user picks the account in the access portal.

**GCP path:** user → Entra app issues an ID token that includes the `groups` claim → the workforce provider maps `groups` to `google.groups` → the project IAM grant matches the Entra group's object ID → the user lands in `console.cloud.google` with Browser access.

---

## Resource map (22 managed resources)

### Identity: Entra ID (`entra-users.tf`)

| Resource | Count | Responsibility | If it were missing |
|---|---|---|---|
| `random_password.temp_password` | 5 | Generates a unique 20-character temporary password per user. Exposed only through the sensitive `managed_users` output. | Nothing to set as the users' initial password. |
| `azuread_user.cross_cloud_managed` | 5 | **The test users.** UPN/mail `<key>@pawkingdomai.com`, `usage_location = US`, `force_password_change = true` (first sign-in forces a new password: code 50055). | No identities anywhere. Everything downstream is empty. |
| `azuread_group_member.cross_cloud_group_membership` | 5 | Adds each user to the existing `AWS_Balerica_ReadOnly` group. **That single group drives access on both clouds.** | Users exist but SCIM won't sync them to AWS, and the GCP token won't carry the group, so they get no access on either cloud. |
| `data.azuread_group.balerica_readonly` | lookup | Finds the existing group by name, so its object ID can be used for membership and the GCP principalSet. | Hard-coded GUIDs. |

### Access: AWS Identity Center (`aws-cross-access.tf`)

| Resource | Count | Responsibility | If it were missing |
|---|---|---|---|
| `data.aws_ssoadmin_instances.sso_admin` | lookup | Gets the Identity Center instance ARN and identity store ID (lists, so the code uses `tolist(...)[0]`). | Nothing to attach the permission set to. |
| `data.aws_identitystore_group.cross_cloud_store` | lookup | Finds the **SCIM-synced copy** of `AWS_Balerica_ReadOnly` in Identity Center by DisplayName. | Can't assign the permission set to the group. |
| `aws_ssoadmin_permission_set.cross_cloud_permission_set` | 1 | Defines the role users get: `CrossCloud-TestUser-ViewOnly`, 1-hour session (PT1H, the default since `session_duration` isn't set). Identity Center turns it into IAM role `AWSReservedSSO_CrossCloud-TestUser-ViewOnly_*` in the account. | No role to assume. |
| `aws_ssoadmin_managed_policy_attachment.cross_cloud_managed_policy_attachment` | 1 | Attaches AWS-managed `job-function/ViewOnlyAccess`, so users can list and describe resources but not read data or change anything. | An empty role that can do nothing. |
| `aws_ssoadmin_account_assignment.cross_cloud_account_assignment` | 1 | Binds **group + permission set + account** (`target_type = AWS_ACCOUNT`, account from `data.aws_caller_identity.current`). `depends_on` the policy attachment, so the role is never provisioned empty. | The account doesn't appear in the users' access portal. |

### Access: GCP Workforce Identity Federation (`gcp-entra-registration.tf`)

| Resource | Count | Responsibility | If it were missing |
|---|---|---|---|
| `azuread_application.gcp_entra_registration` | 1 | The Entra side of the OIDC trust. Single-tenant, redirect URI = the pool's `signin-callback`, ID token issuance on, `group_membership_claims = SecurityGroup` so tokens include group IDs. | GCP has nobody to ask "who is this user?" |
| `azuread_service_principal.gcp_entra_registration_sp` | 1 | Makes the app usable in this tenant: users sign in and consent against it. (The first sign-in hits code 65001, consent; after that, 0.) | App registration exists but can't issue tokens to users. |
| `google_iam_workforce_pool_provider.gcp_entra_registration_provider` | 1 | The GCP side of the trust: provider `entra-oidc` in existing pool `willocks`. Trusts issuer `login.microsoftonline.com/<tenant>/v2.0` + the app's client ID. ID_TOKEN flow, no client secret. Maps `preferred_username` → `google.subject`, `groups` → `google.groups`. | Federated sign-in URL fails. Nothing maps Entra users to GCP principals. |
| `google_project_iam_member.gcp_entra_registration_member` | 1 | Grants `roles/browser` on `theowaf-class7-5-kevinwillocks` to `principalSet://…/willocks/group/<Entra group object id>`. Non-authoritative (`_member`), so existing owner bindings are untouched. | Users sign in but see no projects. |

### Plumbing (`versions.tf`, `variables.tf`, `outputs.tf`)

| Block | Responsibility |
|---|---|
| `terraform { required_providers }` | Pins aws ~>6.0, azuread ~>3.0, google ~>7.0, random ~>3.0 (lock file holds exact versions). |
| `provider "aws"` + `locals.cross_cloud_tags` | Region us-east-1. `default_tags` stamps Project/Application `CrossCloudTestUsers`, Environment `SEIR` on every taggable AWS resource. |
| `provider "azuread"` | Pins the tenant (`entra_tenant_id`). |
| `google` provider | No explicit block. It uses gcloud ADC credentials, and every Google resource sets its own project and location. |
| `data.aws_caller_identity.current` | Supplies the account ID for the assignment, so it's never hard-coded. |
| `variable "managed_users"` | `map(object)` of users. `for_each` over it creates the password, user and membership per key. Adding a user = one tfvars entry. |
| `output "managed_users"` | Per-user name/title/**password**, `sensitive = true`. Read with `terraform output -json managed_users \| jq -r '.<user>.password'`. |

---

## Pre-existing pieces this depends on (not managed here)

Terraform only **references** these. `terraform destroy` leaves them alone.

| Piece | Where | Role |
|---|---|---|
| Entra group `AWS_Balerica_ReadOnly` (975bffe6-…) | Entra | The access group for both clouds |
| AWS enterprise app + SCIM provisioning | Entra → AWS | Copies users and group into Identity Center (~40 min cycle, or provision-on-demand) |
| IAM Identity Center `ssoins-7223e73cd6c754d8` / store `d-9066667d3b` | AWS Org `o-f78gibjue1` | Hosts the permission set and access portal |
| IdC group `AWS_Balerica_ReadOnly` (f418c488-…) | Identity Center | SCIM-created mirror of the Entra group |
| Workforce pool `willocks` | GCP org 805531827328 | Container for the `entra-oidc` provider |
| APIs `sts` + `cloudresourcemanager` | GCP project | Enabled by Claude in Gate 0 |

---

## Sign-in URLs

- **AWS:** `https://d-9066667d3b.awsapps.com/start`
- **GCP:** `https://auth.cloud.google/signin/locations/global/workforcePools/willocks/providers/entra-oidc?continueUrl=https://console.cloud.google/`

## Folder layout

```
crosscloud-test-users/
├── README.md              ← this file
├── entra-user-setup/      ← student Terraform (tfvars/state/plans git-ignored)
├── qos/precheck.sh        ← fmt / validate / tflint / checkov / secret scan (runs on a temp copy)
├── .tflint.hcl            ← lint rulesets used by precheck
└── evidence/              ← gate reports + screenshots (see evidence/README.md)
```

## Teardown

`cd entra-user-setup && terraform destroy`: expect **22 to destroy**. Side effects: SCIM disables the users in Identity Center, and Entra keeps the deleted users for 30 days (soft delete). The pre-existing pieces above stay.
