# Runs offline against a mocked provider and a fake project output:
#   terraform test
# Tests run in the "default" workspace, so project_name is "default" here.
mock_provider "mongodbatlas" {}

override_data {
  target = data.terraform_remote_state.project
  values = {
    outputs = {
      project = {
        org            = "prod"
        project_id     = "111111111111111111111111"
        cloud_provider = "AWS"
        region         = "US_EAST_1"
        tags           = { environment = "prod" }
      }
    }
  }
}

variables {
  org_credentials = { prod = { client_id = "id", client_secret = "secret" } }
  project_name    = "default"
}

run "uses_project_output_and_scaling" {
  command = apply

  variables {
    clusters = {
      "orders" = {
        instance_size        = "M30"
        compute_auto_scaling = { max_instance_size = "M60" }
        analytics            = {}
        backup_policy = {
          reference_hour_of_day = 2
          restore_window_days   = 7
          daily                 = { retention_value = 7 }
          weekly                = [{ frequency_interval = 1, retention_value = 4 }]
        }
      }
      "events" = { instance_size = "M50", shards = 2 }
    }
  }

  assert {
    condition     = mongodbatlas_advanced_cluster.this["orders"].project_id == "111111111111111111111111"
    error_message = "project_id should come from the project stack."
  }

  assert {
    condition     = mongodbatlas_advanced_cluster.this["orders"].replication_specs[0].region_configs[0].auto_scaling.compute_min_instance_size == "M30"
    error_message = "Minimum size should default to instance_size."
  }

  assert {
    condition     = mongodbatlas_advanced_cluster.this["events"].cluster_type == "SHARDED" && length(mongodbatlas_advanced_cluster.this["events"].replication_specs) == 2
    error_message = "Expected a two-shard cluster."
  }

  assert {
    condition     = mongodbatlas_cloud_backup_schedule.this["orders"].reference_hour_of_day == 2 && !contains(keys(mongodbatlas_cloud_backup_schedule.this), "events")
    error_message = "Expected backup schedule only for clusters with backup_policy."
  }
}

run "rejects_small_sharded_cluster" {
  command = plan

  variables {
    clusters = { "bad" = { instance_size = "M10", shards = 2 } }
  }

  expect_failures = [var.clusters]
}

run "blocks_wrong_workspace" {
  command = plan

  variables {
    project_name = "aws-prod"
    clusters     = {}
  }

  expect_failures = [terraform_data.workspace_guard]
}
