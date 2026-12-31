# Runs offline against a mocked provider:
#   terraform test
mock_provider "mongodbatlas" {}

run "aws_project" {
  command = apply

  module {
    source = "../modules/atlas-project"
  }

  variables {
    org_id           = "000000000000000000000000"
    name             = "aws-prod"
    cloud_provider   = "AWS"
    region           = "US_EAST_1"
    atlas_cidr_block = "10.8.0.0/21"
    peering = {
      network_cidr = "10.0.0.0/16"
      aws = {
        account_id = "123456789012"
        vpc_id     = "vpc-0123456789abcdef0"
        region     = "us-east-1"
      }
    }
  }

  assert {
    condition     = output.peering.aws_connection_id != null
    error_message = "Expected an AWS peering connection ID."
  }
}

run "azure_project" {
  command = apply

  module {
    source = "../modules/atlas-project"
  }

  variables {
    org_id           = "000000000000000000000000"
    name             = "azure-prod"
    cloud_provider   = "AZURE"
    region           = "US_EAST_2"
    atlas_cidr_block = "10.9.0.0/21"
    peering = {
      network_cidr = "10.1.0.0/16"
      azure = {
        directory_id        = "00000000-0000-0000-0000-000000000000"
        subscription_id     = "00000000-0000-0000-0000-000000000000"
        resource_group_name = "my-resource-group"
        vnet_name           = "my-vnet"
      }
    }
  }

  assert {
    condition     = output.peering.cloud_provider == "AZURE"
    error_message = "Expected an Azure project."
  }
}

run "gcp_project" {
  command = apply

  module {
    source = "../modules/atlas-project"
  }

  variables {
    org_id           = "000000000000000000000000"
    name             = "gcp-dev"
    cloud_provider   = "GCP"
    region           = "CENTRAL_US"
    atlas_cidr_block = "10.64.0.0/18"
    peering = {
      network_cidr = "10.2.0.0/16"
      gcp = {
        project_id   = "my-gcp-project"
        network_name = "default"
      }
    }
  }

  assert {
    condition     = output.peering.atlas_gcp_project_id != null
    error_message = "Expected GCP project and Atlas GCP project ID."
  }
}

run "rejects_mismatched_peering" {
  command = plan

  module {
    source = "../modules/atlas-project"
  }

  variables {
    org_id           = "000000000000000000000000"
    name             = "bad"
    cloud_provider   = "AWS"
    region           = "US_EAST_1"
    atlas_cidr_block = "10.8.0.0/21"
    peering = {
      network_cidr = "10.0.0.0/16"
      gcp          = { project_id = "p", network_name = "default" }
    }
  }

  expect_failures = [var.peering]
}

run "blocks_wrong_workspace" {
  command = plan

  variables {
    org_credentials  = { prod = { client_id = "id", client_secret = "secret" } }
    orgs             = { prod = "000000000000000000000001" }
    org              = "prod"
    name             = "aws-prod"
    cloud_provider   = "AWS"
    region           = "US_EAST_1"
    atlas_cidr_block = "10.8.0.0/21"
    peering = {
      network_cidr = "10.0.0.0/16"
      aws = {
        account_id = "123456789012"
        vpc_id     = "vpc-0123456789abcdef0"
        region     = "us-east-1"
      }
    }
  }

  expect_failures = [terraform_data.workspace_guard]
}

run "rejects_unknown_org" {
  command = plan

  variables {
    org_credentials  = { prod = { client_id = "id", client_secret = "secret" } }
    orgs             = { prod = "000000000000000000000001" }
    org              = "staging"
    name             = "default"
    cloud_provider   = "AWS"
    region           = "US_EAST_1"
    atlas_cidr_block = "10.8.0.0/21"
    peering = {
      network_cidr = "10.0.0.0/16"
      aws = {
        account_id = "123456789012"
        vpc_id     = "vpc-0123456789abcdef0"
        region     = "us-east-1"
      }
    }
  }

  expect_failures = [var.org, terraform_data.workspace_guard]
}
