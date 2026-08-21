output "id" {
  description = "The Azure Resource ID of the Data Factory. Consume this as data_factory_id in sibling dataset, linked-service, pipeline, trigger, and integration-runtime modules, and as scope for diagnostics, private endpoints, and role assignments."
  value       = azurerm_data_factory.this.id
}

output "name" {
  description = "The name of the Data Factory."
  value       = azurerm_data_factory.this.name
}


output "location" {
  description = "Azure region the resource is deployed in, in the canonical form Azure uses. Read from the resource rather than echoed back from var.location: the provider normalises region names, so a caller writing East US and a caller writing eastus both get eastus here. Emitted so a composition can place dependent resources in the same region without re-deriving it."
  value       = azurerm_data_factory.this.location
}
output "identity_principal_id" {
  description = "The principal ID of the Data Factory's system-assigned managed identity, or null when no system-assigned identity is configured. Grant this principal data-plane access (for example on a Key Vault or Storage account) instead of embedding credentials."
  value       = try(azurerm_data_factory.this.identity[0].principal_id, null)
}

output "identity_tenant_id" {
  description = "The tenant ID of the Data Factory's managed identity, or null when no identity is configured."
  value       = try(azurerm_data_factory.this.identity[0].tenant_id, null)
}

output "resource_group_name" {
  description = "The resource group holding the Data Factory. Force-new: moving the factory between groups replaces it and everything in it that is not held in a Git repository or managed separately."
  value       = azurerm_data_factory.this.resource_group_name
}

# ---------------------------------------------------------------------------
# Network posture
# ---------------------------------------------------------------------------

output "public_network_enabled" {
  description = "True when the Data Factory's own endpoint is reachable from the public internet. Stated positively. This module defaults it to false, inverting the provider's default of true. Note the scope: disabling public access governs the factory endpoint and the self-hosted integration runtime, not the Azure or SSIS integration runtimes, which reach data stores by their own paths."
  value       = var.public_network_enabled
}

output "managed_virtual_network_enabled" {
  description = "True when the factory provisions a managed virtual network, so Azure integration runtimes run inside it and reach data stores through managed private endpoints. This module defaults it to true - the anti-exfiltration posture - where the provider leaves it off."
  value       = var.managed_virtual_network_enabled
}

output "disabling_managed_vnet_replaces_the_factory" {
  description = <<-EOT
    True whenever the managed virtual network is enabled, because that is the state from
    which turning it OFF becomes destructive.

    The provider carries a `ForceNewIfChange` on `managed_virtual_network_enabled` whose
    predicate is `old && !new`: enabling the managed VNet is an ordinary in-place update,
    while DISABLING it destroys and recreates the whole Data Factory. Every pipeline,
    dataset, linked service and trigger inside it goes too, unless they live in a Git
    repository or are managed separately in Terraform.

    The rule lives in `CustomizeDiff`, so it appears in neither the binary schema nor a
    `ForceNew` grep, and it surfaces only as "forces replacement" in a plan - on a boolean
    a reader expects to flip freely.
  EOT
  value       = var.managed_virtual_network_enabled
}

# ---------------------------------------------------------------------------
# Source control
# ---------------------------------------------------------------------------

output "git_integration" {
  description = "Which source-control integration is configured: \"GitHub\", \"AzureDevOps\", or \"None\" for Data Factory live mode. The two are mutually exclusive in the provider. Live mode means the factory's definitions exist only in Azure, so a replacement of the factory - which several force-new fields can cause - loses them."
  value = (
    var.github_configuration != null ? "GitHub" :
    var.vsts_configuration != null ? "AzureDevOps" : "None"
  )
}

output "definitions_exist_only_in_azure" {
  description = <<-EOT
    True when no source-control integration is configured - Data Factory "live mode".

    In live mode the pipelines, datasets, linked services and triggers a team builds in
    the authoring UI exist only inside the factory resource. Terraform does not manage
    them, and several arguments here are force-new: the name, the resource group, the
    location, and turning the managed virtual network off. Any of those replaces the
    factory and takes the lot.

    Reported rather than refused, because live mode is a legitimate starting point. It is
    worth knowing that connecting a repository later exports what already exists, whereas
    a replacement before that does not.
  EOT
  value       = var.github_configuration == null && var.vsts_configuration == null
}

