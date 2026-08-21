# ☁️ Azure **Data Factory** Terraform Module

> Provisions a hardened Azure Data Factory (`azurerm_data_factory`) with a managed virtual network, a managed identity, optional customer-managed-key encryption, optional Git integration, and global parameters. Targets `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D%201.12.0-7B42BC?logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure&logoColor=white)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](https://github.com/microsoftexpert/terraform-azurerm-data-factory)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](#-what-this-module-builds)
[![Resources](https://img.shields.io/badge/resources-1%20keystone%20%2B%205%20blocks-2E7D32)](#-what-this-module-builds)

---

## 🧩 Overview

This module manages a single Azure Data Factory as a composable building block:

- 🏭 One **`azurerm_data_factory`** keystone resource (named `this`).
- 🔒 **Managed virtual network** enabled by default, so Azure integration runtimes reach data stores through managed private endpoints rather than the public internet.
- 🚫 **Public network access disabled** by default; the caller opts in explicitly.
- 🪪 A **managed identity** (system-assigned by default) for credential-free authentication to data stores and key vaults.
- 🔑 **Customer-managed-key (CMK)** encryption wiring, exposed but inert until you supply a key.
- 🔗 Optional **GitHub** or **Azure DevOps (VSTS)** source-control integration for factory authoring (mutually exclusive).
- 🧮 **Global parameters** as a keyed map, one `global_parameter` block per entry.
- 🏷️ The universal `tags` + `timeouts` tail.

> 💡 **Why it matters:** A Data Factory is a data-plane orchestrator with broad reach into storage, databases, and key material. Shipping it private, inside a managed VNet, and with a managed identity by default means the empty call is already a defensible posture — every relaxation (public access, no managed VNet, embedded credentials) is a visible, reviewable opt-out rather than an accidental default.

## ❤️ Support this project

If this module saves you time, please consider supporting its ongoing maintenance:

- ⭐ **Star** the repository on GitHub
- 🤝 **Connect** on LinkedIn: [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee**: [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

This module owns only the factory. Datasets, linked services, pipelines, triggers, data flows, credentials, and integration runtimes are separate catalog modules that reference the factory by `id`. Cross-cutting concerns (CMK, private connectivity, diagnostics, RBAC) are composed from sibling modules.

```mermaid
flowchart LR
  rg["terraform-azurerm-resource-group"]
  uai["terraform-azurerm-user-assigned-identity"]
  kv["terraform-azurerm-key-vault"]
  df["terraform-azurerm-data-factory"]
  adf["azurerm_data_factory.this"]
  pe["terraform-azurerm-private-endpoint"]
  diag["terraform-azurerm-monitor-diagnostic-setting"]
  ra["terraform-azurerm-role-assignments"]
  ls["the provider's azurerm_data_factory_linked_service_* resources"]
  ds["the provider's azurerm_data_factory_dataset_* resources"]
  pl["terraform-azurerm-data-factory-pipeline"]

  rg -->|"resource_group_name"| df
  uai -->|"identity_ids / CMK identity"| df
  kv -->|"customer_managed_key_id"| df
  df -->|"creates"| adf
  adf -->|"id"| pe
  adf -->|"id"| diag
  adf -->|"scope"| ra
  adf -->|"data_factory_id"| ls
  adf -->|"data_factory_id"| ds
  adf -->|"data_factory_id"| pl

  classDef me fill:#0078D4,stroke:#004578,color:#fff;
  classDef keystone fill:#004578,stroke:#001d33,color:#fff;
  classDef sib fill:#eef2f7,stroke:#b8c4d0,color:#111;
  class df me;
  class adf keystone;
  class rg,uai,kv,pe,diag,ra,ls,ds,pl sib;
