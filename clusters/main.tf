terraform {
  required_version = ">= 1.9"

  required_providers {
    mongodbatlas = {
      source  = "mongodb/mongodbatlas"
      version = "~> 2.23"
    }
  }
}

# Credentials are selected per-org from TF_VAR_org_credentials using the project's org.
provider "mongodbatlas" {
  client_id     = try(var.org_credentials[local.project.org].client_id, null)
  client_secret = try(var.org_credentials[local.project.org].client_secret, null)
  public_key    = try(var.org_credentials[local.project.org].public_key, null)
  private_key   = try(var.org_credentials[local.project.org].private_key, null)
}

# Stops one project's tfvars from being applied to another project's state.
resource "terraform_data" "workspace_guard" {
  lifecycle {
    precondition {
      condition     = terraform.workspace == var.project_name
      error_message = "Select the workspace for this project first: terraform workspace select -or-create ${var.project_name}"
    }
  }
}

# Output of the project stack for the same project.
data "terraform_remote_state" "project" {
  backend   = "local"
  workspace = var.project_name

  config = {
    workspace_dir = "${path.module}/../project/terraform.tfstate.d"
  }
}

locals {
  project = data.terraform_remote_state.project.outputs.project
}

resource "mongodbatlas_advanced_cluster" "this" {
  for_each = var.clusters

  project_id                     = local.project.project_id
  name                           = each.key
  cluster_type                   = each.value.shards == null ? "REPLICASET" : "SHARDED"
  mongo_db_major_version         = each.value.mongodb_version
  backup_enabled                 = each.value.backup_enabled
  pit_enabled                    = each.value.point_in_time_restore
  termination_protection_enabled = each.value.termination_protection
  tags                           = merge(local.project.tags, each.value.tags)

  # Stops auto-scaling from showing up as drift on instance and disk size.
  use_effective_fields = true

  advanced_configuration = each.value.oplog_min_retention_hours == null ? null : {
    oplog_min_retention_hours = each.value.oplog_min_retention_hours
  }

  # One entry per shard; a replica set has exactly one.
  replication_specs = [
    for _ in range(coalesce(each.value.shards, 1)) : {
      region_configs = [{
        provider_name = local.project.cloud_provider
        region_name   = local.project.region
        priority      = 7

        electable_specs = {
          instance_size = each.value.instance_size
          node_count    = each.value.node_count
          disk_size_gb  = each.value.disk_size_gb
          disk_iops     = each.value.disk_iops
        }

        read_only_specs = each.value.read_only_nodes == 0 ? null : {
          instance_size = each.value.instance_size
          node_count    = each.value.read_only_nodes
          disk_size_gb  = each.value.disk_size_gb
          disk_iops     = each.value.disk_iops
        }

        analytics_specs = each.value.analytics == null ? null : {
          instance_size = coalesce(each.value.analytics.instance_size, each.value.instance_size)
          node_count    = each.value.analytics.node_count
          disk_size_gb  = each.value.disk_size_gb
        }

        auto_scaling = {
          disk_gb_enabled            = each.value.disk_auto_scaling
          compute_enabled            = each.value.compute_auto_scaling != null
          compute_scale_down_enabled = each.value.compute_auto_scaling != null
          compute_max_instance_size  = try(each.value.compute_auto_scaling.max_instance_size, null)
          compute_min_instance_size = each.value.compute_auto_scaling == null ? null : coalesce(
            each.value.compute_auto_scaling.min_instance_size,
            each.value.instance_size,
          )
        }

        analytics_auto_scaling = each.value.analytics == null ? null : {
          disk_gb_enabled            = each.value.disk_auto_scaling
          compute_enabled            = each.value.analytics.compute_auto_scaling != null
          compute_scale_down_enabled = each.value.analytics.compute_auto_scaling != null
          compute_max_instance_size  = try(each.value.analytics.compute_auto_scaling.max_instance_size, null)
          compute_min_instance_size = each.value.analytics.compute_auto_scaling == null ? null : coalesce(
            each.value.analytics.compute_auto_scaling.min_instance_size,
            each.value.analytics.instance_size,
            each.value.instance_size,
          )
        }
      }]
    }
  ]
}

resource "mongodbatlas_cloud_backup_schedule" "this" {
  for_each = {
    for name, c in var.clusters : name => c.backup_policy
    if c.backup_policy != null
  }

  project_id               = local.project.project_id
  cluster_name             = mongodbatlas_advanced_cluster.this[each.key].name
  reference_hour_of_day    = each.value.reference_hour_of_day
  reference_minute_of_hour = each.value.reference_minute_of_hour
  restore_window_days      = each.value.restore_window_days

  dynamic "policy_item_hourly" {
    for_each = each.value.hourly == null ? [] : [each.value.hourly]
    content {
      frequency_interval = policy_item_hourly.value.frequency_interval
      retention_unit     = policy_item_hourly.value.retention_unit
      retention_value    = policy_item_hourly.value.retention_value
    }
  }

  dynamic "policy_item_daily" {
    for_each = each.value.daily == null ? [] : [each.value.daily]
    content {
      frequency_interval = policy_item_daily.value.frequency_interval
      retention_unit     = policy_item_daily.value.retention_unit
      retention_value    = policy_item_daily.value.retention_value
    }
  }

  dynamic "policy_item_weekly" {
    for_each = each.value.weekly
    content {
      frequency_interval = policy_item_weekly.value.frequency_interval
      retention_unit     = policy_item_weekly.value.retention_unit
      retention_value    = policy_item_weekly.value.retention_value
    }
  }

  dynamic "policy_item_monthly" {
    for_each = each.value.monthly
    content {
      frequency_interval = policy_item_monthly.value.frequency_interval
      retention_unit     = policy_item_monthly.value.retention_unit
      retention_value    = policy_item_monthly.value.retention_value
    }
  }

  dynamic "policy_item_yearly" {
    for_each = each.value.yearly
    content {
      frequency_interval = policy_item_yearly.value.frequency_interval
      retention_unit     = policy_item_yearly.value.retention_unit
      retention_value    = policy_item_yearly.value.retention_value
    }
  }
}

output "clusters" {
  description = "Connection strings by cluster name. private_srv can stay empty until the peering is active."
  value = {
    for name, c in mongodbatlas_advanced_cluster.this : name => {
      standard_srv = c.connection_strings.standard_srv
      private_srv  = c.connection_strings.private_srv
    }
  }
}
