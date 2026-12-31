output "project_id" {
  value = mongodbatlas_project.this.id
}

output "cloud_provider" {
  value = var.cloud_provider
}

output "region" {
  value = var.region
}

output "tags" {
  value = var.tags
}

output "peering" {
  description = "Values needed to complete the peering from your cloud account."
  value = {
    cloud_provider   = var.cloud_provider
    atlas_cidr_block = var.atlas_cidr_block
    status           = var.cloud_provider == "AWS" ? mongodbatlas_network_peering.this.status_name : mongodbatlas_network_peering.this.status

    # AWS: the pcx-... ID to accept
    aws_connection_id = var.cloud_provider == "AWS" ? mongodbatlas_network_peering.this.connection_id : null

    # GCP: the project and network to peer back to
    atlas_gcp_project_id = var.cloud_provider == "GCP" ? mongodbatlas_network_peering.this.atlas_gcp_project_id : null
    atlas_gcp_network    = var.cloud_provider == "GCP" ? mongodbatlas_network_peering.this.atlas_vpc_name : null
  }
}
