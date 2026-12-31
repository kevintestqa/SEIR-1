terraform {
  required_version = ">= 1.6"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.0" }
    azuread = { source = "hashicorp/azuread", version = "~> 3.0" }
    random  = { source = "hashicorp/random", version = "~> 3.0" }
    tls     = { source = "hashicorp/tls", version = "~> 4.0" }
  }
}
provider "azurerm" {
  features {}                                 # required, even when empty
  subscription_id = var.azure_subscription_id # required in azurerm 4.x
}
provider "azuread" {
  tenant_id = var.entra_tenant_id
}