variable "org_id" {
  description = "Atlas organization ID."
  type        = string
}

variable "name" {
  description = "Atlas project name."
  type        = string
}

variable "tags" {
  description = "Tags applied to the project, and inherited by its clusters."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "cloud_provider" {
  description = "Cloud that hosts the clusters and the peered network: AWS, AZURE or GCP."
  type        = string

  validation {
    condition     = contains(["AWS", "AZURE", "GCP"], var.cloud_provider)
    error_message = "cloud_provider must be AWS, AZURE or GCP."
  }
}

variable "region" {
  description = "Atlas-style region name, e.g. US_EAST_1 (AWS), US_EAST_2 (Azure), CENTRAL_US (GCP)."
  type        = string
}

variable "atlas_cidr_block" {
  description = "CIDR for the Atlas-side network. Must not overlap the peered network, and cannot be changed once clusters or peering exist."
  type        = string

  validation {
    condition     = can(cidrhost(var.atlas_cidr_block, 0))
    error_message = "atlas_cidr_block must be a valid CIDR, e.g. 10.8.0.0/21."
  }
}

variable "peering" {
  description = "Your side of the peering. Set exactly one of aws, azure or gcp, matching cloud_provider."
  type = object({
    network_cidr = string # CIDR of your VPC/VNet; also added to the IP access list

    aws = optional(object({
      account_id = string
      vpc_id     = string
      region     = string # AWS-style, e.g. us-east-1
    }))

    azure = optional(object({
      directory_id        = string
      subscription_id     = string
      resource_group_name = string
      vnet_name           = string
    }))

    gcp = optional(object({
      project_id   = string
      network_name = string
    }))
  })

  validation {
    condition = (
      (var.peering.aws != null) == (var.cloud_provider == "AWS") &&
      (var.peering.azure != null) == (var.cloud_provider == "AZURE") &&
      (var.peering.gcp != null) == (var.cloud_provider == "GCP")
    )
    error_message = "peering must contain only the block that matches cloud_provider (aws, azure or gcp)."
  }

  validation {
    condition     = can(cidrhost(var.peering.network_cidr, 0))
    error_message = "peering.network_cidr must be a valid CIDR."
  }
}

variable "ip_access_list" {
  description = "Extra CIDRs allowed to connect, as CIDR => comment. The peered network is always included."
  type        = map(string)
  default     = {}
  nullable    = false
}
