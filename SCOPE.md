# SCOPE — `terraform-azurerm-stack-hci-deployment-setting`

## Design intent

Deploy an Azure Local (Azure Stack HCI) instance: join the physical nodes, configure host and storage networking, apply
the security baseline, and — as a side effect the rest of the family depends on — **create the custom location**. This is
where the multi-hour work in the Azure Local family actually happens. `azurerm_stack_hci_cluster` creates a
registration; this resource turns it into a working cluster, and Microsoft documents the process as taking 2.5 to 3
hours.

Its second purpose is structural. Two rules Microsoft publishes span fields the provider puts in *different nested
blocks* — a two-node cluster requires a cloud witness, and the instance name must differ from every node name — and a
Terraform `validation` block may only reference its own variable. Modelling the whole scale unit as **one** variable is
what makes those two rules enforceable at all.

## Module shape

**Standalone.** One keystone record, `azurerm_stack_hci_deployment_setting.this`, with no owned children — but with the
deepest nested variable in this library: twelve blocks, roughly fifty leaf fields.

**Structurally it is the second family member that shares almost nothing with the five custom-location children.** It has
**no `location`, no `resource_group_name` and no `tags` attribute** — it is a child of the instance and inherits its
placement, exactly as `azurerm_stack_hci_extension` does.

## In scope

| Resource | Cardinality |
|---|---|
| `azurerm_stack_hci_deployment_setting` | single (`this`) |

## Out of scope / consumed by id

| Resource | Why it belongs elsewhere |
|---|---|
| `azurerm_stack_hci_cluster` | Owned by `terraform-azurerm-stack-hci-cluster`. Consumed by `id` as `stack_hci_cluster_id`. Must exist first. |
| The Azure Arc machine resources | `Microsoft.HybridCompute/machines`, one per node, registered **before** any of this. Consumed by `arc_resource_ids`. |
| The key vault holding the deployment credentials | Owned by a key-vault module. Consumed as a **URI**, and **no credential passes through this module.** |
| The role assignment granting the resource provider access to that vault | Made against the cluster module's `resource_provider_object_id`. A prerequisite of the deployment, not part of it. |
| The **custom location** | **Created by this deployment**, named by `scale_unit.optional_service.custom_location`. Not a Terraform resource — so nothing in the graph can depend on it. |
| The cluster's Arc setting (`arcSettings/default`) | Also created by this deployment. Consumed by `terraform-azurerm-stack-hci-extension`. |
| The five custom-location children | Owned by their own modules, applied **after** this deployment completes. |
| Active Directory (the OU, the domain, the join account) | Prepared out of band. Named here, never created here. |
| The physical adapters, switches and volumes | Hardware. Named by string here; existence and suitability are unverifiable from Azure. |

## Consumes

| Input | Type | Source |
|---|---|---|
| `stack_hci_cluster_id` | `string` | `terraform-azurerm-stack-hci-cluster` → `id` |
| `arc_resource_ids` | `list(string)` | The Arc machine registrations for the nodes |
| `deployment_version` | `string` | Caller. Carried under this name because Terraform reserves `version`. |
| `scale_unit` | `list(object(...))` | Caller. The complete cluster description. `secrets_location` is a key vault **URI**. |
| `timeouts` | `object({ create, read, delete })` | Caller. **Three keys — there is no update operation.** |

There is **no `tags`, `location` or `resource_group_name` input**, because the resource has none.

## 🔑 Required Azure RBAC Roles / Permissions

| Scope | Role / permission | Why |
|---|---|---|
| The Azure Local instance (or its resource group) | **Azure Stack HCI Administrator** | Deploying an instance is cluster administration. |
| Each Arc machine's resource group | **Azure Connected Machine Resource Administrator** | The deployment acts on the registered machines. |
| The key vault named by `secrets_location` | **Key Vault Secrets User**, granted to the cluster's `resource_provider_object_id` | **Not to your identity and not to the instance's managed identity.** The Azure Stack HCI resource provider's service principal is what reads the deployment credentials. Missing this grant is the classic cause of a deployment that fails hours in. |

