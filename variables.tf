variable "stack_hci_cluster_id" {
  type        = string
  description = <<-EOT
    The Resource ID of the Azure Local (Azure Stack HCI) instance this deployment configures. Required and force-new.

    THE NATURAL SOURCE IS `terraform-azurerm-stack-hci-cluster`'s `id` output. The ARM type is
    `Microsoft.AzureStackHCI/clusters`.

    **THREE PLAUSIBLE WRONG VALUES ARE REJECTED BY NAME BELOW**: a custom location (what five sibling modules take, and
    something this deployment **creates** rather than consumes), an Azure Arc machine ID (those belong in
    `arc_resource_ids`), and the cluster's `arcSettings/default` child (what the extension module takes).
  EOT

  validation {
    condition     = !can(regex("(?i)/providers/Microsoft[.]ExtendedLocation/customLocations/", trimspace(var.stack_hci_cluster_id)))
    error_message = "stack_hci_cluster_id is a CUSTOM LOCATION Resource ID. A custom location is not an input to this resource -- this deployment CREATES one, named by scale_unit.optional_service.custom_location. This argument takes the Azure Local instance: /providers/Microsoft.AzureStackHCI/clusters/<name>."
  }

  validation {
    condition     = !can(regex("(?i)/providers/Microsoft[.]HybridCompute/machines/", trimspace(var.stack_hci_cluster_id)))
    error_message = "stack_hci_cluster_id is an Azure Arc MACHINE Resource ID. Those belong in `arc_resource_ids`, one per node. This argument takes the Azure Local instance itself."
  }

  validation {
    condition     = !can(regex("(?i)/arcSettings/", trimspace(var.stack_hci_cluster_id)))
    error_message = "stack_hci_cluster_id includes an /arcSettings/ segment, so it is the cluster's ARC SETTING rather than the cluster. The Arc setting ID is what `terraform-azurerm-stack-hci-extension` takes; this argument takes the bare instance ID."
  }

  validation {
    condition     = can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]AzureStackHCI/clusters/[^/]+$", trimspace(var.stack_hci_cluster_id)))
    error_message = "stack_hci_cluster_id must be a full Azure Local instance Resource ID of the form /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.AzureStackHCI/clusters/<name>, anchored at both ends. NOTE the ARM namespace is still AzureStackHCI even though the product is now called Azure Local."
  }
}

variable "arc_resource_ids" {
  type        = list(string)
  description = <<-EOT
    The Azure Arc machine Resource IDs of the physical nodes that will form the cluster. Required and force-new.

      arc_resource_ids = [
        "/subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.HybridCompute/machines/azl-node-1",
        "/subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.HybridCompute/machines/azl-node-2",
      ]

    **THE ARM TYPE IS `Microsoft.HybridCompute/machines`, NOT `Microsoft.Compute/virtualMachines`.** These are physical
    machines in your own datacentre that were **registered with Azure Arc before any of this**; an Azure virtual
    machine's ID is the predictable wrong value and is rejected by name below.

    THESE MUST BE THE SAME MACHINES DESCRIBED IN `scale_unit.physical_node`, and **this module cannot check that they
    correspond**. The Arc IDs carry the machines' Arc-registration names; `physical_node` carries their cluster names
    and management addresses. Nothing here can confirm the two lists describe the same hardware, in the same order, or
    at all.

    **A REPEATED ID IS REJECTED**, because a node counted twice is not something a caller could have meant and Azure
    would be describing a cluster that does not exist.

    MICROSOFT REQUIRES EVERY MACHINE TO RUN THE SAME OS VERSION AND HAVE THE SAME NETWORK ADAPTER CONFIGURATION.
    Neither is visible from Azure, let alone from a plan.
  EOT

  validation {
    condition     = length(var.arc_resource_ids) > 0
    error_message = "arc_resource_ids must contain at least one Azure Arc machine ID. A deployment with no nodes is not a deployment."
  }

  validation {
    condition     = alltrue([for a in var.arc_resource_ids : !can(regex("(?i)/providers/Microsoft[.]Compute/virtualMachines/", trimspace(a)))])
    error_message = "an arc_resource_ids entry is an Azure VIRTUAL MACHINE Resource ID (Microsoft.Compute/virtualMachines). Azure Local nodes are physical machines registered with Azure Arc, so this list takes Microsoft.HybridCompute/machines IDs. An Azure VM cannot be an Azure Local node."
  }

  validation {
    condition     = alltrue([for a in var.arc_resource_ids : !can(regex("(?i)/providers/Microsoft[.]AzureStackHCI/", trimspace(a)))])
    error_message = "an arc_resource_ids entry is an Azure Local (Stack HCI) Resource ID -- most likely the instance's own, which belongs in `stack_hci_cluster_id`. This list takes the Arc machine IDs of the physical nodes."
  }

  validation {
    condition = alltrue([
      for a in var.arc_resource_ids :
      can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]HybridCompute/machines/[^/]+$", trimspace(a)))
    ])
    error_message = "every arc_resource_ids entry must be a full Azure Arc machine Resource ID of the form /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.HybridCompute/machines/<name>, anchored at both ends."
  }

  validation {
    condition     = length(distinct([for a in var.arc_resource_ids : lower(trimspace(a))])) == length(var.arc_resource_ids)
    error_message = "arc_resource_ids contains a duplicate. Each entry is one physical node, so a repeated ID describes a cluster that does not exist. NOTE the comparison is case-insensitive, because Azure Resource IDs are."
  }
}