```

## 🧬 What this module builds

The keystone resource plus its optional nested blocks, driven entirely by typed inputs:

```mermaid
flowchart TB
  subgraph inputs["Inputs"]
    n["name / resource_group_name / location"]
    net["public_network_enabled = false / managed_virtual_network_enabled = true"]
    cmk["customer_managed_key_id / customer_managed_key_identity_id"]
    pv["purview_id"]
  end
  adf["azurerm_data_factory.this"]
  idb["identity { type, identity_ids }"]
  gh["github_configuration"]
  vsts["vsts_configuration"]
  gp["global_parameter (keyed map)"]
  subgraph outputs["Outputs"]
    oid["id"]
    onm["name"]
    opid["identity_principal_id"]
  end

  n -->|"required"| adf
  net -->|"secure defaults"| adf
  cmk -->|"optional CMK"| adf
  pv -->|"optional"| adf
  adf -->|"one of (mutually exclusive)"| gh
  adf -->|"one of (mutually exclusive)"| vsts
  adf -->|"embeds"| idb
  adf -->|"repeats"| gp
  adf -->|"emits"| oid
  adf -->|"emits"| onm
  adf -->|"emits"| opid

  classDef keystone fill:#004578,stroke:#001d33,color:#fff;
  classDef sib fill:#eef2f7,stroke:#b8c4d0,color:#111;
  class adf keystone;
  class n,net,cmk,pv,idb,gh,vsts,gp,oid,onm,opid sib;
