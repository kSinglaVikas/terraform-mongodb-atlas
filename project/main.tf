terraform {
  required_version = ">= 1.9"

  required_providers {
    mongodbatlas = {
      source  = "mongodb/mongodbatlas"
      version = "~> 2.23"
    }
  }
}

# Credentials are selected per-org from TF_VAR_org_credentials using var.org.
provider "mongodbatlas" {
  client_id     = try(var.org_credentials[var.org].client_id, null)
  client_secret = try(var.org_credentials[var.org].client_secret, null)
  public_key    = try(var.org_credentials[var.org].public_key, null)
  private_key   = try(var.org_credentials[var.org].private_key, null)
}

# Each project lives in its own local workspace (terraform.tfstate.d/<name>/terraform.tfstate).
# This guard stops you from applying one project's tfvars into another project's state.
resource "terraform_data" "workspace_guard" {
  lifecycle {
    precondition {
      condition     = terraform.workspace != "default" && terraform.workspace == var.name
      error_message = "Select the workspace for this project first: terraform workspace select -or-create ${var.name}"
    }
  }
}

module "project" {
  source = "../modules/atlas-project"

  org_id           = var.orgs[var.org]
  name             = var.name
  tags             = var.tags
  cloud_provider   = var.cloud_provider
  region           = var.region
  atlas_cidr_block = var.atlas_cidr_block
  peering          = var.peering
  ip_access_list   = var.ip_access_list

  depends_on = [terraform_data.workspace_guard]
}

# Read by the clusters stack.
output "project" {
  value = merge(module.project, { org = var.org })
}