output "automated_publishing_enabled" {
  description = <<-EOT
    True when source control is configured and automated publishing is on - including
    when it is on by DEFAULT, which is the case that matters.

    The provider defaults `publishing_enabled` to **true** inside both git blocks, so
    omitting the field enables automated publishing rather than deferring the decision.
    That makes a merge to the collaboration branch capable of publishing to the live
    factory, which puts the repository's branch protection inside this factory's change
    control whether or not anyone chose it.
  EOT
  value = (
    var.github_configuration != null ? coalesce(var.github_configuration.publishing_enabled, true) :
    var.vsts_configuration != null ? coalesce(var.vsts_configuration.publishing_enabled, true) :
    false
  )
}

# ---------------------------------------------------------------------------
# Encryption and governance
# ---------------------------------------------------------------------------

output "uses_customer_managed_key" {
  description = "True when a customer-managed key is configured. The factory then encrypts with that key rather than a Microsoft-managed one, and its availability depends on the key remaining reachable and unexpired - a deleted or disabled key makes the factory unusable, which is the trade a CMK buys."
  value       = var.customer_managed_key_id != null
}

output "customer_managed_key_is_versionless" {
  description = <<-EOT
    True when the configured key URI names no version - the `.../keys/<name>` form rather
    than `.../keys/<name>/<version>`.

    The provider accepts either, because it validates the nested item with a
    version-agnostic check. The difference is operational and invisible afterwards: a
    versionless URI follows key rotation automatically, while a pinned version keeps
    working until that specific version is disabled and then stops, with no warning from
    Terraform because the configuration has not changed.

    Note that not every Azure resource agrees on this - some refuse a versionless key URI
    outright - so the correct form is a per-resource fact rather than a house convention.
  EOT
  value       = var.customer_managed_key_id == null ? false : !can(regex("^https://[^/]+/keys/[^/]+/[^/]+$", var.customer_managed_key_id))
}

output "cmk_cannot_be_reverted_through_this_module" {
  description = "Constant true. Both `customer_managed_key_id` and `customer_managed_key_identity_id` are Optional AND Computed in the provider, so removing them from the configuration does not remove the customer-managed key - Terraform adopts whatever Azure reports and shows no diff. A CMK can be changed to a different key, but returning the factory to Microsoft-managed encryption is not something this module can express."
  value       = true
}

output "purview_associated" {
  description = "True when a Microsoft Purview account is associated. Association is only half of the integration: the factory's managed identity also needs a Purview data-curator role assignment before any lineage is reported, and that is a sibling role-assignment module. An associated factory without that grant reports no lineage and raises no error."
  value       = var.purview_id != null
}

# ---------------------------------------------------------------------------
# Global parameters
# ---------------------------------------------------------------------------

output "global_parameter_count" {
  description = "The number of global parameters exposed to every pipeline in the factory. Emitted because the names must be unique across the factory and the provider reports a duplicate only as a bare \"duplicate parameter name\" at apply, without naming the entry."
  value       = length(var.global_parameters)
}

output "global_parameter_names" {
  description = "The parameter names as Azure sees them, sorted. These come from each entry's `name` field rather than the map key, which exists only for `for_each` stability and never reaches Azure - so the map key and the parameter name can differ, and it is the names that must be unique."
  value       = sort([for gp in values(var.global_parameters) : gp.name])
}

output "global_parameters_are_stored_in_plaintext" {
  description = <<-EOT
    Constant true. Global parameter values are stored in the factory definition in plain
    text, are readable by anyone who can read the factory, and are exported into the Git
    repository when source control is enabled - so a secret placed here reaches version
    history as well as Terraform state.

    Emitted as a constant because nothing marks these values sensitive at any layer: the
    provider does not, the portal does not, and a reviewer looking at a parameter called
    something innocuous has no signal at all. Use a linked service with a Key Vault
    reference for anything that must not be read.
  EOT
  value       = true
}

# ---------------------------------------------------------------------------
# Identity
# ---------------------------------------------------------------------------

output "identity_type" {
  description = "The configured managed identity type, or null when no identity block is set. This resource uses the provider's system-AND-user identity helper, so all three values - including the combined \"SystemAssigned, UserAssigned\" - are legal here, unlike several other resources in this library where only two are."
  value       = var.identity == null ? null : var.identity.type
}

output "identity_ids" {
  description = "The user-assigned identity Resource IDs attached to the factory, or an empty list. A user-assigned identity is a prerequisite for a customer-managed key, and the identity named by `customer_managed_key_identity_id` must appear in this list - naming it for the key does not attach it."
  value       = var.identity == null ? [] : coalesce(var.identity.identity_ids, [])
}
