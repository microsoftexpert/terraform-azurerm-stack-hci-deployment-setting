output "id" {
  value       = azurerm_stack_hci_deployment_setting.this.id
  description = <<-EOT
    The deployment setting's Resource ID, a child of the instance under
    `Microsoft.AzureStackHCI/clusters/<cluster>/deploymentSettings/<name>`.

    **THE ARM NAMESPACE IS STILL `AzureStackHCI` EVEN THOUGH THE PRODUCT IS NOW CALLED AZURE LOCAL.**

    THIS IS THE VALUE TO `depends_on` WHEN SOMETHING MUST WAIT FOR THE DEPLOYMENT -- the extension, and anything that
    looks up the custom location.
  EOT
}

output "stack_hci_cluster_id" {
  value       = azurerm_stack_hci_deployment_setting.this.stack_hci_cluster_id
  description = "The Azure Local instance this deployment configured. Force-new."
}

output "cluster_resource_name" {
  value       = local.cluster_resource_name
  description = <<-EOT
    Derived: the instance's name as it appears in its Resource ID.

    **NOT NECESSARILY THE SAME AS `scale_unit.cluster.name`.** The Resource ID name is the ARM resource's name; the
    scale unit's `cluster.name` is the failover cluster's own name inside Windows. They are usually set to the same
    string and nothing requires it -- compare `cluster_name` below.
  EOT
}

output "cluster_resource_group" {
  value       = local.cluster_resource_group
  description = "Derived: the resource group holding the instance. This resource creates nothing in a resource group of its own -- it is a child of the instance."
}

output "deployment_version" {
  value       = azurerm_stack_hci_deployment_setting.this.version
  description = <<-EOT
    The deployment template version. Force-new.

    **EMITTED UNDER THE MODULE'S NAME, NOT THE PROVIDER'S.** The provider's argument is `version`, which Terraform
    reserves as a `module`-block meta-argument -- `variable "version"` is a hard parse error. The input and the output
    are both `deployment_version`; only the resource argument says `version`.
  EOT
}

output "arc_resource_ids" {
  value       = azurerm_stack_hci_deployment_setting.this.arc_resource_ids
  description = "The Azure Arc machine IDs of the nodes. Force-new."
}

output "arc_machine_names" {
  value       = local.arc_machine_names
  description = <<-EOT
    Derived: the machine names parsed out of `arc_resource_ids`, sorted.

    **COMPARE THESE AGAINST `physical_node_names`.** They describe the same hardware from two directions -- Arc
    registration names here, cluster names there -- and **nothing can confirm they correspond.** They are frequently
    the same strings, and they are not required to be.
  EOT
}

output "node_count" {
  value       = local.node_count
  description = <<-EOT
    Derived, so **known at plan time**: how many physical nodes the scale unit describes.

    **TWO IS A SPECIAL CASE.** Microsoft documents that a two-node cluster must use a `Cloud` witness -- with only two
    votes there is no tie-break -- and this module **enforces** that rule, because both the witness type and the node
    count are inputs to the same variable. See `is_two_node_cluster`.
  EOT
}

output "arc_id_count_matches_node_count" {
  value       = local.arc_id_count_matches_node_count
  description = <<-EOT
    Derived, so **known at plan time**: whether `arc_resource_ids` and `scale_unit.physical_node` have the same length.

    **A `false` IS ALWAYS A MISTAKE, AND IT IS DELIBERATELY REPORTED RATHER THAN REJECTED.** The two lists are inputs
    to *different variables*, and a Terraform `validation` block may only reference the variable it is attached to --
    so this comparison cannot be a validation without moving one of the lists inside the other, which would misrepresent
    the provider's schema.

    **THAT IS THE HONEST BOUNDARY OF THE ONE-STRUCTURED-VARIABLE TECHNIQUE.** The two published rules that *are*
    enforced here -- the two-node witness rule and the cluster-versus-node name rule -- both compare fields inside
    `scale_unit`. This one crosses out of it, so it is a report.

    A matching count is still not proof the lists describe the same machines. Read them side by side.
  EOT
}

output "physical_node_names" {
  value       = local.physical_node_names
  description = "Derived: the cluster names of the physical nodes, sorted. Checked against `cluster.name` at plan time, because Microsoft documents that the instance name must differ from every node name."
}

