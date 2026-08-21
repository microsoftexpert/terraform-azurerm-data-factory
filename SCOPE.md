# SCOPE — terraform-azurerm-data-factory

## Design intent
Manage a single Azure Data Factory as a composable building block. The keystone `azurerm_data_factory` is named `this`; the module owns the factory itself and its inline concerns (managed identity, source-control integration, global parameters, customer-managed-key wiring). Datasets, linked services, pipelines, triggers, data flows, credentials, and integration runtimes are meaningful in their own right and belong to their own catalog modules that reference this factory by `id`. Secure by default: the empty call yields a private, managed-VNet factory with a managed identity, and every relaxation is an explicit caller opt-out.

## In scope
- `azurerm_data_factory.this` — single keystone.
- Inline blocks rendered from typed inputs: `identity` (managed identity, system-assigned by default), `github_configuration` / `vsts_configuration` (mutually exclusive source-control integration), `global_parameter` (one per `global_parameters` map entry), and `timeouts`.

## Out of scope / consumed by id
- The resource group (consumed via `resource_group_name`; this module does not create it).
- Datasets, linked services, pipelines, triggers, data flows, credentials, and integration runtimes — owned by their own catalog modules and wired to this factory via its `id` (as `data_factory_id`).
- Customer-managed key material — the Key Vault key and the user-assigned identity are owned by `terraform-azurerm-key-vault` and `terraform-azurerm-user-assigned-identity`; consumed here by `id`.
- Private connectivity — compose `terraform-azurerm-private-endpoint` / `terraform-azurerm-private-dns-zone` against this factory's `id`.
- Diagnostic settings — compose `terraform-azurerm-monitor-diagnostic-setting` against this factory's `id` and a Log Analytics workspace `id`.
- RBAC role assignments — compose `terraform-azurerm-role-assignments` at this factory's scope, or grant the factory's `identity_principal_id` least-privilege data-plane access.

## Consumes
| Input | Type | From |
|---|---|---|
| `resource_group_name` | `string` | `terraform-azurerm-resource-group` output `name` |
| `location` | `string` | caller / resource group `location` |
| `customer_managed_key_id` | `string` | `terraform-azurerm-key-vault` key output |
| `customer_managed_key_identity_id` | `string` | `terraform-azurerm-user-assigned-identity` output `id` |
| `identity.identity_ids[*]` | `string` | `terraform-azurerm-user-assigned-identity` output `id` |
| `purview_id` | `string` | a Microsoft Purview account resource ID |

## 🔑 Required Azure RBAC Roles / Permissions
- `Data Factory Contributor` on the target resource group (create/update the factory), or a custom role with `Microsoft.DataFactory/factories/*` at that scope; `Contributor` suffices where already granted.
- For a customer-managed key: the referenced user-assigned identity needs `Key Vault Crypto Service Encryption User` (or key `wrapKey`/`unwrapKey`/`get`) on the Key Vault key; the deployer needs permission to reference that identity.
- For a Microsoft Purview association: permission to link the Purview account.

## Azure Prerequisites
- An existing resource group in a supported US Azure region.
- The `Microsoft.DataFactory` resource provider registered on the subscription; `Microsoft.Network` registered when using managed private endpoints or private connectivity.
- For CMK: an existing Key Vault key and a user-assigned identity with wrap/unwrap access to it.
- For Git integration: an existing GitHub or Azure DevOps repository and collaboration branch.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription; the module declares none of these.

## Emits
| Output | Description | Consumed by |
|---|---|---|
| `id` | `azurerm_data_factory` resource ID (first) | dataset / linked-service / pipeline / trigger / integration-runtime modules, diagnostics, private endpoints, role assignments |
| `name` | `azurerm_data_factory` name | diagnostics / tagging |
| `location` | Azure region, in the canonical form Azure uses. | compositions placing dependent resources |
| `identity_principal_id` | system-assigned identity principal ID (or null) | role assignments granting the factory data-plane access |
| `identity_tenant_id` | identity tenant ID (or null) | documentation / cross-tenant references |

> No plaintext secret is emitted; any unavoidable secret output would be marked `sensitive = true`.

## Provider gotchas
- `name`, `resource_group_name`, and `location` are effectively immutable — changing any of them forces replacement. `name` must also be globally unique across Azure, which surfaces only at apply.
- `github_configuration` and `vsts_configuration` are mutually exclusive; a factory links to at most one repository. This module rejects both at plan time.
- `managed_virtual_network_enabled` is regional, and an existing global integration runtime cannot switch into (or out of) a managed VNet — plan the managed VNet before creating integration runtimes.
- `customer_managed_key_id` requires `customer_managed_key_identity_id`, and that identity must appear in `identity.identity_ids` with key wrap/unwrap access. This module enforces the identity-id requirement.
- `public_network_enabled = false` governs the self-hosted integration runtime path, not Azure or SSIS integration runtimes.
- The provider will not initialize without a caller-side `features {}` block; that is expected and belongs to the root module, not here.

## Design decisions
- Per this module suite's single-primary-resource convention, the keystone is named `this` and the factory's child artifacts (datasets, linked services, pipelines, triggers, integration runtimes) are deliberately left to sibling catalog modules and consumed by `id`, keeping this module composable.
- Per this suite's secure-by-default convention, the empty call produces a private, managed-VNet factory with a managed identity; each relaxation (public access, no managed VNet, disabled protections, embedded credentials) is an explicit caller opt-out.
- Global parameters use a keyed map so a key rename never re-indexes an unrelated parameter; closed enums (identity type, global-parameter type) are validated at plan time.
- These are this module suite's conventions; all argument facts are confirmed against the live provider schema.
