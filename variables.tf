# ---------------------------------------------------------------------------
# Primary identity
# ---------------------------------------------------------------------------

variable "name" {
  description = <<-EOT
    Name of the Data Factory. Globally unique across Azure, 3-63 characters, letters,
    digits and hyphens only.

    The provider's regex is stricter than the prose usually given for it:
    `^[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*$` permits single hyphens BETWEEN alphanumeric runs
    and nothing else - so a leading hyphen, a trailing hyphen and CONSECUTIVE hyphens
    are all refused, which "may contain hyphens" does not convey. It applies no length
    limit at all; the 3-63 bound is Azure's and is mirrored here.

    Force-new. A rename destroys and recreates the factory, and with it every pipeline,
    dataset, linked service and trigger the factory contains that is not managed
    elsewhere in Terraform. Where the factory is Git-integrated the definitions survive
    in the repository, which is the strongest practical argument for enabling
    `github_configuration` or `vsts_configuration` before anything is built.
  EOT
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*$", var.name))
    error_message = "name must be alphanumeric with single hyphens between alphanumeric runs, mirroring the provider's own regex. A leading or trailing hyphen, consecutive hyphens, underscores and dots are all refused."
  }

  validation {
    condition     = length(var.name) >= 3 && length(var.name) <= 63
    error_message = "name must be between 3 and 63 characters. The provider's regex enforces no length limit, so without this check an out-of-range name would reach Azure."
  }
}

# ---------------------------------------------------------------------------
# Required placement
# ---------------------------------------------------------------------------

variable "resource_group_name" {
  description = <<-EOT
    Name of the resource group in which to create the Data Factory. This module does not
    create the resource group; supply the name of an existing one, so a composition can
    wire one group into many modules.

    Force-new, through the provider's shared resource-group-name helper rather than the
    factory's own schema, so it does not appear in a grep of the resource file. Moving
    the factory between groups replaces it, with the same blast radius as a rename.

    Pass the name, not the resource group's Resource ID.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.resource_group_name)) > 0 && length(var.resource_group_name) <= 90
    error_message = "resource_group_name must be a non-empty resource group NAME of at most 90 characters."
  }

  validation {
    condition     = !startswith(var.resource_group_name, "/")
    error_message = "resource_group_name must be the resource group's NAME, not its Resource ID."
  }
}

variable "location" {
  description = <<-EOT
    Azure region for the Data Factory (for example "eastus", "eastus2", "westus2",
    "centralus"). Force-new.

    The region is where the factory's own metadata lives and where its Azure integration
    runtime runs by default - but a factory can reach data stores in other regions, and
    an Azure integration runtime can be given a different region explicitly. The managed
    virtual network, when enabled, is created in the factory's region.

    Worth knowing for a data-residency question: the factory's metadata region is fixed
    here and cannot be moved, while where the data is actually PROCESSED depends on the
    integration runtime handling each activity. The two are separate decisions and only
    the first is made by this argument.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.location)) > 0
    error_message = "location must be a non-empty Azure region name, for example \"eastus2\"."
  }

  validation {
    condition     = !can(regex("/", var.location))
    error_message = "location must be a region name such as \"eastus2\", not a Resource ID or a path."
  }
}

# ---------------------------------------------------------------------------
# Network exposure (secure by default)
# ---------------------------------------------------------------------------

variable "public_network_enabled" {
  description = <<-EOT
    Whether the Data Factory is reachable over the public internet. Defaults to false
    (private). When false, reach the service through a private endpoint composed with
    a sibling module; note that disabling public access applies to the self-hosted
    integration runtime, not to Azure or SSIS integration runtimes.
    Opt-out: set to true to allow public network access.
  EOT
  type        = bool
  default     = false
}

variable "managed_virtual_network_enabled" {
  description = <<-EOT
    Whether the Data Factory provisions a managed virtual network. Defaults to true so
    that Azure integration runtimes run inside a managed VNet and reach data stores
    through managed private endpoints, protecting against data exfiltration. An
    existing global integration runtime cannot switch to a managed VNet runtime and
    vice versa. Opt-out: set to false to disable the managed virtual network.

    FORCE-NEW IN ONE DIRECTION ONLY, and nothing in the schema says so. The provider
    carries a `ForceNewIfChange` in its `CustomizeDiff` whose predicate is
    `old && !new` - so ENABLING the managed virtual network is an ordinary in-place
    update, while DISABLING it destroys and recreates the entire Data Factory. Turning a
    security feature off therefore costs the factory and everything in it that is not
    held in a Git repository or managed separately.

    Because the rule lives in `CustomizeDiff` rather than the schema, it appears neither
    in the binary schema nor in a `ForceNew` grep, and it surfaces only in the plan -
    which is exactly where a reader skims past "forces replacement" on a boolean they
    expected to flip freely. `disabling_managed_vnet_replaces_the_factory` reports the
    exposure.
  EOT
  type        = bool
  default     = true
}