output "physical_node_addresses" {
  value       = local.physical_node_addresses
  description = <<-EOT
    Derived: a map of node name to management IPv4 address.

    **FLATTENED FROM THE PROVIDER'S REPEATABLE BLOCK INTO A MAP, BECAUSE THE CALLER'S LIST ORDER CARRIES NO MEANING.**
    The nodes are a set of machines, not a sequence; nothing behaves differently if the first two are swapped. Emitting
    a map keyed by name makes that explicit and makes the output usable for a lookup.
  EOT
}

output "cluster_name" {
  value       = local.su.cluster.name
  description = <<-EOT
    The failover cluster's own name, from `scale_unit.cluster.name`.

    **CHECKED AGAINST EVERY NODE NAME AT PLAN TIME.** Microsoft documents that the instance name "must be different
    from any of the node names", and this module enforces it -- case-insensitively -- because the cluster name and the
    node names are both inputs to `scale_unit`. The cluster module reports the same rule and cannot enforce it, because
    the node names are not inputs there.
  EOT
}

output "custom_location_name" {
  value       = local.custom_location_name
  description = <<-EOT
    The name of the custom location this deployment **creates**.

    **THIS IS WHERE THE CUSTOM LOCATION FIVE SIBLING MODULES DEPEND ON COMES FROM.** The logical network, storage path,
    marketplace gallery image, virtual hard disk and network interface all require a `custom_location_id`, and the
    provider's own wording is that the custom location "will be created after the deployment is completed".

    **IT IS A NAME, NOT A RESOURCE ID, AND THAT IS NOT AN OVERSIGHT.** The custom location does not exist when this
    resource is planned, and Terraform never creates it -- so there is no ID to emit and no attribute to depend on. A
    consuming configuration resolves the ID with a `data` block, or in a later apply.

    **SO THE FAMILY'S ORDERING IS NOT EXPRESSIBLE AS A TERRAFORM DEPENDENCY.** Instance, then deployment, then the
    custom location exists, then the five children. A composition that attempts all of it in one apply fails on the
    children rather than on the deployment.
  EOT
}

output "witness_in_use" {
  value       = local.witness_in_use
  description = <<-EOT
    Derived: `"cloud"` or `"fileshare"` -- which witness the cluster will actually use.

    **THE PROVIDER REQUIRES BOTH WITNESS FIELDS REGARDLESS OF WHICH ONE APPLIES**, which is genuinely odd and worth
    stating: `cluster.cloud_account_name` and `cluster.witness_path` are both mandatory, so every configuration supplies
    a cloud storage account name *and* a file-share path even though only one is used. See `witness_field_ignored`.
  EOT
}

output "witness_field_ignored" {
  value       = local.witness_field_ignored
  description = <<-EOT
    Derived: the name of the witness field that was supplied and **will not be used** -- `cluster.witness_path` on a
    cloud witness, `cluster.cloud_account_name` on a file-share witness.

    **EMITTED BECAUSE THE PROVIDER MAKES BOTH REQUIRED AND USES ONE.** A caller must therefore write a plausible value
    into a field that has no effect, and nothing anywhere reports that it was ignored. Naming the ignored field is the
    only way a reviewer can tell which half of the witness configuration actually matters.

    THIS IS NOT A DEFECT TO FIX -- it is the provider's schema. But a wrong value in the ignored field is invisible, so
    do not treat "it applied" as evidence that either field is correct.
  EOT
}

output "is_two_node_cluster" {
  value       = local.is_two_node_cluster
  description = <<-EOT
    Derived: `true` when the scale unit describes exactly two nodes.

    **A TWO-NODE CLUSTER MUST USE A CLOUD WITNESS, AND THIS MODULE ENFORCES IT.** Microsoft documents the requirement;
    with two votes there is no tie-break, so a file-share witness on the same fault domain cannot arbitrate a split.
    The rule is published **and** computable from the inputs, so per this suite's practice it is enforced rather than
    reported -- and it is enforceable at all only because the witness type and the node count are both inside
    `scale_unit`.

    A `false` DOES NOT MEAN A CLOUD WITNESS IS WRONG. Microsoft's guidance is that the witness type may be empty for
    larger clusters; the Terraform provider requires a value regardless, so a larger cluster still names one.
  EOT
}

