# AI Agent Service Accounts — Permission Design (BAM 2)

Implemented in [`terraform/agents.tf`](terraform/agents.tf) (BAM 3).

An AI agent is an identity that acts unattended and can be steered by prompt injection or bad input.
Each one gets only what its job needs, in a scope where the worst case is acceptable.

## Principles

| Principle | How it is applied |
|---|---|
| One identity per agent and job | Three service principals (`seir-agent-observer`, `-operator`, `-provisioner`); no shared "AI account". |
| No interactive sign-in | Service principals only, never user accounts with passwords. |
| No standing secrets | Terraform creates no credentials. A federated (OIDC) credential is attached at runtime; a short-lived secret only if unavoidable. |
| Smallest scope | Azure roles at resource group / single machine, never subscription. Entra admin roles scoped to an Administrative Unit, never tenant-wide. |
| Read and write separated | The agent that observes cannot change anything; the agent that changes things cannot grant access. |
| No escalation paths | No agent holds Owner, User Access Administrator, `RoleManagement.*`, `Application.ReadWrite.All`, or any role that lets it widen its own access. |
| Tagged and owned | Every agent app/SP is tagged `agent`, `seir`, `agent-<name>` and owned by a named human. |

## The three agents

| | Observer | Operator | Provisioner |
|---|---|---|---|
| **Job** | Report server health and who signed in | Run commands / remediate on the Arc server | Onboard users and grant Arc server access |
| **Azure RBAC** | `Reader` on `SEIR-ARC-RG` | Custom `SEIR Arc Agent Operator` on the one Arc machine | — |
| **Entra / Graph** | App permissions `AuditLog.Read.All`, `Directory.Read.All` (both required by the sign-in logs API) | — | `User Administrator` + `Groups Administrator`, scoped to AU **SEIR Agent-Managed Users** |
| **Cannot** | Change anything | Modify/delete the machine, touch identity or access, reach other machines | Touch admins or users outside the AU, assign roles, manage apps |
| **Blast radius if hijacked** | Reads logs (data exposure) | Runs commands on one lab VM | Creates junk users or adds members to `SEIR_ARC_Users` (VM login only, no admin rights) |

### Custom role: SEIR Arc Agent Operator

```
Microsoft.HybridCompute/machines/read
Microsoft.HybridCompute/machines/extensions/read
Microsoft.HybridCompute/machines/runcommands/read
Microsoft.HybridCompute/machines/runcommands/write
Microsoft.HybridCompute/machines/runcommands/delete
```

Deliberately excluded: `machines/write`, `machines/delete`, `extensions/write` (installing an extension is
code execution with a persistent foothold), and anything under `Microsoft.Authorization`.
Note that Run Command executes as SYSTEM on the server — this is the most powerful agent on the box,
which is why it gets nothing in identity.

### Administrative Unit: SEIR Agent-Managed Users

Contains the Terraform-managed users (Link) and the `SEIR_ARC_Users` group. The provisioner's admin roles
apply only to these objects.

- **Never add an admin account to this AU.** User Administrator can reset passwords of members; an admin
  in the AU would be an escalation path.
- Groups Administrator on `SEIR_ARC_Users` lets the agent add *any* user to that group. That grants VM
  login (and puts the user under the MFA policy), not admin rights — accepted risk.

## Decisions

| # | Decision | Why |
|---|---|---|
| A1 | Three agents (read / operate / provision) instead of one | Separates blast radius; each audit trail maps to one job. |
| A2 | No credentials in Terraform (option A) | Keeps secrets out of state; the deliverable is permissions, not a running agent. |
| A3 | Provisioner uses AU-scoped directory roles, not Graph `User.ReadWrite.All` | `User.ReadWrite.All` is tenant-wide and includes admins; AU scoping is enforced by Entra. |
| A4 | Operator gets a custom role, not `Azure Connected Machine Resource Administrator` | The built-in role can delete machines and install extensions. |

## Known gaps

- **Conditional Access for workload identities** (restrict agent sign-in by location) requires a
  *Workload Identities Premium* license, not included in the P2 trial. Compensating control: the
  observer can read service principal sign-in logs; credentials stay short-lived or federated.
- No automated access review yet. Next step would be a scheduled review of every SP tagged `agent`.
