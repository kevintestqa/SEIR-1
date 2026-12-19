# BAM 2/3 — identities for LLM / AI agents, one per job, least privilege. See ../AGENT-PERMISSIONS.md.
# Terraform creates identities and permissions only: no secrets. Credentials are attached at runtime,
# preferably as a federated (OIDC) credential so nothing long-lived is ever stored.

locals {
  agents = {
    observer = {
      description = "Read-only: Arc resource group health and Entra sign-in / audit logs."
      graph_roles = ["AuditLog.Read.All", "Directory.Read.All"]
    }
    operator = {
      description = "Run Commands on the Arc server only. No identity, access or other machines."
      graph_roles = []
    }
    provisioner = {
      description = "Create users and manage Arc login group membership, inside one Administrative Unit only."
      graph_roles = []
    }
  }

  # Built-in Entra role template IDs (same in every tenant).
  user_administrator_role_id   = "fe930be7-5e62-47db-91af-98c3a49a38b1"
  groups_administrator_role_id = "fdd7a751-b60b-444a-984c-02652fe8fa1c"
}

data "azuread_client_config" "current" {}

data "azuread_application_published_app_ids" "well_known" {}

data "azuread_service_principal" "msgraph" {
  client_id = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]
}

#
# Identities
#

resource "azuread_application" "agent" {
  for_each = local.agents

  display_name     = "seir-agent-${each.key}"
  description      = each.value.description
  sign_in_audience = "AzureADMyOrg"
  owners           = [data.azuread_client_config.current.object_id]
  tags             = ["agent", "seir", "agent-${each.key}"]
  notes            = "AI agent identity. No interactive sign-in. Credentials attached at runtime only."

  dynamic "required_resource_access" {
    for_each = length(each.value.graph_roles) > 0 ? [1] : []

    content {
      resource_app_id = data.azuread_service_principal.msgraph.client_id

      dynamic "resource_access" {
        for_each = each.value.graph_roles

        content {
          id   = data.azuread_service_principal.msgraph.app_role_ids[resource_access.value]
          type = "Role"
        }
      }
    }
  }
}

resource "azuread_service_principal" "agent" {
  for_each = local.agents

  client_id = azuread_application.agent[each.key].client_id
  owners    = [data.azuread_client_config.current.object_id]
  tags      = ["agent", "seir", "agent-${each.key}"]
}

#
# Observer — read only
#

resource "azurerm_role_assignment" "observer_reader" {
  scope                = azurerm_resource_group.arc.id
  role_definition_name = "Reader"
  principal_id         = azuread_service_principal.agent["observer"].object_id
}

# Admin consent for the Graph application permissions declared above.
resource "azuread_app_role_assignment" "observer_graph" {
  for_each = toset(local.agents.observer.graph_roles)

  app_role_id         = data.azuread_service_principal.msgraph.app_role_ids[each.value]
  principal_object_id = azuread_service_principal.agent["observer"].object_id
  resource_object_id  = data.azuread_service_principal.msgraph.object_id
}

#
# Operator — Run Commands on one machine; no write/delete on the machine, no role assignments
#

resource "azurerm_role_definition" "arc_agent_operator" {
  name        = "SEIR Arc Agent Operator"
  scope       = azurerm_resource_group.arc.id
  description = "Run commands on Azure Arc machines. Cannot modify, delete or grant access to them."

  permissions {
    actions = [
      "Microsoft.HybridCompute/machines/read",
      "Microsoft.HybridCompute/machines/extensions/read",
      "Microsoft.HybridCompute/machines/runcommands/read",
      "Microsoft.HybridCompute/machines/runcommands/write",
      "Microsoft.HybridCompute/machines/runcommands/delete",
    ]
  }

  assignable_scopes = [azurerm_resource_group.arc.id]
}

resource "azurerm_role_assignment" "operator_machine" {
  count = var.enable_arc_config ? 1 : 0

  scope              = data.azurerm_arc_machine.vm[0].id
  role_definition_id = azurerm_role_definition.arc_agent_operator.role_definition_resource_id
  principal_id       = azuread_service_principal.agent["operator"].object_id
}

#
# Provisioner — admin roles that only apply inside one Administrative Unit
#

resource "azuread_administrative_unit" "agent_managed" {
  display_name = "SEIR Agent-Managed Users"
  description  = "Scope for the provisioner agent. Never add admin accounts here."
}

resource "azuread_administrative_unit_member" "managed_users" {
  for_each = azuread_user.managed

  administrative_unit_object_id = azuread_administrative_unit.agent_managed.object_id
  member_object_id              = each.value.object_id
}

resource "azuread_administrative_unit_member" "arc_login_group" {
  administrative_unit_object_id = azuread_administrative_unit.agent_managed.object_id
  member_object_id              = azuread_group.arc_login.object_id
}

resource "azuread_directory_role_assignment" "provisioner" {
  for_each = {
    user_admin   = local.user_administrator_role_id
    groups_admin = local.groups_administrator_role_id
  }

  role_id             = each.value
  principal_object_id = azuread_service_principal.agent["provisioner"].object_id
  directory_scope_id  = "/administrativeUnits/${azuread_administrative_unit.agent_managed.object_id}"
}
