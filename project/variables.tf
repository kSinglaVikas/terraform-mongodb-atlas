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

variable "orgs" {
  description = "Map of friendly org names to Atlas organization IDs (set once in common.auto.tfvars)."
  type        = map(string)
}

variable "org" {
  description = "Key from var.orgs identifying which Atlas organization this project belongs to."
  type        = string

  validation {
    condition     = contains(keys(var.orgs), var.org)
    error_message = "org must be one of the keys defined in var.orgs."
  }

  validation {
    condition     = contains(keys(var.org_credentials), var.org)
    error_message = "org must have matching credentials in TF_VAR_org_credentials."
  }
}

variable "name" {
  description = "Atlas project name. Must match the active Terraform workspace."
  type        = string
}

variable "cloud_provider" {
  description = "Cloud that hosts the clusters and the peered network: AWS, AZURE or GCP."
  type        = string
}

variable "region" {
  description = "Atlas-style region name, e.g. US_EAST_1 (AWS), US_EAST_2 (Azure), CENTRAL_US (GCP)."
  type        = string
}

variable "atlas_cidr_block" {
  description = "CIDR for the Atlas-side network."
  type        = string
}

variable "tags" {
  description = "Tags applied to the project, and inherited by its clusters."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "ip_access_list" {
  description = "Extra CIDRs allowed to connect, as CIDR => comment."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "peering" {
  description = "Your side of the peering. Set exactly one of aws, azure or gcp, matching cloud_provider."
  type = object({
    network_cidr = string
    aws = optional(object({
      account_id = string
      vpc_id     = string
      region     = string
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
}
