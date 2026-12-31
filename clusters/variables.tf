variable "org_credentials" {
  description = "Per-org Atlas credentials keyed by org name, passed via TF_VAR_org_credentials."
  type = map(object({
    client_id     = optional(string)
    client_secret = optional(string)
    public_key    = optional(string)
    private_key   = optional(string)
  }))
  sensitive = true
}

variable "project_name" {
  description = "Atlas project these clusters belong to. Must match the active workspace, and the project stack must already be applied."
  type        = string
}

variable "clusters" {
  description = "Clusters to create in the project, keyed by cluster name."
  type = map(object({
    # Size
    instance_size   = string              # M10, M30, M50, R40, ...
    node_count      = optional(number, 3) # electable nodes per shard: 3, 5 or 7
    read_only_nodes = optional(number, 0)
    shards          = optional(number) # leave unset for a replica set
    disk_size_gb    = optional(number)
    disk_iops       = optional(number)

    # Auto-scaling
    disk_auto_scaling = optional(bool, true)
    compute_auto_scaling = optional(object({
      max_instance_size = string
      min_instance_size = optional(string) # defaults to instance_size
    }))

    # Separate nodes for reporting workloads
    analytics = optional(object({
      node_count    = optional(number, 1)
      instance_size = optional(string) # defaults to the cluster's instance_size
      compute_auto_scaling = optional(object({
        max_instance_size = string
        min_instance_size = optional(string)
      }))
    }))

    # Operations
    mongodb_version           = optional(string)
    backup_enabled            = optional(bool, true)
    point_in_time_restore     = optional(bool, false)
    termination_protection    = optional(bool, true)
    oplog_min_retention_hours = optional(number)
    tags                      = optional(map(string), {}) # added to the project's tags

    # Optional cloud backup schedule (requires backup_enabled = true)
    backup_policy = optional(object({
      reference_hour_of_day    = optional(number, 0)
      reference_minute_of_hour = optional(number, 0)
      restore_window_days          = optional(number)
      hourly = optional(object({
        frequency_interval = number
        retention_value    = number
        retention_unit     = optional(string, "days")
      }))
      daily = optional(object({
        frequency_interval = optional(number, 1)
        retention_value    = number
        retention_unit     = optional(string, "days")
      }))
      weekly = optional(list(object({
        frequency_interval = number # 1=Sun .. 7=Sat
        retention_value    = number
        retention_unit     = optional(string, "weeks")
      })), [])
      monthly = optional(list(object({
        frequency_interval = number # 1..28 or 40 (last day of month)
        retention_value    = number
        retention_unit     = optional(string, "months")
      })), [])
      yearly = optional(list(object({
        frequency_interval = number # 1..12
        retention_value    = number
        retention_unit     = optional(string, "years")
      })), [])
    }))
  }))

  validation {
    condition     = alltrue([for c in var.clusters : can(regex("^[MR][1-9][0-9]+", c.instance_size))])
    error_message = "instance_size must be a dedicated tier (M10 or larger); network peering does not work with M0 or Flex."
  }

  validation {
    condition     = alltrue([for c in var.clusters : contains([3, 5, 7], c.node_count)])
    error_message = "node_count must be 3, 5 or 7."
  }

  validation {
    condition = alltrue([
      for c in var.clusters : c.shards == null ? true : c.shards >= 1 && try(tonumber(regex("[0-9]+", c.instance_size)) >= 30, false)
    ])
    error_message = "Sharded clusters need at least 1 shard and instance_size M30 or larger."
  }

  validation {
    condition     = alltrue([for c in var.clusters : c.backup_enabled || !c.point_in_time_restore])
    error_message = "point_in_time_restore requires backup_enabled."
  }

  validation {
    condition     = alltrue([for c in var.clusters : c.backup_enabled || c.backup_policy == null])
    error_message = "backup_policy requires backup_enabled."
  }
}
