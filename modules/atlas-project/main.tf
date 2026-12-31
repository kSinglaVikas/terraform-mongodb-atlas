# 1. Project
resource "mongodbatlas_project" "this" {
  org_id = var.org_id
  name   = var.name
  tags   = var.tags
}

# 2. Atlas-side network
resource "mongodbatlas_network_container" "this" {
  project_id       = mongodbatlas_project.this.id
  provider_name    = var.cloud_provider
  atlas_cidr_block = var.atlas_cidr_block

  # Each cloud names the region differently; GCP networks are not regional.
  region_name = var.cloud_provider == "AWS" ? var.region : null
  region      = var.cloud_provider == "AZURE" ? var.region : null
}

# 3. Peering request. AWS and GCP must then be completed from your cloud account.
resource "mongodbatlas_network_peering" "this" {
  project_id    = mongodbatlas_project.this.id
  container_id  = mongodbatlas_network_container.this.container_id
  provider_name = var.cloud_provider

  # AWS
  aws_account_id         = try(var.peering.aws.account_id, null)
  vpc_id                 = try(var.peering.aws.vpc_id, null)
  accepter_region_name   = try(var.peering.aws.region, null)
  route_table_cidr_block = var.cloud_provider == "AWS" ? var.peering.network_cidr : null

  # Azure
  azure_directory_id    = try(var.peering.azure.directory_id, null)
  azure_subscription_id = try(var.peering.azure.subscription_id, null)
  resource_group_name   = try(var.peering.azure.resource_group_name, null)
  vnet_name             = try(var.peering.azure.vnet_name, null)

  # GCP
  gcp_project_id = try(var.peering.gcp.project_id, null)
  network_name   = try(var.peering.gcp.network_name, null)
}

resource "mongodbatlas_project_ip_access_list" "this" {
  for_each = merge(var.ip_access_list, { (var.peering.network_cidr) = "Peered network" })

  project_id = mongodbatlas_project.this.id
  cidr_block = each.key
  comment    = each.value
}