output "security_features_enabled" {
  value       = local.security_features_enabled
  description = "Derived: the security defaults explicitly set to `true`, sorted."
}

output "security_features_disabled" {
  value       = local.security_features_disabled
  description = <<-EOT
    Derived, so **known at plan time**: the security defaults explicitly set to `false`, sorted.

    **THIS IS THE OUTPUT TO WIRE INTO A POLICY CHECK.** Each name here is a protection someone turned off on purpose:
    BitLocker on the boot or data volumes, Credential Guard, DRTM, HVCI, WDAC, side-channel mitigation, SMB signing,
    SMB cluster encryption, or drift control.

    **EVERY ONE OF THEM IS FORCE-NEW.** Turning a protection back on later does not update the deployment -- it replaces
    the deployment setting, which means redeploying the cluster. So a `false` here is a decision with a very expensive
    reversal, and that is exactly why it belongs in a plan review rather than a post-deployment audit.

    AN EMPTY LIST IS NOT THE SAME AS A HARDENED CLUSTER -- see `security_features_unset`.
  EOT
}

output "security_features_unset" {
  value       = local.security_features_unset
  description = <<-EOT
    Derived: the security defaults left unset, sorted, so the platform's own default governs.

    **THE THREE-WAY DISTINCTION IS THE POINT.** A `true` is a deliberate protection, a `false` is a deliberate
    weakening, and an **unset** field is neither -- it is a decision not made. This module reports the three separately
    rather than collapsing unset into "off", because the platform's defaults are generally the secure ones and calling
    them "off" would be false.

    **FOR ANYTHING FACING AN AUDIT, SET ALL TEN EXPLICITLY.** An unset field cannot be evidenced: the configuration does
    not say what the cluster does, and the answer depends on a platform default that can change between deployment
    template versions. `drift_control_enabled` is the one to think hardest about, because it governs whether the
    platform re-applies these baselines over time.
  EOT
}

output "data_handling" {
  value       = local.data_handling
  description = <<-EOT
    Derived: the three telemetry and data-residency choices -- `episodic_data_upload_enabled`,
    `eu_location_enabled` and `streaming_data_client_enabled` -- each `true`, `false` or `null` for unset.

    **KEPT SEPARATE FROM THE SECURITY DEFAULTS BECAUSE THEY ANSWER A DIFFERENT QUESTION.** These govern what leaves the
    cluster and where it is stored, not how the cluster is hardened. `eu_location_enabled` in particular is a data
    **residency** setting, and it is force-new like everything else here -- so it cannot be corrected after a
    deployment without redeploying.

    **THIS IS A PRIVACY QUESTION, NOT A SECRECY ONE, AND THIS MODULE DOES NOT ANSWER IT.** Whether diagnostic data may
    leave a jurisdiction is a matter for whoever owns data protection where the cluster is installed. Refer it there
    rather than deciding it in a configuration.
  EOT
}

output "secrets_location" {
  value       = local.secrets_location
  description = <<-EOT
    The key vault URI the deployment reads its credentials from. Force-new.

    **NOT SENSITIVE, AND DELIBERATELY SO: THIS IS A LOCATION, NOT A SECRET.** A vault URI is an endpoint address that
    appears in the vault's own portal blade. Marking it sensitive would redact it from plan review while protecting
    nothing.

    **THE SECRETS THEMSELVES NEVER PASS THROUGH THIS MODULE.** Microsoft's deployment guidance stores the local
    administrator credentials and the domain-join credentials in this vault, provisioned out of band, and the Azure
    Stack HCI **resource provider's** service principal reads them -- see the cluster module's
    `resource_provider_object_id`. That is a categorically stronger position than accepting the credentials and
    protecting them, because there is nothing here to protect.
  EOT
}

output "key_vault_host" {
  value       = local.key_vault_host
  description = "Derived: the host portion of `secrets_location`, or `null` when the URI could not be parsed. Useful for confirming the vault is the one a role assignment was made against."
}

output "domain_fqdn" {
  value       = local.su.domain_fqdn
  description = "The Active Directory domain the cluster joins. Force-new."
}