variable "purview_id" {
  description = <<-EOT
    Optional Resource ID of a Microsoft Purview account to associate with the Data
    Factory for data governance and cataloging. Defaults to null (no association).

    The provider validates this as a Purview ACCOUNT id - not a collection, not a
    Purview portal URL - so the value must end in
    `/providers/Microsoft.Purview/accounts/<name>`.

    Associating the account is only half of the integration: the factory's managed
    identity also needs a Purview data-curator role assignment before lineage is
    actually reported, and that is a sibling role-assignment module rather than anything
    this resource does. A factory associated with Purview but not granted that role
    reports no lineage and raises no error - the association simply produces nothing.
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.purview_id == null ? true : can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Purview/accounts/[^/]+$", var.purview_id))
    error_message = "purview_id must be a full Purview ACCOUNT Resource ID ending in /providers/Microsoft.Purview/accounts/<name>. A collection id or a portal URL is refused by the provider."
  }
}

# ---------------------------------------------------------------------------
# Customer-managed key (CMK) — exposed but off unless a key is supplied
# ---------------------------------------------------------------------------

variable "customer_managed_key_id" {
  description = <<-EOT
    Optional Key Vault key ID used to encrypt the Data Factory with a customer-managed
    key. Defaults to null, in which case data is encrypted with a Microsoft-managed
    key. When set, customer_managed_key_identity_id must also be provided, that
    user-assigned identity must be attached via the identity block, and it must hold
    key wrap/unwrap permissions on the referenced key.
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.customer_managed_key_id == null || var.customer_managed_key_identity_id != null
    error_message = "customer_managed_key_identity_id must be provided when customer_managed_key_id is set (a user-assigned identity with key wrap/unwrap access). The provider enforces this only AT CREATION, from a CustomizeDiff, because the field is Optional+Computed and an update adopts the value already in state - so this check is stricter than the provider on the update path, deliberately: a configuration that names a CMK should name the identity that reaches it."
  }

  validation {
    condition = var.customer_managed_key_id == null ? true : can(regex(
      "^https://[^/]+/keys/[^/]+(/[^/]+)?$", var.customer_managed_key_id
    ))
    error_message = "customer_managed_key_id must be a Key Vault KEY URI such as https://<vault>.vault.azure.net/keys/<key> - optionally with a version. The provider validates it as a nested Key Vault item of type KEY, so a secret or certificate URI is refused, and a Resource ID is not a key URI."
  }
}

variable "customer_managed_key_identity_id" {
  description = <<-EOT
    Optional Resource ID of the user-assigned managed identity used to reach the
    customer-managed key. Defaults to null. Required when `customer_managed_key_id` is
    set, and the same identity must also appear in `identity.identity_ids` - naming it
    here does not attach it to the factory.

    A Resource ID, not a client GUID: the provider validates it with the shared
    user-assigned-identity ID check. (Some other resources in this library take a client
    GUID in a field with a nearly identical name, so it is worth reading each one.)

    Both this field and `customer_managed_key_id` are `Optional` AND `Computed`, which
    has a consequence worth knowing: removing either from the configuration does not
    remove the customer-managed key. Terraform adopts whatever Azure reports and shows
    no diff, so a CMK cannot be reverted to Microsoft-managed encryption through this
    module - only by changing the key, or by replacing the factory.
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.customer_managed_key_identity_id == null ? true : can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]ManagedIdentity/userAssignedIdentities/[^/]+$", var.customer_managed_key_identity_id))
    error_message = "customer_managed_key_identity_id must be a full user-assigned identity Resource ID ending in /providers/Microsoft.ManagedIdentity/userAssignedIdentities/<name>, mirroring the provider's own check. A client GUID is not accepted here."
  }

  validation {
    condition = var.customer_managed_key_identity_id == null ? true : (
      var.identity == null ? false : contains(coalesce(var.identity.identity_ids, []), var.customer_managed_key_identity_id)
    )
    error_message = "the identity named by customer_managed_key_identity_id must also appear in identity.identity_ids - naming it for the key does not attach it to the factory, and Azure cannot use an identity the factory does not have."
  }
}

# ---------------------------------------------------------------------------
# Managed identity (system-assigned by default)
# ---------------------------------------------------------------------------

