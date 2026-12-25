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

    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }

    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = local.cross_cloud_tags
  }
}

provider "azuread" {
  tenant_id = var.entra_tenant_id
}

locals {
  cross_cloud_tags = {
    Project     = var.tag_project
    Environment = var.tag_environment
    Application = var.tag_application
  }
}

data "aws_caller_identity" "current" {}