output "name_prefix" {
  value       = local.su.name_prefix
  description = "The 1-8 character prefix for generated names. Force-new. The length limit is one the provider publishes and this module enforces."
}

output "storage_configuration_mode" {
  value       = local.su.storage.configuration_mode
  description = <<-EOT
    `Express`, `InfraOnly` or `KeepStorage`. Force-new.

    **`KeepStorage` IS THE ONE TO UNDERSTAND BEFORE A REDEPLOY**: it preserves existing volumes rather than building the
    recommended layout. `Express` is the normal choice for a first deployment. The provider enumerates the three as a
    complete set, so this module rejects anything else.
  EOT
}

output "intent_names" {
  value       = local.intent_names
  description = "Derived: the network intent names, sorted."
}

output "intent_traffic_types" {
  value       = local.intent_traffic_types
  description = <<-EOT
    Derived: a map of intent name to its sorted traffic types.

    **FLATTENED INTO A MAP BECAUSE THE CALLER'S BLOCK ORDER CARRIES NO MEANING** -- the intents are a set, and swapping
    two of them changes nothing about the deployment. Keying by name makes the output usable and makes the irrelevance
    of order explicit.
  EOT
}

output "converged_intents" {
  value       = local.converged_intents
  description = <<-EOT
    Derived: the intents carrying more than one traffic type on the same adapters.

    A CONVERGED CONFIGURATION IS NORMAL AND OFTEN CORRECT -- it is what a two-port node usually needs. It is emitted
    because it is a real performance trade-off that is otherwise buried three levels deep in the scale unit: compute,
    storage and management traffic sharing physical adapters means storage traffic competes with everything else.
  EOT
}

output "storage_network_vlan_ids" {
  value       = local.storage_network_vlan_ids
  description = <<-EOT
    Derived: a map of storage network name to VLAN ID.

    **THE PROVIDER TYPES `vlan_id` AS A STRING EVEN THOUGH THE VALUE IS A NUMBER**, so these are emitted as the strings
    they are rather than converted -- converting would hide the provider's own shape from a reader comparing the output
    against a switch configuration.

    THE 1-4094 RANGE THIS MODULE ENFORCES COMES FROM **IEEE 802.1Q**, which reserves 0 and 4095. The provider publishes
    no range at all.
  EOT
}

output "storage_is_switchless" {
  value       = local.storage_is_switchless
  description = <<-EOT
    Derived: whether storage connectivity is configured **without network switches** -- direct connections between
    nodes.

    **SWITCHLESS IS A REAL TOPOLOGY WITH A REAL CEILING**, normally used for two- and three-node clusters where
    cross-connecting the nodes is cheaper than a pair of storage switches. It constrains how far the cluster can later
    grow, and it is force-new -- so changing it means redeploying.
  EOT
}

output "storage_auto_ip" {
  value       = local.storage_auto_ip
  description = "Derived: whether the storage network addresses are assigned automatically. Force-new like everything else."
}

output "uses_dhcp" {
  value       = local.uses_dhcp
  description = <<-EOT
    Derived: whether any infrastructure network is configured for DHCP.

    **AZURE LOCAL DEPLOYMENTS NORMALLY USE STATIC ADDRESSING FOR INFRASTRUCTURE**, with the IP pool below supplying the
    services the deployment creates. A `true` here is unusual enough to confirm deliberately -- and note that it does
    not remove the need for the pool, since the pool and DHCP answer different questions.
  EOT
}

output "dns_servers" {
  value       = local.dns_servers
  description = <<-EOT
    Derived: every DNS server across all infrastructure networks, de-duplicated and sorted.

    **THE RESOLVERS MUST ALREADY WORK, AND NOTHING HERE CAN REACH THEM.** The deployment joins an Active Directory
    domain, so a syntactically valid address with no resolver behind it produces a deployment that fails hours in,
    during domain join, with an error about the domain rather than about DNS.
  EOT
}

