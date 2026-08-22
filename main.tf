locals {
  cluster_segments = split("/", trimspace(var.stack_hci_cluster_id))

  cluster_resource_name  = element(local.cluster_segments, length(local.cluster_segments) - 1)
  cluster_resource_group = element(local.cluster_segments, 4)

  # This resource takes exactly one scale unit in every practical configuration, so the
  # derived facts below read the first one. The type is still a list because the
  # provider's block is min=1 with no maximum.
  su = var.scale_unit[0]

  node_count = length(local.su.physical_node)

  physical_node_names = sort([for n in local.su.physical_node : n.name])

  physical_node_addresses = {
    for n in local.su.physical_node : n.name => n.ipv4_address
  }

  arc_machine_names = sort([
    for a in var.arc_resource_ids : element(split("/", trimspace(a)), length(split("/", trimspace(a))) - 1)
  ])

  # The two lists describe the same hardware from two directions and nothing here can
  # confirm they agree -- but a length mismatch is arithmetic, and always wrong.
  arc_id_count_matches_node_count = length(var.arc_resource_ids) == local.node_count

  custom_location_name = local.su.optional_service.custom_location

  witness_in_use = lower(trimspace(local.su.cluster.witness_type)) == "cloud" ? "cloud" : "fileshare"

  witness_field_ignored = (
    local.witness_in_use == "cloud" ? "cluster.witness_path" : "cluster.cloud_account_name"
  )

  # A two-node cluster has no third vote, so the cloud witness is mandatory -- enforced
  # in the variable, reported here so a reader sees why.
  is_two_node_cluster = local.node_count == 2

  secrets_location = local.su.secrets_location

  key_vault_host = (
    can(regex("^https://([^/]+)", trimspace(local.secrets_location)))
    ? element(regexall("^https://([^/]+)", trimspace(local.secrets_location))[0], 0)
    : null
  )

  # Every one of the ten security defaults, resolved to its effective posture. The
  # provider leaves them unset by default and the platform decides, so an unset field
  # is reported as unset rather than guessed at.
  security_features = {
    bitlocker_boot_volume_enabled   = local.su.bitlocker_boot_volume_enabled
    bitlocker_data_volume_enabled   = local.su.bitlocker_data_volume_enabled
    credential_guard_enabled        = local.su.credential_guard_enabled
    drift_control_enabled           = local.su.drift_control_enabled
    drtm_protection_enabled         = local.su.drtm_protection_enabled
    hvci_protection_enabled         = local.su.hvci_protection_enabled
    side_channel_mitigation_enabled = local.su.side_channel_mitigation_enabled
    smb_cluster_encryption_enabled  = local.su.smb_cluster_encryption_enabled
    smb_signing_enabled             = local.su.smb_signing_enabled
    wdac_enabled                    = local.su.wdac_enabled
  }

  security_features_disabled = sort([
    for k, v in local.security_features : k if v == false
  ])

  security_features_unset = sort([
    for k, v in local.security_features : k if v == null
  ])

  security_features_enabled = sort([
    for k, v in local.security_features : k if v == true
  ])

  # Telemetry and data-residency choices, separated from the security defaults because
  # they answer a different question.
  data_handling = {
    episodic_data_upload_enabled  = local.su.episodic_data_upload_enabled
    eu_location_enabled           = local.su.eu_location_enabled
    streaming_data_client_enabled = local.su.streaming_data_client_enabled
  }

  # The three override toggles and their blocks. Supplying a block without setting its
  # toggle means the override is silently ignored, which is invisible in a plan.
  intents_with_ignored_overrides = sort(flatten([
    for i in local.su.host_network.intent : compact([
      try(i.adapter_property_override, null) != null && !coalesce(i.adapter_property_override_enabled, false) ? format("%s:adapter_property_override", i.name) : null,
      try(i.qos_policy_override, null) != null && !coalesce(i.qos_policy_override_enabled, false) ? format("%s:qos_policy_override", i.name) : null,
      try(i.virtual_switch_configuration_override, null) != null && !coalesce(i.virtual_switch_configuration_override_enabled, false) ? format("%s:virtual_switch_configuration_override", i.name) : null,
    ])
  ]))

  # The mirror image: a toggle set with no block to apply.
  intents_with_empty_overrides = sort(flatten([
    for i in local.su.host_network.intent : compact([
      coalesce(i.adapter_property_override_enabled, false) && try(i.adapter_property_override, null) == null ? format("%s:adapter_property_override", i.name) : null,
      coalesce(i.qos_policy_override_enabled, false) && try(i.qos_policy_override, null) == null ? format("%s:qos_policy_override", i.name) : null,
      coalesce(i.virtual_switch_configuration_override_enabled, false) && try(i.virtual_switch_configuration_override, null) == null ? format("%s:virtual_switch_configuration_override", i.name) : null,
    ])
  ]))

  intent_names = sort([for i in local.su.host_network.intent : i.name])

  intent_traffic_types = {
    for i in local.su.host_network.intent : i.name => sort(i.traffic_type)
  }

  # A converged intent carries more than one traffic type on the same adapters.
  converged_intents = sort([
    for i in local.su.host_network.intent : i.name if length(i.traffic_type) > 1
  ])

  storage_network_vlan_ids = {
    for n in local.su.host_network.storage_network : n.name => n.vlan_id
  }

  infrastructure_ip_pool_total_addresses = sum(concat([0], flatten([
    for n in local.su.infrastructure_network : [
      for p in n.ip_pool :
      1 + sum([for i, o in split(".", trimspace(p.ending_address)) : tonumber(o) * pow(256, 3 - i)]) -
      sum([for i, o in split(".", trimspace(p.starting_address)) : tonumber(o) * pow(256, 3 - i)])
    ]
  ])))

  dns_servers = sort(distinct(flatten([
    for n in local.su.infrastructure_network : n.dns_server
  ])))

  uses_dhcp = anytrue([
    for n in local.su.infrastructure_network : coalesce(n.dhcp_enabled, false)
  ])

  storage_is_switchless = coalesce(local.su.host_network.storage_connectivity_switchless_enabled, false)
  storage_auto_ip       = coalesce(local.su.host_network.storage_auto_ip_enabled, false)
}