```

**Resource inventory (`main.tf`):**

| Resource | Count | Role |
|---|---|---|
| `azurerm_data_factory.this` | 1 | Keystone factory |
| `identity` block | 0–1 | Managed identity (system-assigned by default) |
| `github_configuration` block | 0–1 | GitHub source-control integration |
| `vsts_configuration` block | 0–1 | Azure DevOps source-control integration |
| `global_parameter` block | 0–N | One per `global_parameters` entry |
| `timeouts` block | 0–1 | Optional operation timeouts |

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None in this module** — the caller configures `provider "azurerm" { features {} }`, auth, and subscription |

**Schema notes that bite** (verified against the live provider schema and the provider's documented behavior):

- `name` is **immutable and globally unique** — changing it forces a new factory. Name collisions across all of Azure fail at apply, not plan.
- `resource_group_name` and `location` are **force-new** — moving the factory to another resource group or region replaces it.
- `github_configuration` and `vsts_configuration` are **mutually exclusive** — a factory can be linked to only one repository. This module rejects setting both at plan time.
- `managed_virtual_network_enabled` is only meaningful in the factory's own region, and an **existing global integration runtime cannot switch** to a managed-VNet runtime (or back) — plan the managed VNet up front.
- `customer_managed_key_id` requires `customer_managed_key_identity_id` (a user-assigned identity) **and** that identity must be attached via the `identity` block with key wrap/unwrap access to the referenced key. This module enforces the identity-id requirement at plan time.
- `public_network_enabled = false` restricts the **self-hosted** integration runtime path; Azure and SSIS integration runtimes are not governed by this flag.

## 🔑 Required Azure RBAC Roles / Permissions

Least-privilege for the caller's identity performing the deployment:

- **`Data Factory Contributor`** on the target resource group (create/update the factory), **or** a custom role with `Microsoft.DataFactory/factories/*` at that scope.
- **`Contributor`** on the resource group is sufficient where a broader role is already granted.
- When supplying a customer-managed key: the referenced **user-assigned identity** needs **Key Vault Crypto Service Encryption User** (or `wrapKey`/`unwrapKey`/`get` key permissions) on the Key Vault key; the deployer needs permission to reference that identity.
- When associating Microsoft Purview: permission to link the Purview account (a `Contributor`/`Owner`-level grant on the Purview resource, or the delegated Purview role your organization uses).

## Azure Prerequisites

- An existing **resource group** in a supported US Azure region (this module does not create it).
- The **`Microsoft.DataFactory`** resource provider registered on the subscription; **`Microsoft.Network`** registered when using managed private endpoints or private connectivity.
- For CMK: an existing **Key Vault key** and a **user-assigned managed identity** with wrap/unwrap access to it.
- For Git integration: an existing **GitHub** or **Azure DevOps** repository and collaboration branch.
- The caller configures the `provider "azurerm" { features {} }` block, authentication, and subscription; this module declares none of these.

## 📁 Module Structure

```
terraform-azurerm-data-factory/
├── providers.tf     # required_version >= 1.12.0; azurerm ~> 4.0; no provider block
├── variables.tf     # deeply-typed object() schemas + tags/timeouts tail
├── main.tf          # keystone azurerm_data_factory.this; dynamic blocks + try()
├── outputs.tf       # id first, then name, then identity principal/tenant IDs
├── README.md        # this document
├── SCOPE.md         # the cross-module contract
├── LICENSE          # MIT
└── .gitignore       # canonical library ignore set
```

## ⚙️ Quick Start

The smallest real call — a private, managed-VNet factory with a system-assigned identity:

```hcl
provider "azurerm" {
  features {}
}

module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-analytics-prod"
  resource_group_name = "rg-analytics-prod"
  location            = "eastus"

  tags = {
    environment = "prod"
    workload    = "analytics"
  }
}
```

> ℹ️ The caller owns provider configuration, authentication, and the mandatory `features {}` block. Pin the module with `?ref=v1.0.0`, never a branch.

## 🔌 Cross-Module Contract

**Consumes:**

| Input | Type | Source |
|---|---|---|
| `resource_group_name` | `string` | `terraform-azurerm-resource-group` output `name` |
| `location` | `string` | caller / resource group `location` |
| `customer_managed_key_id` | `string` | `terraform-azurerm-key-vault` key output |
| `customer_managed_key_identity_id` | `string` | `terraform-azurerm-user-assigned-identity` output `id` |
| `identity.identity_ids[*]` | `string` | `terraform-azurerm-user-assigned-identity` output `id` |
| `purview_id` | `string` | a Microsoft Purview account resource ID |

**Emits** (the `id` first):

| Output | Description | Consumed by |
|---|---|---|
| `id` | Data Factory resource ID | dataset / linked-service / pipeline / trigger / integration-runtime modules, diagnostics, private endpoints, role assignments |
| `name` | Data Factory name | diagnostics / tagging conventions |
| `identity_principal_id` | System-assigned identity principal ID (or null) | role assignments granting the factory data-plane access |
| `identity_tenant_id` | Identity tenant ID (or null) | documentation / cross-tenant references |

## 📚 Example Library

The examples below reference existing resources by ID or name rather than creating them; this module owns only
its own resource. Those references are declared inputs:

```hcl
variable "network_subnet_ids" {
  description = "subnet ids of an existing network that these examples reference but do not create."
  type        = map(string)
}
```

The examples read the current tenant from the provider rather than hard-coding it.

```hcl
data "azurerm_client_config" "current" {}
```

<details><summary><strong>1 · Minimal secure factory (empty call)</strong></summary>

The defaults do the hardening: public access off, managed VNet on, system-assigned identity.

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-minimal-prod"
  resource_group_name = "rg-data-prod"
  location            = "eastus"
}
```

> 🔒 No public endpoint, no embedded credentials — this is the recommended baseline.
</details>

<details><summary><strong>2 · Allow public network access (opt-out)</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                   = "adf-public-dev"
  resource_group_name    = "rg-data-dev"
  location               = "eastus2"
  public_network_enabled = true
}
```

> ⚠️ Enabling public access exposes the self-hosted integration runtime path to the internet. Prefer a private endpoint instead.
</details>

<details><summary><strong>3 · Disable the managed virtual network (opt-out)</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                            = "adf-novnet-dev"
  resource_group_name             = "rg-data-dev"
  location                        = "westus2"
  managed_virtual_network_enabled = false
}
```

> ⚠️ Without the managed VNet you lose managed private endpoints and the data-exfiltration protection they provide. An existing global integration runtime cannot later switch into a managed VNet.
</details>

<details><summary><strong>4 · System-assigned identity (default, stated explicitly)</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-sysid-prod"
  resource_group_name = "rg-data-prod"
  location            = "eastus"

  identity = {
    type = "SystemAssigned"
  }
}
```

> 💡 Grant `identity_principal_id` data-plane access (for example on a Key Vault or Storage account) rather than storing connection secrets in linked services.
</details>

<details><summary><strong>5 · User-assigned identity</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-userid-prod"
  resource_group_name = "rg-data-prod"
  location            = "eastus"

  identity = {
    type         = "UserAssigned"
    identity_ids = [module.factory_identity.id]
  }
}
```

> ℹ️ `identity_ids` is required whenever `type` includes `UserAssigned`; the module rejects an empty list at plan time.
</details>

<details><summary><strong>6 · System + user-assigned identity</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-dualid-prod"
  resource_group_name = "rg-data-prod"
  location            = "eastus"

  identity = {
    type         = "SystemAssigned, UserAssigned"
    identity_ids = [module.factory_identity.id]
  }
}
```

> 💡 Use a system-assigned identity for RBAC on Azure resources and a user-assigned identity where a stable, pre-created principal is required (such as CMK access).
</details>

<details><summary><strong>7 · Customer-managed-key (CMK) encryption</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-cmk-prod"
  resource_group_name = "rg-data-prod"
  location            = "eastus"

  customer_managed_key_id          = module.key_vault.key_ids["adf-cmk"]
  customer_managed_key_identity_id = module.factory_identity.id

  identity = {
    type         = "UserAssigned"
    identity_ids = [module.factory_identity.id]
  }
}
```

> 🔒 The user-assigned identity must hold key wrap/unwrap access on the Key Vault key and must appear in `identity.identity_ids`. Omitting `customer_managed_key_identity_id` fails validation.
</details>

<details><summary><strong>8 · GitHub source-control integration</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-github-prod"
  resource_group_name = "rg-data-prod"
  location            = "eastus"

  github_configuration = {
    account_name       = "contoso-data"
    repository_name    = "adf-artifacts"
    branch_name        = "main"
    root_folder        = "/"
    publishing_enabled = false
  }
}
```

> ⚠️ `publishing_enabled = true` lets the collaboration branch publish to the live factory automatically — leave it off unless a reviewed CD process owns publishing.
</details>

<details><summary><strong>9 · Azure DevOps (VSTS) source-control integration</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-vsts-prod"
  resource_group_name = "rg-data-prod"
  location            = "eastus"

  vsts_configuration = {
    account_name    = "contoso"
    project_name    = "DataPlatform"
    repository_name = "adf-artifacts"
    branch_name     = "main"
    root_folder     = "/"
    tenant_id       = "00000000-0000-0000-0000-000000000000"
  }
}
```

> ⚠️ `github_configuration` and `vsts_configuration` are mutually exclusive — setting both fails validation.
</details>

<details><summary><strong>10 · Global parameters</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-params-prod"
  resource_group_name = "rg-data-prod"
  location            = "eastus"

  global_parameters = {
    environment = { name = "environment", type = "String", value = "prod" }
    batch_size  = { name = "batchSize", type = "Int", value = "5000" }
    enable_x    = { name = "enableFeatureX", type = "Bool", value = "true" }
  }
}
```

> ℹ️ Types are validated against `Array | Bool | Float | Int | Object | String`. Do not store secrets in global parameters — values are held in the factory definition in plain text.
</details>

<details><summary><strong>11 · Microsoft Purview association</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-purview-prod"
  resource_group_name = "rg-data-prod"
  location            = "eastus"

  purview_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-governance/providers/Microsoft.Purview/accounts/pv-contoso"
}
```

> 💡 Associating Purview pushes lineage and catalog metadata for factory assets; it does not change the factory's network posture.
</details>

<details><summary><strong>12 · Private access posture</strong></summary>

Keep public access off (the default) and reach the factory through a private endpoint composed from a sibling module.

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                            = "adf-private-prod"
  resource_group_name             = "rg-data-prod"
  location                        = "eastus"
  public_network_enabled          = false
  managed_virtual_network_enabled = true
}

module "data_factory_private_endpoint" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-endpoint.git?ref=v1.0.0"

  name                           = "pe-adf-private-prod"


  private_service_connection = {
    name                           = "pe-adf-private-prod-connection"
    private_connection_resource_id = module.data_factory.id
    subresource_names              = ["dataFactory"]
  }
  resource_group_name            = "rg-data-prod"
  location                       = "eastus"
  subnet_id                      = var.network_subnet_ids["endpoints"]
}
```

> 🔒 With `public_network_enabled = false`, private connectivity is the intended access path for the self-hosted integration runtime.
</details>

<details><summary><strong>13 · Tags and timeouts</strong></summary>

```hcl
module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-tagged-prod"
  resource_group_name = "rg-data-prod"
  location            = "eastus"

  tags = {
    environment = "prod"
    owner       = "data-platform"
    cost_center = "cc-4412"
  }

  timeouts = {
    create = "30m"
    update = "30m"
    delete = "30m"
  }
}
```

> ℹ️ Omitting `timeouts` uses the provider's own defaults.
</details>

<details><summary><strong>14 · Many factories with <code>for_each</code></strong></summary>

Instantiate the module per factory over a keyed map so adding or removing one never re-indexes the rest.

```hcl
locals {
  factories = {
    ingest    = { name = "adf-ingest-prod", location = "eastus" }
    transform = { name = "adf-transform-prod", location = "eastus2" }
    serve     = { name = "adf-serve-prod", location = "westus2" }
  }
}

module "data_factory" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"
  for_each = local.factories

  name                = each.value.name
  resource_group_name = "rg-data-prod"
  location            = each.value.location
}
```

> 💡 A managed VNet is regional; give each region-specific factory its own instance rather than sharing one across regions.
</details>

<details><summary><strong>15 · 🏗️ End-to-end composition</strong></summary>

Resource group + user-assigned identity + Key Vault CMK + this factory (managed VNet, CMK) + role assignment — sibling outputs wired into inputs.

```hcl
provider "azurerm" {
  features {}
}

module "resource_group" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"
  name     = "rg-analytics-prod"
  location = "eastus"
}

module "factory_identity" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-user-assigned-identity.git?ref=v1.0.0"
  name                = "id-adf-analytics-prod"
  resource_group_name = module.resource_group.name
  location            = module.resource_group.location
}

module "key_vault" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-key-vault.git?ref=v1.0.0"

  tenant_id = data.azurerm_client_config.current.tenant_id
  name                = "kv-adf-analytics"
  resource_group_name = module.resource_group.name
  location            = module.resource_group.location

  keys = {
    "adf-cmk" = { name = "adf-cmk", key_type = "RSA", key_size = 2048, key_opts = ["get", "unwrapKey", "wrapKey"] }
  }
}

module "data_factory" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-data-factory.git?ref=v1.0.0"

  name                = "adf-analytics-prod"
  resource_group_name = module.resource_group.name
  location            = module.resource_group.location

  managed_virtual_network_enabled = true
  public_network_enabled          = false

  identity = {
    type         = "SystemAssigned, UserAssigned"
    identity_ids = [module.factory_identity.id]
  }

  customer_managed_key_id          = module.key_vault.key_ids["adf-cmk"]
  customer_managed_key_identity_id = module.factory_identity.id

  global_parameters = {
    environment = { name = "environment", type = "String", value = "prod" }
  }

  tags = { environment = "prod", workload = "analytics" }
}

module "factory_rbac" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"

  scope = module.resource_group.id

  role_assignments = {
    "adf-blob-reader" = {
      scope                = module.resource_group.id
      role_definition_name = "Storage Blob Data Reader"
      principal_id         = module.data_factory.identity_principal_id
    }
  }
}
```

> 🔒 The factory authenticates to downstream data stores through its managed identity; `factory_rbac` grants that principal least-privilege access instead of embedding storage keys in linked services.
</details>

## 📥 Inputs

**Required**

| Name | Type | Description |
|---|---|---|
| `name` | `string` | Globally unique factory name (immutable). |
| `resource_group_name` | `string` | Existing resource group name (force-new). |
| `location` | `string` | Azure region (force-new). |

**Network & governance (secure defaults)**

| Name | Type | Default | Description |
|---|---|---|---|
| `public_network_enabled` | `bool` | `false` | Public internet reachability. |
| `managed_virtual_network_enabled` | `bool` | `true` | Managed VNet for exfiltration protection. |
| `purview_id` | `string` | `null` | Optional Microsoft Purview account association. |

**Encryption & identity**

| Name | Type | Default | Description |
|---|---|---|---|
| `customer_managed_key_id` | `string` | `null` | Key Vault key for CMK encryption. |
| `customer_managed_key_identity_id` | `string` | `null` | User-assigned identity accessing the CMK. |
| `identity` | `object` | `{ type = "SystemAssigned" }` | Managed identity block. |

**Authoring & parameters**

| Name | Type | Default | Description |
|---|---|---|---|
| `github_configuration` | `object` | `null` | GitHub source control (exclusive with VSTS). |
| `vsts_configuration` | `object` | `null` | Azure DevOps source control (exclusive with GitHub). |
| `global_parameters` | `map(object)` | `{}` | Keyed map of global parameters. |
| `tags` | `map(string)` | `{}` | Resource tags. |
| `timeouts` | `object` | `null` | Optional operation timeouts. |

<details><summary><strong>Full <code>object()</code> schemas</strong></summary>

```hcl
variable "identity" {
  type = object({
    type         = string # "SystemAssigned" | "UserAssigned" | "SystemAssigned, UserAssigned"
    identity_ids = optional(list(string))
  })
  default = { type = "SystemAssigned" }
}

variable "github_configuration" {
  type = object({
    account_name       = string
    branch_name        = string
    repository_name    = string
    root_folder        = string
    git_url            = optional(string)
    publishing_enabled = optional(bool)
  })
  default = null
}

variable "vsts_configuration" {
  type = object({
    account_name       = string
    branch_name        = string
    project_name       = string
    repository_name    = string
    root_folder        = string
    tenant_id          = string
    publishing_enabled = optional(bool)
  })
  default = null
}

variable "global_parameters" {
  type = map(object({
    name  = string
    type  = string # Array | Bool | Float | Int | Object | String
    value = string
  }))
  default = {}
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}
```
</details>

## 🧾 Outputs

| Output | Description | Notes |
|---|---|---|
| `id` | Data Factory resource ID | Emitted first; primary cross-module reference |
| `name` | Data Factory name | |
| `location` | Azure region, in the canonical form Azure uses. | Read from the resource, not `var.location`. |
| `resource_group_name` | Resource group holding the factory | Force-new. |
| `identity_principal_id` | System-assigned identity principal ID | `null` when no system-assigned identity |
| `identity_tenant_id` | Identity tenant ID | `null` when no identity configured |
| `identity_type` | The configured identity type | All THREE values are legal here — this resource uses the system-AND-user helper. |
| `identity_ids` | User-assigned identity Resource IDs | A prerequisite for a customer-managed key. |
| `public_network_enabled` | Factory endpoint reachable publicly | Module default `false`; provider default `true`. |
| `managed_virtual_network_enabled` | Azure IRs run inside a managed VNet | Module default `true` — the anti-exfiltration posture. |
| `disabling_managed_vnet_replaces_the_factory` | The managed VNet is on | **Turning it OFF replaces the whole factory.** See below. |
| `git_integration` | `GitHub`, `AzureDevOps`, or `None` | The two git blocks are mutually exclusive. |
| `definitions_exist_only_in_azure` | Live mode — no repository | Pipelines and datasets are lost if the factory is replaced. |
| `automated_publishing_enabled` | A merge can publish to the live factory | **On by provider default** when a git block is set. |
| `uses_customer_managed_key` | CMK encryption configured | |
| `customer_managed_key_is_versionless` | The key URI pins no version | Versionless follows rotation; a pinned version stops when disabled. |
| `cmk_cannot_be_reverted_through_this_module` | Constant `true` | Both CMK fields are Optional **and** Computed. |
| `purview_associated` | A Purview account is associated | Association alone reports no lineage — the identity needs a role too. |
| `global_parameter_count` / `global_parameter_names` | Global parameters, by their Azure names | Names come from `name`, not the map key, and must be unique. |
| `global_parameters_are_stored_in_plaintext` | Constant `true` | **Never put a secret in a global parameter.** |

> 🔴 **`managed_virtual_network_enabled` is force-new in ONE DIRECTION ONLY.** The provider carries a `ForceNewIfChange` in its `CustomizeDiff` whose predicate is `old && !new`: **enabling** the managed virtual network is an ordinary in-place update, while **disabling** it destroys and recreates the entire Data Factory — and every pipeline, dataset, linked service and trigger inside it that is not held in a Git repository or managed separately. Because the rule lives in `CustomizeDiff` it appears in neither the binary schema nor a `ForceNew` grep; it surfaces only as "forces replacement" in a plan, on a boolean a reader expects to flip freely.
>
> ⚠️ **Global parameter values are plain text.** They sit in the factory definition, are readable by anyone who can read the factory, and are exported into the Git repository when source control is enabled — so a secret placed there reaches version history as well as Terraform state. Nothing marks them sensitive at any layer. Use a linked service with a Key Vault reference instead.
>
> ⚠️ **A customer-managed key cannot be reverted here.** Both `customer_managed_key_id` and `customer_managed_key_identity_id` are `Optional` **and** `Computed`, so removing them from the configuration does not remove the key — Terraform adopts what Azure reports and shows no diff. The key can be changed; returning to Microsoft-managed encryption cannot be expressed through this module.

## 🧠 Architecture Notes

- **Immutability.** `name`, `resource_group_name`, and `location` force replacement. Treat the factory's placement and name as fixed; renames are new resources, and Azure destroys the old factory (and its live-mode artifacts) on replacement.
- **Global uniqueness.** `name` must be unique across all of Azure. A collision surfaces only at apply — pick a namespaced name.
- **Git is single-repo.** The `github_configuration` and `vsts_configuration` blocks are mutually exclusive; the module enforces this with a cross-variable validation. Switching from live mode to a repository, or between repositories, reconfigures authoring — coordinate with whoever owns published artifacts.
- **`publishing_enabled` is a supply-chain control.** Automated publishing from the collaboration branch to the live factory should be off unless a reviewed CD pipeline owns it; the module leaves it to the provider default and documents the risk.
- **CMK is a three-part contract.** A key ID, a user-assigned identity ID, and that identity present in `identity.identity_ids` with wrap/unwrap access must all line up. The module validates the identity-id requirement; the Key Vault access policy/RBAC grant is the caller's responsibility.
- **Managed VNet is regional and directional.** It only works in the factory's region, and an existing global integration runtime cannot move into (or out of) it. Decide before creating integration runtimes.
- **`for_each` key stability.** Global parameters use a keyed map so a rename of one parameter never re-indexes the others; keep keys stable across changes.
- **`features {}` dependence.** The provider will not initialize without a caller-side `provider "azurerm" { features {} }` block. That block is the root module's, never this module's.

## 🧱 Design Principles

The empty call produces the hardened factory; each relaxation is an explicit opt-out.

| Concern | Secure default (empty call) | Opt-out (caller types it) |
|---|---|---|
| Public network access | `public_network_enabled = false` | set to `true` |
| Managed virtual network | `managed_virtual_network_enabled = true` | set to `false` |
| Identity | `identity = { type = "SystemAssigned" }` (managed identity, no embedded credentials) | set `identity = null` or supply your own |
| Encryption at rest | Microsoft-managed key; CMK wiring exposed but inert | supply `customer_managed_key_id` (+ identity) |
| Git publishing | `publishing_enabled` left off (provider default) | set to `true` |
| Secrets in global parameters | not accepted (values are plain text) | — (use a linked-service secret reference instead) |

## 🚀 Runbook

Plan-only, offline validation — a human applies from CI:

```powershell
terraform init -backend=false
terraform validate
terraform fmt -check
```

- Pin the module with `?ref=v1.0.0` — never a branch.
- Never run `terraform apply` from a workstation; CI applies against real credentials.

## 🧪 Testing

The offline proof gate covers everything the type system can prove without touching Azure:

- `terraform init -backend=false` resolves the pinned provider with no backend.
- `terraform validate` proves the configuration is type-correct against the pinned provider schema — every `object()` typo, missing required field, and failed `validation {}` (identity type, global-parameter type, Git mutual exclusivity, CMK identity requirement) is caught here.
- `terraform fmt -check` enforces canonical formatting.

Only `terraform plan` (run by a human in CI against real credentials) exercises the ARM API — name uniqueness, RBAC, region availability, and CMK access are verified there.

## 💬 Example Output

```console
$ terraform output
id                    = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-analytics-prod/providers/Microsoft.DataFactory/factories/adf-analytics-prod"
name                  = "adf-analytics-prod"
identity_principal_id = "11111111-2222-3333-4444-555555555555"
identity_tenant_id    = "00000000-0000-0000-0000-000000000000"
```

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `A resource with the ID ... already exists` | `name` is not globally unique | Choose a namespaced, unique factory name |
| Plan wants to replace the factory | Changed `name`, `resource_group_name`, or `location` (all force-new) | Revert the change, or accept replacement in a maintenance window |
| `github_configuration and vsts_configuration are mutually exclusive` | Both Git blocks set | Keep only one source-control block |
| `customer_managed_key_identity_id must be provided when customer_managed_key_id is set` | CMK key supplied without its identity | Provide the user-assigned identity ID and add it to `identity.identity_ids` |
| CMK apply fails with a Key Vault access error | The user-assigned identity lacks wrap/unwrap on the key | Grant Key Vault Crypto Service Encryption User (or key wrap/unwrap) to the identity |
| `identity.identity_ids must contain at least one ...` | `type` includes `UserAssigned` but no IDs given | Supply at least one user-assigned identity ID |
| Integration runtime cannot join the managed VNet | An existing global runtime cannot switch into a managed VNet | Create a new managed-VNet integration runtime instead of moving the global one |
| Self-hosted IR cannot reach the factory | `public_network_enabled = false` without private connectivity | Compose a private endpoint against this module's `id` |

## 🔗 Related Docs

- [`azurerm_data_factory` resource](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/data_factory)
- [Azure Data Factory managed virtual network](https://learn.microsoft.com/azure/data-factory/managed-virtual-network-private-endpoint)
- [Azure Private Link for Azure Data Factory](https://learn.microsoft.com/azure/data-factory/data-factory-private-link)
- [Secure your Azure Data Factory deployment](https://learn.microsoft.com/azure/data-factory/secure-your-azure-data-factory)
- Sibling modules: `terraform-azurerm-resource-group`, `terraform-azurerm-user-assigned-identity`, `terraform-azurerm-key-vault`, `terraform-azurerm-private-endpoint`, `terraform-azurerm-role-assignments`, and the Data Factory dataset / linked-service / pipeline / trigger / integration-runtime modules.
- This module's `SCOPE.md` — the cross-module contract.

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