output "infrastructure_ip_pool_total_addresses" {
  value       = local.infrastructure_ip_pool_total_addresses
  description = <<-EOT
    Derived, so **known at plan time**: how many addresses the infrastructure IP pools contain in total, inclusive of
    both ends.

    **THIS POOL SUPPLIES THE INFRASTRUCTURE SERVICES THE DEPLOYMENT CREATES**, not workloads -- workload addressing
    comes from a logical network afterwards. A pool that is too small fails the deployment partway through rather than
    at plan time, and this module cannot tell you how many addresses your deployment template version will consume.

    SO THE NUMBER IS EMITTED RATHER THAN CHECKED AGAINST A FLOOR. Inventing a minimum would be approximating a
    requirement Microsoft has not published for this resource.
  EOT
}

output "intents_with_ignored_overrides" {
  value       = local.intents_with_ignored_overrides
  description = <<-EOT
    Derived, so **known at plan time**: `<intent>:<override>` for every override block that was **supplied but not
    enabled**, and is therefore silently ignored.

    **THIS IS THE SILENT FAILURE THIS RESOURCE IS MOST PRONE TO.** Each of the three override blocks has a separate
    `*_enabled` boolean, and writing the block without setting its toggle is accepted by ARM, applies cleanly, and does
    nothing. Jumbo frames stay off. The QoS policy never applies. Nothing anywhere reports it.

    **REPORTED RATHER THAN REJECTED, BUT ONLY JUST.** A caller could conceivably stage a block ahead of enabling it --
    so it is a judgement rather than an error by this suite's test. A non-empty list is nonetheless almost always a
    defect; read it as one until proven otherwise.
  EOT
}

output "intents_with_empty_overrides" {
  value       = local.intents_with_empty_overrides
  description = <<-EOT
    Derived: `<intent>:<override>` for every override that was **enabled with no block supplied** -- the mirror image of
    `intents_with_ignored_overrides`.

    **THIS ONE IS MORE LIKELY BENIGN.** Enabling an override with nothing to apply generally means the platform's own
    defaults for that category are used, which is a coherent thing to want. It is emitted because the pair is only
    legible together: one list is a configuration that will not apply, the other is a toggle with nothing behind it, and
    a reader looking at only one of them cannot tell which mistake was made.
  EOT
}

output "there_is_no_update_operation_on_this_resource" {
  value       = true
  description = <<-EOT
    Always `true`, and it is the fact that makes every other decision here expensive.

    **EVERY ARGUMENT IS FORCE-NEW, AND THE PROVIDER DOES NOT EVEN DEFINE AN `update` TIMEOUT.** There are exactly three
    operations: create, read and delete. Changing a security default, correcting a node's address, adding a node,
    fixing a VLAN or altering the storage mode all **replace the deployment setting** -- which means redeploying the
    cluster.

    **SO THIS IS NOT A RESOURCE TO ITERATE ON.** Get the scale unit right before the first apply. Microsoft's own
    guidance is to deploy a system through the portal first and use templates for subsequent deployments, which is
    advice about exactly this problem.

    **THIS MODULE'S `timeouts` VARIABLE THEREFORE OFFERS NO `update` ATTRIBUTE.** That is deliberate: object-type
    conversion silently discards unknown keys, so a `timeouts` type carrying `update` would have accepted the value and
    ignored it without a word. Omitting the attribute turns the same mistake into a type error that names it.

    **AND `lifecycle` IS NOT VALID INSIDE A `module` BLOCK**, so a caller cannot add `prevent_destroy` from outside. A
    `CanNotDelete` management lock on the instance's resource group prevents deletion but not replacement -- and
    replacement is the far likelier event.
  EOT
}

output "no_credential_passes_through_this_module" {
  value       = true
  description = <<-EOT
    Always `true`, and it is worth stating positively rather than leaving as an absence.

    **THIS RESOURCE DEPLOYS A CLUSTER THAT NEEDS A LOCAL ADMINISTRATOR ACCOUNT AND A DOMAIN-JOIN ACCOUNT, AND NEITHER
    CREDENTIAL IS AN ARGUMENT.** The schema has no password field, no `protected_settings`, and **no sensitive attribute
    of any kind**. What it takes instead is `secrets_location` -- the URI of a key vault Microsoft's guidance says to
    provision the credentials into out of band.

    SO NEITHER PLAN NOR STATE ACCESS IS CREDENTIAL ACCESS HERE. Nothing secret is in the configuration, nothing secret
    is in the state file, and there is no `sensitive = true` doing partial work. **That is categorically stronger than
    accepting a credential and protecting it**, and it is the pattern to prefer wherever a resource offers it.

    **THE CREDENTIALS STILL EXIST AND STILL MATTER.** They are in the vault, and the principal that reads them is the
    Azure Stack HCI **resource provider's** service principal -- not your identity and not the instance's managed
    identity. Grant it with the cluster module's `resource_provider_object_id`. Read access to that vault is
    administrator-credential access to the cluster, and no role on *this* resource limits it.
  EOT
}

