terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  # Gate 08 canonical tags. Resources that are NOT Balerica (the control
  # instance) override these keys explicitly.
  default_tags {
    tags = local.balerica_tags
  }
}

provider "azuread" {
  tenant_id = var.entra_tenant_id
}

locals {
  balerica_tags = {
    Project     = var.tag_project
    Environment = var.tag_environment
    Application = var.tag_application
  }
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
