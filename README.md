# MongoDB Atlas Terraform Templates

Reusable Terraform templates for provisioning MongoDB Atlas projects with VPC/VNet peering (AWS, Azure, or GCP) and managing clusters in a separate stack. Each project keeps its own **local** state file using Terraform workspaces.

## Repository Layout

```text
.
├── .env.example                 # Atlas credentials template (env vars)
├── modules/atlas-project/       # Reusable module: project, network container, peering, IP access list
├── project/                     # Stack 1: project + peering (one workspace per project)
│   ├── common.auto.tfvars.example  # Shared org_id loaded automatically across all workspaces
│   └── vars/                    # Per-project .tfvars examples (AWS, Azure, GCP)
└── clusters/                    # Stack 2: clusters only, reads project/ state output
    └── vars/                    # Per-project cluster .tfvars examples
```

## Prerequisites

- Terraform `>= 1.9`
- A MongoDB Atlas Service Account (or Programmatic API Key) with **Organization Project Creator** permissions.

## 1. One-Time Setup (Credentials & Org IDs)

Atlas Service Accounts are scoped to a single organization, so configure per-org credentials in `.env` via `TF_VAR_org_credentials` (keyed by org name, e.g. `prod`, `dev`). Terraform automatically picks the right credentials for each project's `org` (and `clusters/` inherits `org` from `project/`'s state):

```bash
cp .env.example .env
# Edit .env with your per-org client_id and client_secret under TF_VAR_org_credentials
set -a && source .env && set +a
```

Set your Atlas Organization IDs once in `project/common.auto.tfvars` as a map (`orgs = { prod = "...", dev = "..." }`). Terraform loads `*.auto.tfvars` automatically for every project workspace, and each project's `.tfvars` simply picks which org to use via `org = "prod"`:

```bash
cp project/common.auto.tfvars.example project/common.auto.tfvars
# Edit project/common.auto.tfvars with your org IDs
```

## 2. Create a Project & Peering (`project/`)

Pick the example matching your cloud and environment (`aws-prod` / `aws-dev` for AWS, `azure-prod` for Azure, `gcp-dev` for GCP):

```bash
cd project
cp vars/aws-prod.tfvars.example vars/aws-prod.tfvars
# Edit vars/aws-prod.tfvars

terraform init
terraform workspace select -or-create aws-prod
terraform plan  -var-file=vars/aws-prod.tfvars
terraform apply -var-file=vars/aws-prod.tfvars
```

### Complete Peering on Your Cloud Side

After `terraform apply`, check the `project` output for the IDs needed to finish peering:

- **AWS:** Accept the VPC peering request (`aws_connection_id`) in your AWS account and add a route table entry pointing `atlas_cidr_block` to the peering connection.
- **GCP:** Create the reciprocal VPC peering in GCP using `atlas_gcp_project_id` and `atlas_gcp_network`.
- **Azure:** Grant Atlas's service principal peering permissions on your VNet *before* running `terraform apply`.

## 3. Create Clusters (`clusters/`)

The `clusters/` stack reads `project_id`, `cloud_provider`, `region`, and `tags` directly from `project/`'s local state for the same workspace name.

```bash
cd ../clusters
cp vars/aws-prod.tfvars.example vars/aws-prod.tfvars
# Edit vars/aws-prod.tfvars

terraform init
terraform workspace select -or-create aws-prod
terraform plan  -var-file=vars/aws-prod.tfvars
terraform apply -var-file=vars/aws-prod.tfvars
```

## Adding Another Project

Repeat steps 2 and 3 with a new workspace name and `.tfvars` file (for example `azure-prod`). Each stack has a workspace guard that blocks `plan`/`apply` if your active workspace doesn't match the project name in the `.tfvars` file.

## 4. Destroy / Teardown

**Order matters:** Destroy `clusters/` first, then `project/` — the project cannot be deleted while clusters still exist in it.

Clusters default to `termination_protection = true`, so before destroying `clusters/`, set `termination_protection = false` on each cluster in `clusters/vars/<project>.tfvars` and apply once:

```bash
# In clusters/vars/aws-prod.tfvars, set for each cluster:
#   termination_protection = false
terraform apply -var-file=vars/aws-prod.tfvars
```

Then run (from the repo root, replacing `aws-prod` with your project/workspace name):

```bash
set -a && source .env && set +a

# 1. Destroy clusters first
cd clusters
terraform workspace select aws-prod
terraform destroy -var-file=vars/aws-prod.tfvars

# 2. Then destroy the project and peering
cd ../project
terraform workspace select aws-prod
terraform destroy -var-file=vars/aws-prod.tfvars

cd ..
```

> The workspace guard still applies on destroy — select the workspace matching the `.tfvars` file you pass. Afterwards, remove any cloud-side peering leftovers Terraform doesn't manage (e.g. the AWS route-table entry / accepted peering request, or the reciprocal GCP peering).

## Local State Notes

- State is stored locally at:
  - `project/terraform.tfstate.d/<project-name>/terraform.tfstate`
  - `clusters/terraform.tfstate.d/<project-name>/terraform.tfstate`
- Both `terraform.tfstate.d/` directories are gitignored—back them up if you manage real environments.

## Running Tests

Both stacks include offline tests using a mocked Atlas provider:

```bash
(cd project && terraform test)
(cd clusters && terraform test)
```

## License

Released under the [MIT License](LICENSE).