output "arm_accepts_this_long_before_the_hardware_does" {
  value       = true
  description = <<-EOT
    Always `true`. ARM validates the shape of this request; the **hardware** validates its content, hours later.

    | What is wrong | When it fails |
    |---|---|
    | A malformed ID, address, mask, VLAN or version | **At plan**, by this module's own validations. |
    | A two-node cluster with a file-share witness, or a cluster name colliding with a node name | **At plan** -- both rules are published, computable, and enforced here. |
    | An adapter name that does not exist on the nodes | **Hours in**, during network configuration. |
    | DNS servers that do not answer, or a domain that cannot be joined | **Hours in**, during domain join -- reported as a domain error rather than a DNS one. |
    | An IP pool too small for the deployment template version | Partway through, when it runs out. |
    | An override block supplied without its `*_enabled` toggle | **Never.** It applies cleanly and does nothing. |
    | Credentials in the vault that are wrong or expired | Hours in, and the error describes the domain or the node. |

    **MICROSOFT DOCUMENTS THE DEPLOYMENT AS TAKING 2.5 TO 3 HOURS**, with one step accounting for 40 to 45 minutes. A
    failure late in that window costs the whole window, and because everything is force-new the retry is a fresh
    deployment rather than a resumption.

    **THIS IS ALSO WHY THE `Validate` MODE EXISTS IN MICROSOFT'S OWN TOOLING** -- their ARM template flow runs a
    validation-only pass first, then redeploys. Terraform has no equivalent of that here, so the plan-time checks in
    this module are doing the job that pass would otherwise do, as far as they can reach.
  EOT
}

output "this_deployment_creates_the_custom_location_the_rest_of_the_family_needs" {
  value       = true
  description = <<-EOT
    Always `true`, and it is the structural fact that explains the whole family's ordering.

    Five modules -- the logical network, storage path, marketplace gallery image, virtual hard disk and network
    interface -- each require a `custom_location_id`. **That custom location is created by this deployment**, named by
    `scale_unit.optional_service.custom_location`; the provider's wording is that it "will be created after the
    deployment is completed".

    **IT IS NOT A TERRAFORM RESOURCE, SO ITS ID IS NOT AN ATTRIBUTE OF ANYTHING.** There is nothing in the dependency
    graph for the five children to reference, which means the ordering **cannot be expressed as a Terraform
    dependency**. In practice: apply the instance and this deployment, then resolve the custom location's ID with a
    `data` block or a later run, then apply the children.

    A COMPOSITION THAT TRIES TO DO ALL OF IT IN ONE APPLY FAILS ON THE CHILDREN, NOT ON THE DEPLOYMENT -- which is a
    confusing place for it to fail, and the reason this is stated as an output rather than a footnote.
  EOT
}

output "this_resource_has_no_tags_attribute_so_the_module_carries_no_tags_variable" {
  value       = true
  description = <<-EOT
    Always `true`. `azurerm_stack_hci_deployment_setting` exposes **no `tags` attribute**, so this module has no `tags`
    variable -- and it has no `location` or `resource_group_name` either. It is a child of the instance and inherits its
    placement.

    **TAG THE INSTANCE INSTEAD.** `azurerm_stack_hci_cluster` is the only taggable resource in this part of the family;
    the extension has no `tags` either. A governance query expecting to find every Azure Local component by tag will
    find the instance and the five custom-location children, and neither this resource nor an extension.

    THE UNIVERSAL TAIL HERE IS `timeouts` ALONE -- and even that is three keys rather than four, because there is no
    update operation.
  EOT
}