variable "deployment_version" {
  type        = string
  description = <<-EOT
    The deployment template version, for example `10.0.0.0`. Required and force-new.

    **NAMED `deployment_version` BECAUSE THE PROVIDER'S ARGUMENT IS CALLED `version`, WHICH TERRAFORM RESERVES.**
    `source`, `version` and `providers` are `module`-block meta-arguments, so `variable "version"` is a hard parse
    error -- *"The variable name \"version\" is reserved due to its special meaning inside module blocks."* This was
    confirmed with a throwaway configuration rather than assumed. The value is passed through to the provider's
    `version` argument unchanged.

    THE PROVIDER PUBLISHES THE FORMAT: "a set of numbers separated by dots such as `10.0.0.0`". That is enforced below,
    because it is published and computable. What is **not** enforced is which versions exist -- a well-formed version
    that Azure does not recognise fails at apply.
  EOT

  validation {
    condition     = can(regex("^[0-9]+([.][0-9]+)+$", trimspace(var.deployment_version)))
    error_message = "deployment_version must be a set of numbers separated by dots, such as \"10.0.0.0\" -- the format the provider publishes. At least one dot is required, and no other characters are accepted."
  }

  validation {
    condition     = !startswith(lower(trimspace(var.deployment_version)), "v")
    error_message = "deployment_version must not begin with \"v\" -- write \"10.0.0.0\", not \"v10.0.0.0\". The leading v is a source-control habit; a deployment template version is a bare number."
  }
}

