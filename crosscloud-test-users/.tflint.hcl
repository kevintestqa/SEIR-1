# =============================================================================
# .tflint.hcl  -  lint config used by qos/precheck.sh (Claude-owned QoS file)
# -----------------------------------------------------------------------------
# One ruleset per cloud this HW touches. Versions are pinned so lint results
# are reproducible between runs. `tflint --init` downloads the plugins into
# ~/.tflint.d (once). Install tflint itself with:
#   brew install terraform-linters/tap/tflint     (not in homebrew core)
# =============================================================================

# Core Terraform rules: unused declarations, missing required_providers /
# version constraints, deprecated syntax, naming conventions.
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

# Azure rules. The HW only uses the azuread provider (Entra users/apps), which
# has no dedicated ruleset - azurerm is kept for consistency with the other
# SEIR labs and costs nothing when no azurerm resources exist.
plugin "azurerm" {
  enabled = true
  version = "0.28.0"
  source  = "github.com/terraform-linters/tflint-ruleset-azurerm"
}

# GCP rules: catches invalid values (e.g. bad role names, machine types) that
# `terraform validate` lets through because they are only checked by the API.
plugin "google" {
  enabled = true
  version = "0.32.0"
  source  = "github.com/terraform-linters/tflint-ruleset-google"
}

# AWS rules: same idea for AWS (invalid ARNs/types/regions before apply).
plugin "aws" {
  enabled = true
  version = "0.40.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