variable "identity" {
  description = <<-EOT
    Managed identity for the Data Factory. Defaults to a system-assigned identity so
    downstream authentication uses a managed identity rather than embedded credentials.
      type         = "SystemAssigned" | "UserAssigned" | "SystemAssigned, UserAssigned"
      identity_ids = list of user-assigned identity resource IDs
                     (required when type includes "UserAssigned"; ignored otherwise)
    A user-assigned identity is required when using a customer-managed key. Set to null
    to omit the identity block entirely.
  EOT
  type = object({
    type         = string
    identity_ids = optional(list(string))
  })
  default = {
    type = "SystemAssigned"
  }

  validation {
    condition     = var.identity == null ? true : contains(["SystemAssigned", "UserAssigned", "SystemAssigned, UserAssigned"], var.identity.type)
    error_message = "identity.type must be one of: SystemAssigned, UserAssigned, \"SystemAssigned, UserAssigned\"."
  }

  validation {
    condition     = var.identity == null ? true : (contains(["UserAssigned", "SystemAssigned, UserAssigned"], var.identity.type) ? try(length(var.identity.identity_ids), 0) > 0 : true)
    error_message = "identity.identity_ids must contain at least one user-assigned identity ID when identity.type includes \"UserAssigned\"."
  }
}

# ---------------------------------------------------------------------------
# Git integration (github_configuration and vsts_configuration are mutually exclusive)
# ---------------------------------------------------------------------------

variable "github_configuration" {
  description = <<-EOT
    Optional GitHub source-control integration for factory authoring. Defaults to null
    (Data Factory live mode, no repository). Mutually exclusive with vsts_configuration;
    set at most one.
      account_name       = GitHub organization or account name (required)
      branch_name        = collaboration branch (required)
      repository_name    = repository name (required)
      root_folder        = repository root folder for factory resources, e.g. "/" (required)
      git_url            = optional GitHub Enterprise URL (public GitHub if omitted)
      publishing_enabled = whether automated publishing to the factory is enabled;
                           defaults to the provider default. Review the security
                           implications before enabling automated publishing.
  EOT
  type = object({
    account_name       = string
    branch_name        = string
    repository_name    = string
    root_folder        = string
    git_url            = optional(string)
    publishing_enabled = optional(bool)
  })
  default = null

  validation {
    condition     = !(var.github_configuration != null && var.vsts_configuration != null)
    error_message = "github_configuration and vsts_configuration are mutually exclusive; set at most one. The provider marks them ConflictsWith, which the binary schema does not carry."
  }

  validation {
    condition = var.github_configuration == null ? true : alltrue([
      for v in [var.github_configuration.account_name, var.github_configuration.branch_name,
      var.github_configuration.repository_name, var.github_configuration.root_folder] :
      length(trimspace(v)) > 0
    ])
    error_message = "github_configuration account_name, branch_name, repository_name and root_folder must all be non-empty - the provider applies a StringIsNotEmpty check to each."
  }

  validation {
    condition     = var.github_configuration == null ? true : startswith(var.github_configuration.root_folder, "/")
    error_message = "github_configuration root_folder is a repository path and must begin with \"/\" - use \"/\" for the repository root. The provider checks only that it is non-empty, so a bare folder name is accepted here and misplaces every factory resource in the repository."
  }
}

variable "vsts_configuration" {
  description = <<-EOT
    Optional Azure DevOps (VSTS) source-control integration for factory authoring.
    Defaults to null (Data Factory live mode, no repository). Mutually exclusive with
    github_configuration; set at most one.
      account_name       = Azure DevOps organization name (required)
      branch_name        = collaboration branch (required)
      project_name       = Azure DevOps project name (required)
      repository_name    = repository name (required)
      root_folder        = repository root folder for factory resources, e.g. "/" (required)
      tenant_id          = Entra ID tenant ID of the Azure DevOps organization (required)
      publishing_enabled = whether automated publishing to the factory is enabled.
                           The PROVIDER's default is true, so omitting it enables
                           automated publishing rather than disabling it.

    `publishing_enabled = true` means a merge to the collaboration branch can publish
    to the live factory. That makes the repository's branch protection part of this
    factory's change control, and it is the provider's default - so leaving the field
    out is a decision, not a deferral.

    `tenant_id` is the Entra ID tenant of the Azure DevOps organization and is validated
    as a UUID. It is not the subscription id and not the factory's own tenant when the
    DevOps organization belongs to another directory.
  EOT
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

  validation {
    condition = var.vsts_configuration == null ? true : alltrue([
      for v in [var.vsts_configuration.account_name, var.vsts_configuration.branch_name,
        var.vsts_configuration.project_name, var.vsts_configuration.repository_name,
      var.vsts_configuration.root_folder] :
      length(trimspace(v)) > 0
    ])
    error_message = "vsts_configuration account_name, branch_name, project_name, repository_name and root_folder must all be non-empty - the provider applies a StringIsNotEmpty check to each."
  }

  validation {
    condition     = var.vsts_configuration == null ? true : can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", var.vsts_configuration.tenant_id))
    error_message = "vsts_configuration.tenant_id must be a UUID - the Entra ID tenant of the Azure DevOps organization, which is not necessarily the tenant the factory itself lives in. The provider validates it with IsUUID."
  }

  validation {
    condition     = var.vsts_configuration == null ? true : startswith(var.vsts_configuration.root_folder, "/")
    error_message = "vsts_configuration root_folder is a repository path and must begin with \"/\" - use \"/\" for the repository root."
  }
}