**Plan versus state access — re-derived for this resource, and it lands in a third position.**

The extension in this family holds a secret that Azure never returns. The network interface holds no secret at all. This
resource holds **no secret and points at where the secrets live**:

- **The schema has no sensitive attribute of any kind** — no password field, no `protected_settings`. The deployment
  needs a local administrator account and a domain-join account, and **neither is an argument.**
- So **neither plan nor state access is credential access.** Nothing secret is in the configuration or the state file,
  and there is no `sensitive = true` doing partial work.
- `secrets_location` is a **vault URI**, deliberately not marked sensitive: it is an endpoint address that appears in the
  vault's own portal blade, and redacting it would break plan review while protecting nothing.

**That is categorically stronger than accepting a credential and protecting it**, and it is the pattern to prefer
wherever a resource offers it.

**What no Azure role constrains.**

- **Read access to the key vault is administrator-credential access to the cluster.** The credentials are real and they
  are in that vault; no role on *this* resource limits who can read them.
- **The deployment configures the security baseline for the life of the cluster**, and every one of those ten booleans is
  force-new. Whoever writes this configuration decides whether BitLocker, Credential Guard, HVCI, WDAC and SMB signing
  are on — and reversing any of them later means redeploying.
- **`eu_location_enabled` is a data-residency decision**, not a security one. Whether diagnostic data may leave a
  jurisdiction is a question for whoever owns data protection where the cluster is installed; this module surfaces the
  setting and does not answer it.

## Azure Prerequisites

- **An `azurerm_stack_hci_cluster` record** for the instance. This resource configures it; it does not create it.
- **Every node registered with Azure Arc**, all on the same OS version, with the same network adapter configuration, and
  with deployment permissions assigned.
- **A key vault holding the deployment credentials**, provisioned out of band, with the **resource provider's** service
  principal granted read access.
- **Active Directory prepared**: the domain reachable, the organizational unit created, DNS resolving. The deployment
  joins the domain partway through and reports a domain error if DNS is wrong.
- **The physical adapter names, switch configuration and any OEM-guided values** (jumbo frame size, RDMA technology)
  confirmed against the hardware. None is verifiable from Azure.
- **A deployment template version Azure recognises.** A well-formed version that does not exist fails at apply.
- The caller configures `provider "azurerm" { features {} }`; this module declares no provider block.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | The deployment setting's Resource ID. | `depends_on` for the extension and anything awaiting the custom location. |
| `stack_hci_cluster_id`, `cluster_resource_name`, `cluster_resource_group` | The instance this configured. | Diagnostics. |
| `deployment_version` | Under the module's name, not the provider's. | Review. |
| `arc_resource_ids`, `arc_machine_names` | The nodes as Arc sees them. | Cross-checking against `physical_node_names`. |
| `node_count`, `is_two_node_cluster` | Derived. Two is a special case Microsoft publishes a rule for. | Review. |
| `arc_id_count_matches_node_count` | Derived. **A report, because the two lists are different variables.** | Review. |
| `physical_node_names`, `physical_node_addresses` | Derived. The nodes as the cluster sees them, flattened to a map. | Diagnostics. |
| `cluster_name` | The failover cluster's name, checked against every node name at plan time. | Review. |
| `custom_location_name` | **The name of the custom location this deployment creates.** A name, not an ID. | The five children, in a later run. |
| `witness_in_use`, `witness_field_ignored` | Derived. Which witness applies, and which required field is ignored. | Review. |
| `security_features_enabled` / `_disabled` / `_unset` | Derived, three-way. | **Policy checks and plan review.** |
| `data_handling` | Derived. Telemetry and residency, kept separate from security. | Data-protection review. |
| `secrets_location`, `key_vault_host` | The vault URI. Not sensitive — it is a location. | Confirming the role assignment's target. |
| `domain_fqdn`, `name_prefix`, `storage_configuration_mode` | Echoes. | Review. |
| `intent_names`, `intent_traffic_types`, `converged_intents` | Derived, flattened to maps. | Network review. |
| `storage_network_vlan_ids` | Derived map. Strings, as the provider types them. | Switch configuration review. |
| `storage_is_switchless`, `storage_auto_ip`, `uses_dhcp` | Derived. | Topology review. |
| `dns_servers`, `infrastructure_ip_pool_total_addresses` | Derived. | Deployment readiness. |
| `intents_with_ignored_overrides` | Derived. **The silent failure this resource is most prone to.** | Plan review. |
| `intents_with_empty_overrides` | Derived. The mirror image; usually benign. | Plan review. |
| `there_is_no_update_operation_on_this_resource` | Constant. | Change review. |
| `no_credential_passes_through_this_module` | Constant. | Security review. |
| `arm_accepts_this_long_before_the_hardware_does` | Constant, with a failure-timing table. | Operations. |
| `this_deployment_creates_the_custom_location_the_rest_of_the_family_needs` | Constant. | Composition authors. |
| `this_resource_has_no_tags_attribute_so_the_module_carries_no_tags_variable` | Constant. | Governance. |
| `this_is_an_arc_projected_resource_so_azure_state_can_diverge_from_the_hardware` | Constant. | Operations. |
| `the_product_is_now_called_azure_local_but_arm_and_terraform_still_say_stack_hci` | The ARM type as a string. | Policy authors. |
| `secure_by_default_is_partly_applicable_here_and_this_is_exactly_where` | Constant, with the compensations named. | Security review. |