variable "scale_unit" {
  type = list(object({
    # --- identity and domain ---
    name_prefix                               = string
    domain_fqdn                               = string
    active_directory_organizational_unit_path = string
    secrets_location                          = string

    # --- security defaults, all optional booleans ---
    bitlocker_boot_volume_enabled   = optional(bool)
    bitlocker_data_volume_enabled   = optional(bool)
    credential_guard_enabled        = optional(bool)
    drift_control_enabled           = optional(bool)
    drtm_protection_enabled         = optional(bool)
    hvci_protection_enabled         = optional(bool)
    side_channel_mitigation_enabled = optional(bool)
    smb_cluster_encryption_enabled  = optional(bool)
    smb_signing_enabled             = optional(bool)
    wdac_enabled                    = optional(bool)

    # --- telemetry and residency ---
    episodic_data_upload_enabled  = optional(bool)
    eu_location_enabled           = optional(bool)
    streaming_data_client_enabled = optional(bool)

    # --- the cluster's own identity and witness (exactly one block) ---
    cluster = object({
      name                   = string
      azure_service_endpoint = string
      cloud_account_name     = string
      witness_type           = string
      witness_path           = string
    })

    # --- the custom location this deployment CREATES (exactly one block) ---
    optional_service = object({
      custom_location = string
    })

    # --- storage configuration mode (exactly one block) ---
    storage = object({
      configuration_mode = string
    })

    # --- the physical nodes (at least one) ---
    physical_node = list(object({
      name         = string
      ipv4_address = string
    }))

    # --- management networking (at least one) ---
    infrastructure_network = list(object({
      gateway      = string
      subnet_mask  = string
      dns_server   = list(string)
      dhcp_enabled = optional(bool)

      ip_pool = list(object({
        starting_address = string
        ending_address   = string
      }))
    }))

    # --- host networking (exactly one block) ---
    host_network = object({
      storage_auto_ip_enabled                 = optional(bool)
      storage_connectivity_switchless_enabled = optional(bool)

      intent = list(object({
        name         = string
        adapter      = list(string)
        traffic_type = list(string)

        adapter_property_override_enabled             = optional(bool)
        qos_policy_override_enabled                   = optional(bool)
        virtual_switch_configuration_override_enabled = optional(bool)

        adapter_property_override = optional(object({
          jumbo_packet              = optional(string)
          network_direct            = optional(string)
          network_direct_technology = optional(string)
        }))

        qos_policy_override = optional(object({
          bandwidth_percentage_smb          = optional(string)
          priority_value8021_action_cluster = optional(string)
          priority_value8021_action_smb     = optional(string)
        }))

        virtual_switch_configuration_override = optional(object({
          enable_iov               = optional(string)
          load_balancing_algorithm = optional(string)
        }))
      }))

      storage_network = list(object({
        name                 = string
        network_adapter_name = string
        vlan_id              = string
      }))
    })
  }))

  description = <<-EOT
    The scale unit: the complete description of the cluster to deploy. Required, at least one entry, and **every field
    inside it is force-new** -- as is every other argument on this resource.

    **THIS IS ONE VARIABLE ON PURPOSE, AND THE REASON IS NOT TIDINESS.** A Terraform `validation` block may only
    reference the variable it is attached to, and several of the rules Microsoft publishes span two fields that live in
    different nested blocks:

      - a **two-node** cluster must use a **`Cloud`** witness -- which compares `cluster.witness_type` against the
        length of `physical_node`;
      - the instance name must differ from **every node name** -- which compares `cluster.name` against every
        `physical_node[*].name`.

    Split across separate variables, neither rule could be enforced at all. Grouped, both are -- and no
    validation-suppression question arises, because every check references only this variable.

    **THE NESTED BLOCK SHAPES MIRROR THE PROVIDER'S CARDINALITY EXACTLY.** `cluster`, `optional_service`, `storage` and
    `host_network` are `min = 1, max = 1`, so each is a **single object** and a second is unrepresentable rather than
    rejected after the fact. `physical_node`, `infrastructure_network`, `ip_pool`, `intent` and `storage_network` are
    `min = 1` with no maximum, so each is a **list**.

    **`optional_service.custom_location` IS WHERE THE CUSTOM LOCATION COMES FROM.** The provider's wording is that "a
    custom location will be created after the deployment is completed". Five sibling modules require a
    `custom_location_id` and none of them can obtain it before this deployment finishes. It is a **name** here, not a
    Resource ID.

    `secrets_location` IS THE **URI OF A KEY VAULT**, NOT A SECRET. Microsoft's deployment guidance stores the local
    administrator credentials and the domain-join credentials in that vault, and the Azure Stack HCI **resource
    provider's** service principal is the principal that reads them -- see the cluster module's
    `resource_provider_object_id`. **No credential is ever passed through this module.**

    **`witness_path` IS A UNC PATH AND NEEDS DOUBLED BACKSLASHES IN HCL.** `"\\fileserver\\witness"` will not parse --
    write `"\\\\fileserver\\witness"`, or use a heredoc. That failure happens before any validation in this module
    runs, and its message never mentions paths.

    THE TEN SECURITY BOOLEANS ARE LEFT UNSET BY DEFAULT so the platform's own defaults govern, and every one of them is
    reported through `security_features_disabled`. Set them explicitly for anything that will face an audit.
  EOT

  # ---------- presence and the two published cross-field rules ----------

  validation {
    condition     = length(var.scale_unit) > 0
    error_message = "scale_unit must contain at least one entry -- it is the description of the cluster to deploy."
  }

  validation {
    condition     = alltrue([for s in var.scale_unit : length(s.physical_node) > 0])
    error_message = "scale_unit.physical_node must list at least one node. NOTE the node list and `arc_resource_ids` describe the same machines from two directions, and nothing here can confirm they agree."
  }

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      length(s.physical_node) != 2 ? true : lower(trimspace(s.cluster.witness_type)) == "cloud"
    ])
    error_message = "a TWO-NODE cluster must use cluster.witness_type = \"Cloud\". Microsoft documents that the witness type must be Cloud for a two-node cluster; with two nodes there is no third vote, so a file-share witness cannot break a tie the way a cloud witness does. This check compares witness_type against the number of physical_node entries, which is why both live in one variable."
  }

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      !contains([for n in s.physical_node : lower(trimspace(n.name))], lower(trimspace(s.cluster.name)))
    ])
    error_message = "scale_unit.cluster.name collides with a physical_node name. Microsoft documents that the instance name \"must be different from any of the node names\" -- the cluster name represents the cluster in Azure and cannot also be a member of it. The comparison is case-insensitive."
  }

  # ---------- published formats and closed value sets ----------

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      can(regex("^[A-Za-z0-9-]{1,8}$", trimspace(s.name_prefix)))
    ])
    error_message = "scale_unit.name_prefix must be 1-8 characters of letters, numbers and hyphens only -- the limits the provider publishes. It is a prefix for generated resource names, not a display name, so spaces and underscores are rejected."
  }

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      contains(["Cloud", "FileShare"], s.cluster.witness_type)
    ])
    error_message = "scale_unit.cluster.witness_type must be \"Cloud\" or \"FileShare\" -- the provider enumerates these as the complete set, so an unrecognised or differently-cased value is rejected. NOTE Microsoft's own ARM guidance permits an empty value for clusters larger than two nodes; the Terraform provider does not, and makes the field required."
  }

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      contains(["Express", "InfraOnly", "KeepStorage"], s.storage.configuration_mode)
    ])
    error_message = "scale_unit.storage.configuration_mode must be \"Express\", \"InfraOnly\" or \"KeepStorage\" -- the provider enumerates these as the complete set. \"Express\" builds the recommended storage layout; \"KeepStorage\" preserves existing volumes and is the one to reach for on a redeploy."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for i in s.host_network.intent : [
          for t in i.traffic_type : contains(["Compute", "Storage", "Management"], t)
        ]
      ]
    ]))
    error_message = "every scale_unit.host_network.intent[*].traffic_type entry must be \"Compute\", \"Storage\" or \"Management\" -- the provider enumerates these as the complete set. An intent may carry more than one, which is what a converged network configuration means."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for i in s.host_network.intent :
        try(i.adapter_property_override.network_direct, null) == null ? true :
        contains(["Disabled", "Enabled"], i.adapter_property_override.network_direct)
      ]
    ]))
    error_message = "scale_unit.host_network.intent[*].adapter_property_override.network_direct must be \"Disabled\" or \"Enabled\" -- the provider enumerates these as the complete set. NOTE it is a STRING, not a boolean, despite reading like one."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for i in s.host_network.intent : length(i.adapter) > 0
      ]
    ]))
    error_message = "every scale_unit.host_network.intent[*].adapter list must name at least one physical adapter. An intent with no adapters configures nothing."
  }

  # ---------- the key vault URI, the OU path, and the two endpoint-shaped fields ----------

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      startswith(lower(trimspace(s.secrets_location)), "https://")
    ])
    error_message = "scale_unit.secrets_location must be an https URI -- the provider describes it as \"the URI to the Key Vault or secret store\", for example \"https://kv-azlocal-01.vault.azure.net/\". A bare vault NAME and a key vault Resource ID are both rejected: this field takes the vault's data-plane URI. The credentials themselves are provisioned into that vault out of band and never pass through this module."
  }

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      can(regex("(?i)OU=", trimspace(s.active_directory_organizational_unit_path))) &&
      can(regex("(?i)DC=", trimspace(s.active_directory_organizational_unit_path)))
    ])
    error_message = "scale_unit.active_directory_organizational_unit_path must be a full distinguished name including the domain components -- the provider's own example is \"OU=HCI01,DC=contoso,DC=com\". A bare OU name or a domain name such as \"contoso.com\" is not a distinguished name."
  }

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      !strcontains(lower(trimspace(s.active_directory_organizational_unit_path)), "ldap://")
    ])
    error_message = "scale_unit.active_directory_organizational_unit_path is an LDAP URL. This field takes the distinguished name on its own -- \"OU=HCI01,DC=contoso,DC=com\" -- without a scheme or a server."
  }

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      !strcontains(trimspace(s.cluster.azure_service_endpoint), "://")
    ])
    error_message = "scale_unit.cluster.azure_service_endpoint must not include a scheme. The provider's own example is \"core.windows.net\" -- a blob service endpoint SUFFIX, not a URL. Prefixing it with https:// is the predictable mistake."
  }

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      can(regex("^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?([.][A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)+$", trimspace(s.domain_fqdn)))
    ])
    error_message = "scale_unit.domain_fqdn must be a dotted fully-qualified domain name such as \"contoso.com\". A single label with no dot is a NetBIOS name rather than an FQDN, and a URL or a distinguished name is rejected outright."
  }

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      startswith(trimspace(s.cluster.witness_path), "\\\\")
    ])
    error_message = "scale_unit.cluster.witness_path must be a UNC path beginning with two backslashes -- \"\\\\\\\\fileserver\\\\witness\" in HCL, which is the path \\\\fileserver\\witness. REMEMBER backslashes must be doubled in an HCL string; a single one is an invalid escape sequence and fails to parse before this check ever runs."
  }

  validation {
    condition = alltrue([
      for s in var.scale_unit :
      !startswith(trimspace(s.optional_service.custom_location), "/subscriptions/")
    ])
    error_message = "scale_unit.optional_service.custom_location looks like a Resource ID, but this field takes a NAME. The custom location does not exist yet -- the provider's wording is that it \"will be created after the deployment is completed\" -- so there is no ID to pass. The five sibling modules that need `custom_location_id` consume the custom location this deployment creates."
  }

  # ---------- IPv4: shape and range kept separate, per field group ----------

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for n in s.physical_node : can(regex("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$", trimspace(n.ipv4_address)))
      ]
    ]))
    error_message = "every scale_unit.physical_node[*].ipv4_address must be a dotted-quad IPv4 address. This is the node's management address on the infrastructure network -- not a CIDR prefix, and not a hostname."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for n in s.physical_node :
        !can(regex("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$", trimspace(n.ipv4_address))) ? true :
        alltrue([for o in split(".", trimspace(n.ipv4_address)) : tonumber(o) <= 255])
      ]
    ]))
    error_message = "every octet of every scale_unit.physical_node[*].ipv4_address must be 255 or less. NOTE the shape check and this range check are separate, so a malformed address reports its own fault rather than being masked."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for n in s.infrastructure_network : concat(
          [can(regex("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$", trimspace(n.gateway)))],
          [for d in n.dns_server : can(regex("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$", trimspace(d)))],
          flatten([for p in n.ip_pool : [
            can(regex("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$", trimspace(p.starting_address))),
            can(regex("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$", trimspace(p.ending_address))),
          ]]),
        )
      ]
    ]))
    error_message = "every IPv4 value in scale_unit.infrastructure_network must be a dotted quad -- that covers `gateway`, every `dns_server` entry, and both ends of every `ip_pool` range. A CIDR prefix, an IPv6 address or a hostname is rejected."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for n in s.infrastructure_network : [
          for a in concat([n.gateway], n.dns_server, flatten([for p in n.ip_pool : [p.starting_address, p.ending_address]])) :
          !can(regex("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$", trimspace(a))) ? true :
          alltrue([for o in split(".", trimspace(a)) : tonumber(o) <= 255])
        ]
      ]
    ]))
    error_message = "every octet of every IPv4 value in scale_unit.infrastructure_network must be 255 or less. The shape check and this range check are deliberately separate."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for n in s.infrastructure_network :
        !can(regex("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$", trimspace(n.subnet_mask))) ? false :
        !alltrue([for o in split(".", trimspace(n.subnet_mask)) : tonumber(o) <= 255]) ? false :
        can(pow(2, log(4294967296 - sum([
          for i, o in split(".", trimspace(n.subnet_mask)) : tonumber(o) * pow(256, 3 - i)
        ]), 2))) &&
        pow(2, floor(log(4294967296 - sum([
          for i, o in split(".", trimspace(n.subnet_mask)) : tonumber(o) * pow(256, 3 - i)
          ]), 2))) == 4294967296 - sum([
          for i, o in split(".", trimspace(n.subnet_mask)) : tonumber(o) * pow(256, 3 - i)
        ])
      ]
    ]))
    error_message = "every scale_unit.infrastructure_network[*].subnet_mask must be a valid contiguous IPv4 subnet mask -- \"255.255.255.0\", \"255.255.254.0\" and so on. A mask's set bits must be contiguous from the left, which is a property of IPv4 addressing rather than something the provider publishes, so values like \"255.255.0.255\" are rejected. NOTE this field takes a MASK, not a prefix length: \"255.255.255.0\", never \"24\" or \"/24\"."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for n in s.infrastructure_network : [
          for p in n.ip_pool :
          !can(regex("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$", trimspace(p.starting_address))) ? true :
          !can(regex("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$", trimspace(p.ending_address))) ? true :
          sum([for i, o in split(".", trimspace(p.starting_address)) : tonumber(o) * pow(256, 3 - i)]) <=
          sum([for i, o in split(".", trimspace(p.ending_address)) : tonumber(o) * pow(256, 3 - i)])
        ]
      ]
    ]))
    error_message = "an ip_pool range runs backwards -- its starting_address is numerically higher than its ending_address. The ordering is inherent in the field names rather than a rule the provider publishes, and no caller could have meant it. NOTE this pool supplies the infrastructure services the deployment creates, so an empty or inverted range fails the deployment rather than a workload."
  }

  # ---------- VLAN, QoS and the numeric-looking strings ----------

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for n in s.host_network.storage_network : can(tonumber(trimspace(n.vlan_id)))
      ]
    ]))
    error_message = "every scale_unit.host_network.storage_network[*].vlan_id must be numeric. NOTE the provider types this field as a STRING even though the value is a number, so it is written \"711\" with quotes."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for n in s.host_network.storage_network :
        !can(tonumber(trimspace(n.vlan_id))) ? true :
        tonumber(trimspace(n.vlan_id)) >= 1 && tonumber(trimspace(n.vlan_id)) <= 4094
      ]
    ]))
    error_message = "every scale_unit.host_network.storage_network[*].vlan_id must be between 1 and 4094. The provider publishes no range; this one comes from IEEE 802.1Q, which reserves 0 and 4095. A storage network needs a real VLAN, so 0 is not a way to say \"untagged\" here."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for i in s.host_network.intent :
        try(i.qos_policy_override.bandwidth_percentage_smb, null) == null ? true :
        !can(tonumber(trimspace(i.qos_policy_override.bandwidth_percentage_smb))) ? false :
        tonumber(trimspace(i.qos_policy_override.bandwidth_percentage_smb)) >= 0 &&
        tonumber(trimspace(i.qos_policy_override.bandwidth_percentage_smb)) <= 100
      ]
    ]))
    error_message = "scale_unit.host_network.intent[*].qos_policy_override.bandwidth_percentage_smb must be a number between 0 and 100. The provider gives \"50\" as its example and describes the field as a percentage, so the bounds are arithmetic rather than invented. NOTE it is typed as a STRING: write \"50\", not 50."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for i in s.host_network.intent : [
          for v in compact([
            try(i.qos_policy_override.priority_value8021_action_cluster, null),
            try(i.qos_policy_override.priority_value8021_action_smb, null),
          ]) :
          !can(tonumber(trimspace(v))) ? false : tonumber(trimspace(v)) >= 0 && tonumber(trimspace(v)) <= 7
        ]
      ]
    ]))
    error_message = "a priority_value8021_action_* field must be a number between 0 and 7. These are IEEE 802.1p priority code points, which the standard defines as three bits -- so 0 to 7 and nothing else. The provider publishes no range and gives \"7\" and \"3\" as examples. Both fields are typed as STRINGS."
  }

  validation {
    condition = alltrue(flatten([
      for s in var.scale_unit : [
        for i in s.host_network.intent :
        try(i.adapter_property_override.jumbo_packet, null) == null ? true :
        can(tonumber(trimspace(i.adapter_property_override.jumbo_packet)))
      ]
    ]))
    error_message = "scale_unit.host_network.intent[*].adapter_property_override.jumbo_packet must be numeric -- a frame size in bytes, such as \"9014\". The provider publishes no range and describes the value as OEM-guided, so no bounds are enforced: the correct figure comes from your hardware vendor, and a wrong-but-plausible one is not detectable here."
  }
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    delete = optional(string)
  })
  default     = null
  description = <<-EOT
    Operation timeouts. The provider's defaults are **six hours** for create, one hour for delete, and five minutes for
    read.

    **THERE IS NO `update` TIMEOUT ON THIS RESOURCE, AND THIS VARIABLE DELIBERATELY DOES NOT OFFER ONE.** Every
    argument is force-new, so there is no update operation to time out. That matters because of how Terraform handles
    object types: **a four-key object passed to a three-key type silently drops the fourth key with no error at all.**
    Had this variable carried an `update` attribute it would have accepted a value and quietly ignored it -- so the
    attribute is absent instead, and a caller who writes `update` gets a type error naming it.

    **SIX HOURS IS THE PROVIDER'S DEFAULT BECAUSE THIS IS A REAL HARDWARE DEPLOYMENT.** Microsoft documents it as
    taking 2.5 to 3 hours, with a single step ("Deploy Moc and ARB Stack") accounting for 40 to 45 minutes. The default
    is generous rather than tight; raise it for a large scale unit or a slow link, and expect a failed deployment to
    consume most of it before reporting.

    OBJECT-TYPE CONVERSION SILENTLY DISCARDS UNKNOWN KEYS, so any other misspelled key vanishes with no error.
  EOT
}
