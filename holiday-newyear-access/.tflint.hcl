# Lint config for qos/precheck.sh. This homework is Azure-only (azurerm + azuread).
# Core Terraform rules: unused declarations, missing version constraints, naming.
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}
# azurerm rules: catches invalid VM sizes, images, regions before apply.
plugin "azurerm" {
  enabled = true
  version = "0.28.0"
  source  = "github.com/terraform-linters/tflint-ruleset-azurerm"
}