> No output carries key material, because **the resource has nowhere to put any.**

## Provider gotchas

Argument names, types, block cardinality and the absence of any sensitive attribute verified against the pinned
provider's binary schema. Force-new facts and the published value sets from the provider's own resource documentation —
**the binary schema carries no force-new marker at all.** The deployment duration, the two-node witness rule, the
instance-versus-node name rule and the vault's contents come from Microsoft's Azure Local deployment documentation.

- 🔴 **Every argument is force-new, and the provider does not even define an `update` timeout.** There are three
  operations: create, read, delete. Changing a security default, a node address, a VLAN or the storage mode **redeploys
  the cluster**.
- 🔴 **`version` is the provider's argument name and Terraform reserves it.** `variable "version"` is a hard parse error
  — confirmed with a throwaway configuration, not assumed. Carried as `deployment_version`.
- 🔴 **`scale_unit.optional_service.custom_location` is a NAME and the custom location does not exist yet.** The
  provider's wording: it "will be created after the deployment is completed". Five sibling modules need its ID, which is
  not an attribute of anything in the Terraform graph — **so the ordering is not expressible as a dependency.**
- 🔴 **`secrets_location` is a key vault URI, not a secret.** The credentials go into the vault out of band, and the
  **resource provider's** service principal reads them.
- ⚠️ **Both witness fields are required regardless of which applies.** `cloud_account_name` and `witness_path` are both
  mandatory, so every configuration supplies a value for the one that will be ignored — and nothing reports that it was.
- ⚠️ **Microsoft's ARM guidance allows an empty `witness_type` for clusters larger than two nodes. The Terraform provider
  does not** — it is required, with two legal values. This module follows the provider and says so.
- ⚠️ **Each of the three override blocks is gated by its own `*_enabled` boolean.** Supplying the block without setting
  the toggle is accepted, applies cleanly, and **does nothing**. There is no error at any layer.
- ⚠️ **Several numeric fields are typed as strings**: `vlan_id`, `jumbo_packet`, `bandwidth_percentage_smb`, both
  `priority_value8021_action_*` fields, and `enable_iov` — which reads like a boolean and is not.
- ⚠️ **`subnet_mask` is a mask, not a prefix length.** `"255.255.255.0"`, never `"24"`.
- ⚠️ **`azure_service_endpoint` is a suffix, not a URL** — the provider's example is `core.windows.net`.
- ⚠️ **`witness_path` is a UNC path and needs doubled backslashes in HCL.** A single backslash is an invalid escape
  sequence and fails to parse **before** any validation runs, with a message that never mentions paths.