# ---------------------------------------------------------------------------
# Global parameters (keyed map -> one global_parameter block per entry)
# ---------------------------------------------------------------------------

variable "global_parameters" {
  description = <<-EOT
    Global parameters exposed to every pipeline in the factory, as a keyed map so that
    adding or removing one parameter never re-indexes the rest. The map key is a stable
    identifier of your choosing; the block name is taken from each entry's name field.
      name  = parameter name (required)
      type  = one of: Array | Bool | Float | Int | Object | String (required)
      value = parameter value as a string (required)
    Defaults to {} (no global parameters).

    DO NOT PLACE SECRETS HERE. Global parameter values are stored in the factory
    definition in plain text, are readable by anyone who can read the factory, and are
    committed to the Git repository when source control is enabled - so a secret placed
    here ends up in version history as well as in state. Use a linked service with a Key
    Vault reference instead.

    The map key is a stable identifier of your choosing and does not reach Azure; the
    parameter's actual name comes from each entry's `name` field. Those names must be
    unique across the factory - the provider raises a bare "duplicate parameter name"
    from its expand helper at APPLY, with nothing to say which entry is at fault, so this
    module checks it at `terraform validate` instead.

    `value` is a string in this module regardless of `type`: the provider takes a string
    and marshals it according to the declared type, so an `Int` parameter is written
    `value = "5"` and an `Object` as a JSON string. A value that does not parse as its
    declared type fails at apply, and nothing offline can catch it.
  EOT
  type = map(object({
    name  = string
    type  = string
    value = string
  }))
  default = {}

  validation {
    condition     = alltrue([for gp in values(var.global_parameters) : contains(["Array", "Bool", "Float", "Int", "Object", "String"], gp.type)])
    error_message = "Each global_parameters entry's type must be exactly one of Array, Bool, Float, Int, Object or String (case-sensitive), matching the API's enum."
  }

  validation {
    condition     = alltrue([for gp in values(var.global_parameters) : length(trimspace(gp.name)) > 0 && length(trimspace(gp.value)) > 0])
    error_message = "each global_parameters entry needs a non-empty name and a non-empty value - the provider applies a StringIsNotEmpty check to both."
  }

  validation {
    condition     = length(distinct([for gp in values(var.global_parameters) : gp.name])) == length(var.global_parameters)
    error_message = "global_parameters names must be unique across the factory. The provider raises a bare \"duplicate parameter name\" from its expand helper at apply, without saying which entry is at fault; two map entries sharing a name is the usual cause."
  }
}

# ---------------------------------------------------------------------------
# Universal tail
# ---------------------------------------------------------------------------

variable "tags" {
  description = <<-EOT
    Tags to apply to the Data Factory.

    They apply to the factory resource only. Pipelines, datasets, linked services and
    triggers inside it are not ARM resources with their own tags, so nothing within the
    factory can be attributed or costed separately - the factory is the smallest unit
    tag-based governance can see.

    The provider validates these with its shared helper: at most 50 tags, a key of at
    most 512 characters and a value of at most 256. That helper does not require
    lower-case keys, so "Environment" and "environment" are two distinct tags.
  EOT
  type        = map(string)
  default     = {}

  validation {
    condition     = length(var.tags) <= 50
    error_message = "tags accepts at most 50 entries, the limit the provider's shared tag validator applies to every ARM resource."
  }

  validation {
    condition     = alltrue([for k, v in var.tags : length(k) <= 512 && length(v) <= 256])
    error_message = "each tag key must be at most 512 characters and each tag value at most 256 characters."
  }
}

variable "timeouts" {
  description = <<-EOT
    Optional create/read/update/delete timeouts (for example "30m"). Defaults to null,
    in which case the provider's own defaults apply.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null

  validation {
    condition = var.timeouts == null ? true : alltrue([
      for t in [var.timeouts.create, var.timeouts.read, var.timeouts.update, var.timeouts.delete] :
      t == null ? true : can(regex("^[0-9]+(ns|us|ms|s|m|h)$", t))
    ])
    error_message = "each timeouts value must be a Go-style duration such as \"30m\", \"1h\" or \"90s\". A bare number is not accepted."
  }
}