output "this_is_an_arc_projected_resource_so_azure_state_can_diverge_from_the_hardware" {
  value       = true
  description = <<-EOT
    Always `true`. The request is routed through **Azure Arc** to physical machines in your own datacentre.

    SO APPLIES ARE SLOW AND VARIABLE -- the provider's six-hour create default against a documented 2.5-3 hour
    deployment -- and if Arc connectivity degrades on any node, the failure is reported in terms of Azure while the
    fault is on-premises.

    **AND ARM STATE CAN OUTLIVE THE CLUSTER.** A deployment setting record persists after a cluster is rebuilt or
    decommissioned by hand, and Terraform still considers it current. Because there is no update operation, there is
    also no gentle way to reconcile: the record either matches the hardware or it does not, and correcting it is a
    replacement.
  EOT
}

output "the_product_is_now_called_azure_local_but_arm_and_terraform_still_say_stack_hci" {
  value       = "Microsoft.AzureStackHCI/clusters/deploymentSettings"
  description = <<-EOT
    The ARM type, emitted as a string because three names are in play for one product.

    **MICROSOFT RENAMED AZURE STACK HCI TO "AZURE LOCAL" IN LATE 2024, AND NEITHER THE ARM NAMESPACE NOR THE TERRAFORM
    RESOURCE NAME CHANGED.** Current documentation -- including the deployment guidance this module's rules come from --
    lives under `learn.microsoft.com/azure/azure-local`; the resource is `azurerm_stack_hci_deployment_setting`.

    **THIS IS A RENAME, NOT A DEPRECATION.** The resource is current and is not flagged deprecated in the pinned
    provider's schema.
  EOT
}

output "secure_by_default_is_partly_applicable_here_and_this_is_exactly_where" {
  value       = true
  description = <<-EOT
    Always `true`. Four arguments are required and the scale unit's own required fields run to a dozen more, so **there
    is no empty call to make safe**. But this is the one resource in the Azure Local family with a **real security
    surface**, so the rule applies further here than anywhere else in it -- and the module still does not flip a single
    default. That needs justifying rather than asserting.

    **THE TEN SECURITY BOOLEANS ARE LEFT UNSET, DELIBERATELY.** The provider leaves them unset and the platform's own
    defaults govern, and those defaults are generally the hardened ones. Flipping them to `true` in this module would
    look like hardening and would in fact do something different: it would pin a value that is currently tracking the
    platform, and **every one of them is force-new**, so a future platform default this module then contradicted could
    only be reconciled by redeploying the cluster. Reporting the three states separately -- enabled, disabled, unset --
    is more honest than choosing, and `security_features_unset` says plainly that an unset field cannot be evidenced in
    an audit.

    THE COMPENSATIONS THIS SUITE PRESCRIBES ARE APPLIED IN FULL, AND ALL THREE ARE AVAILABLE HERE:

    - **Enforce what is published.** Four closed value sets (`witness_type`, `configuration_mode`, `traffic_type`,
      `network_direct`); the published `name_prefix` limits; the published version format; the two published cross-field
      rules (two-node witness, cluster-versus-node name); the IEEE 802.1Q VLAN and 802.1p priority ranges; the
      percentage bounds on SMB bandwidth; contiguous subnet masks.
    - **Name the restrictive fact inside the error message.** That a custom location is *created* by this resource
      rather than consumed; that Arc machine IDs are not Azure VM IDs; that `azure_service_endpoint` is a suffix and not
      a URL; that `subnet_mask` is a mask and not a prefix length; that `witness_path` needs doubled backslashes; that
      Microsoft's ARM guidance allows an empty witness type where the provider does not.
    - **Emit what cannot be verified.** That ARM accepts this long before the hardware does, with a table of when each
      class of error surfaces; that overrides supplied without their toggle are silently ignored; which witness field is
      ignored; that the Arc IDs and the node list cannot be cross-checked; that the IP pool's sufficiency is unknowable
      here; and that there is no update operation at all.

    **THE STRONGEST SECURITY PROPERTY OF THIS MODULE IS AN ABSENCE.** It deploys a cluster with a local administrator
    account and a domain-join account and **accepts neither credential** -- see
    `no_credential_passes_through_this_module`. Nothing secret is in the configuration or the state file, because the
    schema offers nowhere to put it.
  EOT
}