- ⚠️ **`load_balancing_algorithm` and `enable_iov` are not enumerated in the documentation**, and
  `network_direct_technology` is described as OEM-guided with `RoCEv2` as an example. This module enforces none of the
  three, because a closed check would reject a legal value.
- ⚠️ **`jumbo_packet` has no published range** — the correct figure is OEM-guided. Only "numeric" is enforced.
- ℹ️ **Create defaults to six hours**, delete to one, read to five minutes. Microsoft documents the real deployment as
  2.5–3 hours, so the default is generous rather than tight — but a late failure consumes most of it.
- ℹ️ **The resource exposes no `tags`, `location` or `resource_group_name`.** It is a child of the instance.
- ℹ️ **The product is Azure Local; the ARM namespace and Terraform resource name are still Stack HCI.** A rename, not a
  deprecation.
- ℹ️ **Object-type conversion silently discards unknown keys**, which is precisely why this module's `timeouts` type has
  three attributes rather than four.

## Design decisions

- **The entire scale unit is one variable, and the reason is a Terraform constraint rather than taste.** A `validation`
  block may only reference the variable it is attached to. Two rules Microsoft publishes span nested blocks — the
  two-node witness rule (`cluster.witness_type` against `length(physical_node)`) and the name-collision rule
  (`cluster.name` against every `physical_node[*].name`). Split into separate variables, **neither would be enforceable
  at all.** Grouped, both are, and no suppression question arises.
- **The nested shapes mirror the provider's cardinality exactly.** `cluster`, `optional_service`, `storage` and
  `host_network` are min 1 / max 1, so each is a **single object** and a second is unrepresentable. `physical_node`,
  `infrastructure_network`, `ip_pool`, `intent` and `storage_network` are min 1 with no maximum, so each is a **list**.
- **`arc_id_count_matches_node_count` is a report, not a validation, and the module says why.** The two lists are inputs
  to *different* variables, so the comparison cannot be a validation without misrepresenting the schema. This is the
  honest boundary of the one-structured-variable technique: it reaches everything inside `scale_unit` and nothing
  outside it.
- **The security booleans are left unset and reported three ways.** Enabled, disabled, and unset are three different
  states, and collapsing unset into "off" would be false — the platform's defaults are generally the hardened ones. And
  because every field is force-new, pinning a value this module chose would mean a future platform default could only be
  reconciled by redeploying. `security_features_unset` says plainly that an unset field cannot be evidenced in an audit.
- **Published constraints are enforced; unpublished ones are reported.** Enforced: four closed value sets, the
  `name_prefix` limits, the version format, both cross-field rules, IEEE 802.1Q VLAN IDs, IEEE 802.1p priority values,
  the SMB bandwidth percentage. Reported: the override-toggle mismatch, the ignored witness field, the Arc/node count
  mismatch, the IP pool's sufficiency.
- **Contiguous subnet masks are enforced from the standard, not from the provider.** A mask's set bits must be contiguous
  from the left — a property of IPv4 addressing rather than something the provider publishes, and the same class of third
  authority as IEEE 802.1Q. `255.255.0.255` is rejected.
- **An inverted IP pool range is rejected rather than reported.** The ordering is inherent in the field names and no
  caller could have meant it, so it fails the report-versus-reject test in the direction of rejection.
- **`timeouts` deliberately has no `update` attribute.** Object-type conversion silently discards unknown keys, so a
  four-key type would have accepted an `update` value and ignored it without a word. Omitting the attribute turns the
  same mistake into a type error that names it.
- **The repeatable blocks are flattened into maps in the outputs**, keyed by name, because the caller's list order
  carries no meaning — the nodes and the intents are sets, and swapping two changes nothing.
- These are this module suite's conventions; every argument name, type, cardinality and sensitivity mark is confirmed
  against the pinned provider's binary schema, and every force-new fact and published value set against the provider's
  resource documentation.