resource "azurerm_stack_hci_deployment_setting" "this" {
  stack_hci_cluster_id = var.stack_hci_cluster_id
  arc_resource_ids     = var.arc_resource_ids

  # Carried as `deployment_version` because Terraform reserves `version` as a
  # module-block meta-argument; the provider's own argument name is unchanged.
  version = var.deployment_version

  dynamic "scale_unit" {
    for_each = var.scale_unit

    content {
      name_prefix                               = scale_unit.value.name_prefix
      domain_fqdn                               = scale_unit.value.domain_fqdn
      active_directory_organizational_unit_path = scale_unit.value.active_directory_organizational_unit_path
      secrets_location                          = scale_unit.value.secrets_location

      bitlocker_boot_volume_enabled   = try(scale_unit.value.bitlocker_boot_volume_enabled, null)
      bitlocker_data_volume_enabled   = try(scale_unit.value.bitlocker_data_volume_enabled, null)
      credential_guard_enabled        = try(scale_unit.value.credential_guard_enabled, null)
      drift_control_enabled           = try(scale_unit.value.drift_control_enabled, null)
      drtm_protection_enabled         = try(scale_unit.value.drtm_protection_enabled, null)
      hvci_protection_enabled         = try(scale_unit.value.hvci_protection_enabled, null)
      side_channel_mitigation_enabled = try(scale_unit.value.side_channel_mitigation_enabled, null)
      smb_cluster_encryption_enabled  = try(scale_unit.value.smb_cluster_encryption_enabled, null)
      smb_signing_enabled             = try(scale_unit.value.smb_signing_enabled, null)
      wdac_enabled                    = try(scale_unit.value.wdac_enabled, null)

      episodic_data_upload_enabled  = try(scale_unit.value.episodic_data_upload_enabled, null)
      eu_location_enabled           = try(scale_unit.value.eu_location_enabled, null)
      streaming_data_client_enabled = try(scale_unit.value.streaming_data_client_enabled, null)

      cluster {
        name                   = scale_unit.value.cluster.name
        azure_service_endpoint = scale_unit.value.cluster.azure_service_endpoint
        cloud_account_name     = scale_unit.value.cluster.cloud_account_name
        witness_type           = scale_unit.value.cluster.witness_type
        witness_path           = scale_unit.value.cluster.witness_path
      }

      optional_service {
        custom_location = scale_unit.value.optional_service.custom_location
      }

      storage {
        configuration_mode = scale_unit.value.storage.configuration_mode
      }

      dynamic "physical_node" {
        for_each = scale_unit.value.physical_node

        content {
          name         = physical_node.value.name
          ipv4_address = physical_node.value.ipv4_address
        }
      }

      dynamic "infrastructure_network" {
        for_each = scale_unit.value.infrastructure_network

        content {
          gateway      = infrastructure_network.value.gateway
          subnet_mask  = infrastructure_network.value.subnet_mask
          dns_server   = infrastructure_network.value.dns_server
          dhcp_enabled = try(infrastructure_network.value.dhcp_enabled, null)

          dynamic "ip_pool" {
            for_each = infrastructure_network.value.ip_pool

            content {
              starting_address = ip_pool.value.starting_address
              ending_address   = ip_pool.value.ending_address
            }
          }
        }
      }

      host_network {
        storage_auto_ip_enabled                 = try(scale_unit.value.host_network.storage_auto_ip_enabled, null)
        storage_connectivity_switchless_enabled = try(scale_unit.value.host_network.storage_connectivity_switchless_enabled, null)

        dynamic "intent" {
          for_each = scale_unit.value.host_network.intent

          content {
            name         = intent.value.name
            adapter      = intent.value.adapter
            traffic_type = intent.value.traffic_type

            adapter_property_override_enabled             = try(intent.value.adapter_property_override_enabled, null)
            qos_policy_override_enabled                   = try(intent.value.qos_policy_override_enabled, null)
            virtual_switch_configuration_override_enabled = try(intent.value.virtual_switch_configuration_override_enabled, null)

            dynamic "adapter_property_override" {
              for_each = try(intent.value.adapter_property_override, null) == null ? [] : [intent.value.adapter_property_override]

              content {
                jumbo_packet              = try(adapter_property_override.value.jumbo_packet, null)
                network_direct            = try(adapter_property_override.value.network_direct, null)
                network_direct_technology = try(adapter_property_override.value.network_direct_technology, null)
              }
            }

            dynamic "qos_policy_override" {
              for_each = try(intent.value.qos_policy_override, null) == null ? [] : [intent.value.qos_policy_override]

              content {
                bandwidth_percentage_smb          = try(qos_policy_override.value.bandwidth_percentage_smb, null)
                priority_value8021_action_cluster = try(qos_policy_override.value.priority_value8021_action_cluster, null)
                priority_value8021_action_smb     = try(qos_policy_override.value.priority_value8021_action_smb, null)
              }
            }

            dynamic "virtual_switch_configuration_override" {
              for_each = try(intent.value.virtual_switch_configuration_override, null) == null ? [] : [intent.value.virtual_switch_configuration_override]

              content {
                enable_iov               = try(virtual_switch_configuration_override.value.enable_iov, null)
                load_balancing_algorithm = try(virtual_switch_configuration_override.value.load_balancing_algorithm, null)
              }
            }
          }
        }

        dynamic "storage_network" {
          for_each = scale_unit.value.host_network.storage_network

          content {
            name                 = storage_network.value.name
            network_adapter_name = storage_network.value.network_adapter_name
            vlan_id              = storage_network.value.vlan_id
          }
        }
      }
    }
  }

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
