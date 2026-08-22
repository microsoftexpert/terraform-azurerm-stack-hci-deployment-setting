# ☁️ Azure **Local Deployment Setting** Terraform Module

> Deploys an Azure Local (Azure Stack HCI) instance — nodes, networking, storage and the security baseline — and creates
> the custom location the rest of the family depends on. Targets `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D%201.12.0-7B42BC?logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure&logoColor=white)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](#)
[![Resources](https://img.shields.io/badge/1%20resource%20%2F%205%20inputs-2E7D32)](#)
[![Posture](https://img.shields.io/badge/create--only-004578)](#)

---

## 🧩 Overview

- 🏗️ Creates **one** `azurerm_stack_hci_deployment_setting` named `this` — the resource that actually deploys the
  cluster. Microsoft documents the process as taking **2.5 to 3 hours**.
- 🧩 Models the entire scale unit as **one variable**, because two rules Microsoft publishes span its nested blocks and a
  `validation` block may only reference its own variable. Split up, **neither rule would be enforceable at all.**
- ✅ Enforces both of those rules at plan time: a **two-node cluster must use a `Cloud` witness**, and the **cluster name
  must differ from every node name**.
- 🗺️ Emits `custom_location_name` — the custom location **this deployment creates**, which five sibling modules cannot
  function without and which no Terraform dependency can express.
- 🔐 Reports the ten security defaults **three ways** — enabled, disabled, and unset — because collapsing unset into
  "off" would be false, and every one of them is force-new.
- 🔑 **Accepts no credential at all.** The deployment needs a local administrator account and a domain-join account; the
  schema has nowhere to put either. It takes a key vault **URI** instead.
- 🚩 Flags the silent failure this resource is most prone to: an override block supplied without its `*_enabled` toggle
  applies cleanly and **does nothing**.

> 💡 **Why it matters:** this resource has **no update operation** — the provider does not even define an `update`
> timeout. Every argument is force-new, so correcting a VLAN, a node address or a security default means redeploying the
> cluster. Three hours of hardware work sits behind one apply, and the plan is the last cheap place to be wrong.

---

## ❤️ Support this project

If this module saved you time:

- ⭐ **Star the repository** — it is the cheapest possible thank-you.
- 💼 **Connect on LinkedIn:** [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart TB
  ARCM["Azure Arc machine resources, one per physical node"]
  KV["key vault holding the deployment credentials (out of band)"]
  CLU["terraform-azurerm-stack-hci-cluster"]
  DS["terraform-azurerm-stack-hci-deployment-setting"]
  RP["Stack HCI resource provider service principal reads the vault"]
  CL["custom location -- CREATED by this deployment"]
  ARC["arcSettings/default -- created by this deployment"]
  EXT["terraform-azurerm-stack-hci-extension"]
  CHILD["five custom-location children: logical-network, storage-path, marketplace-gallery-image, virtual-hard-disk, network-interface"]

  CLU -->|"id as stack_hci_cluster_id"| DS
  ARCM -->|"arc_resource_ids"| DS
  KV -->|"URI as scale_unit secrets_location"| DS
  CLU -->|"resource_provider_object_id granted on"| RP
  RP -->|"reads credentials from"| KV
  DS -->|"deployment creates"| CL
  DS -->|"deployment creates"| ARC
  CL -->|"custom_location_id, resolved in a LATER run"| CHILD
  ARC -->|"arc_setting_id"| EXT

  style DS fill:#0078D4,stroke:#004578,color:#ffffff
  style CL fill:#004578,stroke:#00335c,color:#ffffff
  style CLU fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style ARCM fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style KV fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style RP fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style ARC fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style EXT fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style CHILD fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
```

**The two edges leaving the highlighted node are the ones to read.** This deployment *creates* the custom location and
the Arc setting — neither is an input to it, and neither is a resource Terraform manages. The five custom-location
children therefore cannot be wired to it in the graph; they are applied afterwards.

---

## 🧬 What this module builds

```mermaid
flowchart TB
  SCALARS["stack_hci_cluster_id, arc_resource_ids, deployment_version"]
  SU["scale_unit -- ONE variable, because two published rules span its nested blocks"]
  IDENT["name_prefix, domain_fqdn, AD OU path, secrets_location (a key vault URI, never a secret)"]
  SEC["ten security booleans: BitLocker boot and data, Credential Guard, DRTM, HVCI, WDAC, side-channel, SMB signing, SMB cluster encryption, drift control"]
  CLUB["cluster: name, witness_type, witness_path, cloud_account_name, azure_service_endpoint"]
  NODES["physical_node list: name plus management IPv4"]
  INFRA["infrastructure_network list: gateway, subnet_mask, dns_server, ip_pool"]
  HOST["host_network: intent list plus storage_network list, with three override blocks each gated by its own toggle"]
  OPT["optional_service: custom_location -- a NAME, because it does not exist yet"]
  THIS["azurerm_stack_hci_deployment_setting.this"]
  ARC["Azure Arc"]
  HW["physical machines -- 2.5 to 3 hours of real deployment"]
  OUTID["id -- a child of the instance"]
  CREATED["deployment creates: the custom location, and arcSettings/default"]
  DERIVED["derived: node_count, witness_in_use, witness_field_ignored, security split three ways, ignored and empty overrides, pool size"]

  SCALARS --> THIS
  IDENT --> SU
  SEC --> SU
  CLUB --> SU
  NODES --> SU
  INFRA --> SU
  HOST --> SU
  OPT --> SU
  SU --> THIS
  THIS -->|"routed through"| ARC
  ARC -->|"deploys"| HW
  THIS --> OUTID
  THIS --> CREATED
  THIS --> DERIVED

  style THIS fill:#0078D4,stroke:#004578,color:#ffffff
  style CREATED fill:#004578,stroke:#00335c,color:#ffffff
  style SCALARS fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style SU fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style IDENT fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style SEC fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style CLUB fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style NODES fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style INFRA fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style HOST fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style OPT fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style ARC fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style HW fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style OUTID fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
  style DERIVED fill:#f2f4f7,stroke:#98a2b3,color:#1d2939
```

**Resource inventory**

| Resource | Count | Notes |
|---|---|---|
| `azurerm_stack_hci_deployment_setting` | 1 (`this`) | The keystone. No owned children, and the deepest nested variable in this library. |

Twelve nested blocks, roughly fifty leaf fields, and **one variable** holding all of them.

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None in this module.** The caller configures `provider "azurerm" { features {} }`, authentication and subscription. |
| Module version | `v1.0.0` |

**Schema notes that bite** — names, types, cardinality and the absence of any sensitive attribute from the pinned
provider's binary schema; force-new facts and published value sets from the provider's resource documentation, because
**the binary schema carries no force-new marker at all**; deployment behaviour and the two cross-field rules from
Microsoft's Azure Local documentation:

- 🔴 **Every argument is force-new, and the provider does not even define an `update` timeout.** Create, read, delete —
  that is all. Changing anything **redeploys the cluster**.
- 🔴 **`version` is the provider's argument name and Terraform reserves it.** `variable "version"` is a hard parse
  error, confirmed with a throwaway configuration rather than assumed. Carried here as `deployment_version`.
- 🔴 **`scale_unit.optional_service.custom_location` is a NAME**, because the custom location does not exist yet — the
  provider's wording is that it "will be created after the deployment is completed". Five siblings need its ID, which is
  not an attribute of anything in the graph, so **the ordering cannot be a Terraform dependency**.
- 🔴 **`secrets_location` is a key vault URI, not a secret.** The credentials go into the vault out of band, and the
  Azure Stack HCI **resource provider's** service principal reads them.
- ⚠️ **Both witness fields are required regardless of which one applies.** Every configuration supplies a
  `cloud_account_name` *and* a `witness_path`, and nothing reports which was ignored — see `witness_field_ignored`.
- ⚠️ **Microsoft's ARM guidance permits an empty `witness_type` for clusters larger than two nodes. The provider does
  not** — it is required with two legal values. This module follows the provider and says so in the error message.
- ⚠️ **Each override block is gated by its own `*_enabled` boolean**, and supplying the block without the toggle applies
  cleanly and does nothing. **No error at any layer.**
- ⚠️ **Several numeric fields are typed as strings**: `vlan_id`, `jumbo_packet`, `bandwidth_percentage_smb`, both
  `priority_value8021_action_*` fields, and `enable_iov` — which reads like a boolean and is not.
- ⚠️ **`subnet_mask` is a mask, not a prefix length** (`"255.255.255.0"`, never `"24"`), and
  **`azure_service_endpoint` is a suffix, not a URL** (`core.windows.net`).
- ⚠️ **`witness_path` is a UNC path and needs doubled backslashes in HCL.** A single one is an invalid escape sequence
  and fails to parse **before** any validation runs, with a message that never mentions paths.
- ⚠️ **`load_balancing_algorithm`, `enable_iov` and `network_direct_technology` are not enumerated** — the last is
  described as OEM-guided with `RoCEv2` as an example. None is enforced, because a closed check would reject a legal
  value.
- ℹ️ **Create defaults to six hours**, delete to one, read to five minutes — generous against a documented 2.5–3 hour
  deployment, but a late failure consumes most of it.
- ℹ️ **No `tags`, `location` or `resource_group_name` on this resource.** It is a child of the instance.
- ℹ️ **The product is Azure Local; ARM and Terraform still say Stack HCI.** A rename, not a deprecation.

---

## 🔑 Required Azure RBAC Roles / Permissions

| Scope | Role / permission | Why |
|---|---|---|
| The Azure Local instance (or its resource group) | **Azure Stack HCI Administrator** | Deploying an instance is cluster administration. |
| Each Arc machine's resource group | **Azure Connected Machine Resource Administrator** | The deployment acts on the registered machines. |
| The key vault named by `secrets_location` | **Key Vault Secrets User**, granted to the cluster module's `resource_provider_object_id` | **Not your identity, and not the instance's managed identity.** The resource provider's service principal reads the deployment credentials. Missing this grant is the classic cause of a deployment that fails hours in. |

> 🔒 **Neither plan nor state access is credential access — and this is the strongest position in the family.** The
> schema has **no sensitive attribute of any kind**: no password field, no `protected_settings`. The deployment needs a
> local administrator account and a domain-join account and **neither is an argument.** Nothing secret is in the
> configuration or the state file, and there is no `sensitive = true` doing partial work.
>
> That is a third distinct answer within one family: the extension holds a secret Azure never returns, the network
> interface holds none at all, and this resource holds none **and names where they live**. Each is re-derived per
> resource.
>
> ⚠️ **`secrets_location` is deliberately not sensitive.** It is an endpoint address that appears in the vault's own
> portal blade; redacting it would break plan review while protecting nothing.
>
> 🔴 **What no Azure role constrains.** Read access to that key vault is **administrator-credential access to the
> cluster** — the credentials are real, they are just not here. And this configuration fixes the security baseline for
> the life of the cluster: all ten booleans are force-new, so reversing any of them means redeploying.

---

## Azure Prerequisites

- **An `azurerm_stack_hci_cluster` record** for the instance. This resource configures it; it does not create it.
- **Every node registered with Azure Arc**, all on the same OS version, with the same network adapter configuration, and
  with deployment permissions assigned.
- **A key vault holding the deployment credentials**, provisioned out of band, with the **resource provider's** service
  principal granted read access.
- **Active Directory prepared** — domain reachable, organizational unit created, DNS resolving. The domain join happens
  partway through, and a DNS fault is reported as a domain error.
- **The adapter names, switch configuration and OEM-guided values confirmed against the hardware.** None is verifiable
  from Azure.
- **A deployment template version Azure recognises.** A well-formed version that does not exist fails at apply.
- The caller configures `provider "azurerm" { features {} }`; this module declares no provider block.

---

## 📁 Module Structure

```
terraform-azurerm-stack-hci-deployment-setting/
├── providers.tf    # required_version >= 1.12.0, azurerm ~> 4.0. No provider block.
├── variables.tf    # 5 typed inputs, 39 validations. No tags -- the resource has none.
├── main.tf         # locals for every derived fact, then the single keystone resource.
├── outputs.tf      # id first, then the echoes, the derived collections, and the constants.
├── README.md       # this file.
├── SCOPE.md        # the cross-module contract.
├── LICENSE         # MIT.
└── .gitignore      # the canonical library ignore file.
```

---

## ⚙️ Quick Start

```hcl
provider "azurerm" {
  features {}
}

module "deployment" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stack-hci-deployment-setting.git?ref=v1.0.0"

  stack_hci_cluster_id = module.azlocal.id
  arc_resource_ids     = var.arc_machine_ids
  deployment_version   = "10.0.0.0"

  scale_unit = [{
    name_prefix                               = "azl"
    domain_fqdn                               = "contoso.com"
    active_directory_organizational_unit_path = "OU=HCI01,DC=contoso,DC=com"
    secrets_location                          = "https://kv-azlocal-01.vault.azure.net/"

    cluster = {
      name                   = "azlocal-fc-01"
      azure_service_endpoint = "core.windows.net"
      cloud_account_name     = "stazlocalwitness01"
      witness_type           = "Cloud"
      witness_path           = "\\\\fileserver\\witness"
    }

    optional_service = { custom_location = "cl-azlocal-eastus2" }
    storage          = { configuration_mode = "Express" }

    physical_node = [
      { name = "azl-node-1", ipv4_address = "10.60.0.11" },
      { name = "azl-node-2", ipv4_address = "10.60.0.12" },
    ]

    infrastructure_network = [{
      gateway     = "10.60.0.1"
      subnet_mask = "255.255.255.0"
      dns_server  = ["10.60.1.10"]
      ip_pool     = [{ starting_address = "10.60.0.20", ending_address = "10.60.0.40" }]
    }]

    host_network = {
      intent = [{
        name         = "converged"
        adapter      = ["Port1", "Port2"]
        traffic_type = ["Compute", "Storage", "Management"]
      }]
      storage_network = [{
        name                 = "Storage1"
        network_adapter_name = "Port1"
        vlan_id              = "711"
      }]
    }
  }]
}
```

> ℹ️ The caller owns the provider block, authentication and the mandatory `features {}`.
>
> 🔴 **That is the smallest legal call and it is not small.** Twelve of the scale unit's fields are required. There is no
> empty call to make safe, and the ten security booleans are left unset — see example 4.
>
> ⚠️ **`witness_type = "Cloud"` is not a style choice here.** With two nodes, Microsoft requires it, and this module
> enforces it.

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Typical source |
|---|---|---|
| `stack_hci_cluster_id` | `string` | `module.azlocal.id` from `terraform-azurerm-stack-hci-cluster` |
| `arc_resource_ids` | `list(string)` | The Arc machine registrations for the nodes |
| `deployment_version` | `string` | Caller |
| `scale_unit` | `list(object(...))` | Caller. `secrets_location` is a key vault **URI**. |
| `timeouts` | `object({ create, read, delete })` | Caller. **Three keys.** |

**Emits**

| Output | Consumed by |
|---|---|
| `id` | `depends_on` for the extension and anything awaiting the custom location |
| `custom_location_name` | The five custom-location children, resolved to an ID in a later run |
| `security_features_disabled` / `_unset` / `_enabled` | Policy checks and plan review |
| `node_count`, `witness_in_use`, `witness_field_ignored` | Review |
| `intents_with_ignored_overrides` | Plan review — the silent failure |
| The remaining derived collections and constants | Network, data-protection and change review |

---

## 📚 Example Library

<details><summary><strong>1 · A two-node cluster, and the rule that comes with it</strong></summary>

```hcl
scale_unit = [{
  # ... identity, networking and storage as in Quick Start ...

  cluster = {
    name                   = "azlocal-fc-01"
    azure_service_endpoint = "core.windows.net"
    cloud_account_name     = "stazlocalwitness01"
    witness_type           = "Cloud" # required, because there are two nodes
    witness_path           = "\\\\fileserver\\witness"
  }

  physical_node = [
    { name = "azl-node-1", ipv4_address = "10.60.0.11" },
    { name = "azl-node-2", ipv4_address = "10.60.0.12" },
  ]
}]
```

> ✅ **Rejected if `witness_type` were `"FileShare"` here.** Microsoft documents that a two-node cluster must use a cloud
> witness: with two votes there is no tie-break, and a file-share witness in the same fault domain cannot arbitrate a
> split.
>
> 💡 **This is a published rule that is computable from the inputs, so this suite enforces it rather than reporting it**
> — and it is enforceable **only** because the witness type and the node count are both inside `scale_unit`. See
> example 3.

</details>

<details><summary><strong>2 · The cluster name must differ from every node name</strong></summary>

```hcl
# Rejected: the cluster name is also a node name.
cluster       = { name = "azl-node-1", ... }
physical_node = [{ name = "azl-node-1", ipv4_address = "10.60.0.11" }, ...]

# Correct: distinct names.
cluster       = { name = "azlocal-fc-01", ... }
physical_node = [{ name = "azl-node-1", ipv4_address = "10.60.0.11" }, ...]
```

> ✅ **Microsoft documents this explicitly** — the instance name "must be different from any of the node names". The
> cluster name represents the cluster in Azure and cannot also be a member of it.
>
> 💡 The comparison is **case-insensitive**, because Windows names are.
>
> ℹ️ **The cluster module reports this same rule and cannot enforce it**, because the node names are not inputs there.
> That asymmetry is stated in both modules rather than left as an apparent inconsistency.

</details>

<details><summary><strong>3 · Why the scale unit is one variable</strong></summary>

```hcl
# What this module does:
variable "scale_unit" {
  type = list(object({
    cluster       = object({ witness_type = string, name = string, ... })
    physical_node = list(object({ name = string, ipv4_address = string }))
    # ...
  }))

  validation {
    # Legal: both operands are inside THIS variable.
    condition = alltrue([
      for s in var.scale_unit :
      length(s.physical_node) != 2 ? true : lower(trimspace(s.cluster.witness_type)) == "cloud"
    ])
  }
}

# What separate variables could NOT do:
#   variable "cluster" {
#     validation {
#       # Rejected by Terraform: a validation may only reference its own variable.
#       condition = length(var.physical_node) != 2 || var.cluster.witness_type == "Cloud"
#     }
#   }
```

> 💡 **This is not a stylistic grouping.** A `validation` block may only reference the variable it is attached to, so a
> rule spanning two nested blocks is enforceable **only** if both blocks are in one variable. Split up, both of
> Microsoft's published rules would have had to be demoted to comments.
>
> ℹ️ It also removes any validation-suppression question: suppression is per-variable, and every check here references
> only `scale_unit`.
>
> ⚠️ **And it has a hard boundary — see example 12.** `arc_resource_ids` is a *different* variable, so the one
> comparison that crosses out of `scale_unit` is a report rather than a check.

</details>

<details><summary><strong>4 · The ten security defaults, set explicitly</strong></summary>

```hcl
scale_unit = [{
  # ...

  bitlocker_boot_volume_enabled   = true
  bitlocker_data_volume_enabled   = true
  credential_guard_enabled        = true
  drtm_protection_enabled         = true
  hvci_protection_enabled         = true
  side_channel_mitigation_enabled = true
  smb_cluster_encryption_enabled  = true
  smb_signing_enabled             = true
  wdac_enabled                    = true
  drift_control_enabled           = true
}]

output "posture" {
  value = {
    on    = module.deployment.security_features_enabled
    off   = module.deployment.security_features_disabled  # []
    unset = module.deployment.security_features_unset     # []
  }
}
```

> 🔒 **Set all ten explicitly for anything facing an audit.** An unset field cannot be evidenced: the configuration does
> not say what the cluster does, and the answer depends on a platform default that can change between deployment
> template versions.
>
> 🔴 **Every one of them is force-new.** Turning a protection back on later does not update the deployment — it replaces
> it, which means redeploying the cluster. So a `false` is a decision with a very expensive reversal, and that is why it
> belongs in plan review rather than a post-deployment audit.
>
> 💡 `drift_control_enabled` is the one to think hardest about: it governs whether the platform re-applies these
> baselines over time.

</details>

<details><summary><strong>5 · Why the module does not default them to `true`</strong></summary>

```hcl
scale_unit = [{
  # No security booleans set at all -- the platform's defaults govern.
}]

output "nothing_was_decided" {
  value = module.deployment.security_features_unset # all ten
}
```

> 💡 **This module deliberately does not flip these defaults, and that needs justifying rather than asserting.** Setting
> them to `true` here would look like hardening and would in fact do something different: it would **pin** a value that
> is currently tracking the platform. Since every field is force-new, a future platform default that this module then
> contradicted could only be reconciled by **redeploying the cluster**.
>
> ℹ️ **So the three states are reported separately instead.** `true` is a deliberate protection, `false` is a deliberate
> weakening, and **unset is a decision not made** — not the same as "off". The platform's defaults are generally the
> hardened ones, so calling them "off" would be false.

</details>

<details><summary><strong>6 · Converged networking on a two-port node</strong></summary>

```hcl
host_network = {
  intent = [{
    name         = "converged"
    adapter      = ["Port1", "Port2"]
    traffic_type = ["Compute", "Storage", "Management"]
  }]

  storage_network = [{
    name                 = "Storage1"
    network_adapter_name = "Port1"
    vlan_id              = "711"
  }]
}

output "converged" {
  value = module.deployment.converged_intents # ["converged"]
}
```

> 💡 **A converged intent is normal and often correct** — it is what a two-port node usually needs. It is emitted because
> it is a real performance trade-off otherwise buried three levels deep: compute, storage and management traffic sharing
> physical adapters means storage traffic competes with everything else.
>
> ⚠️ **`vlan_id` is a STRING** even though the value is a number — `"711"`, with quotes. The 1–4094 range this module
> enforces comes from **IEEE 802.1Q**, which reserves 0 and 4095; the provider publishes no range at all.
>
> ⚠️ **The adapter names must match the hardware**, and nothing here can check that. A wrong name fails hours in, during
> network configuration.

</details>

<details><summary><strong>7 · Separated storage networking with QoS</strong></summary>

```hcl
host_network = {
  intent = [
    {
      name         = "management-compute"
      adapter      = ["Port1", "Port2"]
      traffic_type = ["Compute", "Management"]
    },
    {
      name         = "storage"
      adapter      = ["Port3", "Port4"]
      traffic_type = ["Storage"]

      qos_policy_override_enabled = true # REQUIRED, or the block below does nothing
      qos_policy_override = {
        bandwidth_percentage_smb          = "50"
        priority_value8021_action_cluster = "7"
        priority_value8021_action_smb     = "3"
      }
    },
  ]

  storage_network = [
    { name = "Storage1", network_adapter_name = "Port3", vlan_id = "711" },
    { name = "Storage2", network_adapter_name = "Port4", vlan_id = "712" },
  ]
}
```

> 🔴 **`qos_policy_override_enabled = true` is not optional here.** Without it the block is accepted, applies cleanly and
> **does nothing** — see example 8.
>
> ⚠️ **All three QoS values are strings.** `bandwidth_percentage_smb` is bounded 0–100 because the provider describes it
> as a percentage, which makes the bounds arithmetic rather than invented. The two `priority_value8021_action_*` fields
> are bounded 0–7 from **IEEE 802.1p**, which defines the priority code point as three bits.

</details>

<details><summary><strong>8 · The silent failure: an override with no toggle</strong></summary>

```hcl
intent = [{
  name         = "storage"
  adapter      = ["Port3"]
  traffic_type = ["Storage"]

  # Supplied, NOT enabled -- silently ignored.
  adapter_property_override = {
    jumbo_packet   = "9014"
    network_direct = "Enabled"
  }
}]

output "will_not_apply" {
  value = module.deployment.intents_with_ignored_overrides
  # ["storage:adapter_property_override"]
}
```

> 🔴 **This is the failure this resource is most prone to, and it produces no error anywhere.** Each of the three
> override blocks has its own `*_enabled` boolean. Write the block without setting the toggle and ARM accepts it, the
> deployment succeeds, and jumbo frames stay off.
>
> ⚠️ **Reported rather than rejected, but only just.** A caller could conceivably stage a block ahead of enabling it, so
> by this suite's report-versus-reject test it is a judgement. **A non-empty list is nonetheless almost always a defect
> — read it as one until proven otherwise.**
>
> 💡 The mirror image, `intents_with_empty_overrides`, is usually benign: a toggle with no block generally means the
> platform's defaults for that category apply. The pair is only legible together, which is why both are emitted.

</details>

<details><summary><strong>9 · Infrastructure networking, and what the mask is not</strong></summary>

```hcl
infrastructure_network = [{
  gateway     = "10.60.0.1"
  subnet_mask = "255.255.254.0" # a MASK, not a prefix length
  dns_server  = ["10.60.1.10", "10.60.1.11"]

  ip_pool = [
    { starting_address = "10.60.0.20", ending_address = "10.60.0.40" },
    { starting_address = "10.60.0.60", ending_address = "10.60.0.69" },
  ]
}]

output "pool_size" {
  value = module.deployment.infrastructure_ip_pool_total_addresses # 31
}
```

> ⚠️ **`subnet_mask` takes a mask.** `"255.255.255.0"`, never `"24"` or `"/24"`. The module also rejects a
> **non-contiguous** mask such as `"255.255.0.255"` — a mask's set bits must be contiguous from the left, which is a
> property of IPv4 addressing rather than something the provider publishes, and the same class of authority as IEEE
> 802.1Q.
>
> 💡 **An inverted pool range is rejected**, not reported: the ordering is inherent in the field names and no caller
> could have meant it.
>
> ⚠️ **The pool size is emitted and not checked against a floor.** This pool supplies the infrastructure services the
> deployment creates, and this module cannot know how many addresses your template version consumes — inventing a
> minimum would be approximating an unpublished requirement. Too small fails partway through the deployment.
>
> ⚠️ **The DNS servers must already resolve.** The deployment joins Active Directory hours in, and a DNS fault surfaces
> as a domain error.

</details>

<details><summary><strong>10 · Switchless storage for a small cluster</strong></summary>

```hcl
host_network = {
  storage_connectivity_switchless_enabled = true
  storage_auto_ip_enabled                 = true

  intent          = [{ name = "converged", adapter = ["Port1", "Port2"], traffic_type = ["Compute", "Storage", "Management"] }]
  storage_network = [{ name = "Storage1", network_adapter_name = "Port1", vlan_id = "711" }]
}

output "topology" {
  value = {
    switchless = module.deployment.storage_is_switchless # true
    auto_ip    = module.deployment.storage_auto_ip       # true
  }
}
```

> 💡 **Switchless is a real topology with a real ceiling** — nodes cross-connected directly, normally for two- and
> three-node clusters where that is cheaper than a pair of storage switches.
>
> 🔴 **It constrains how far the cluster can later grow, and it is force-new.** Moving to a switched topology means
> redeploying, so this is a decision to make against the cluster's expected lifetime rather than its initial size.

</details>

<details><summary><strong>11 · The key vault, and the credential this module never sees</strong></summary>

```hcl
scale_unit = [{
  # A URI. Not a secret, not a vault name, not a Resource ID.
  secrets_location = "https://kv-azlocal-01.vault.azure.net/"
  # ...
}]

# The grant that makes it work -- against the RESOURCE PROVIDER's principal.
resource "azurerm_role_assignment" "rp_reads_deployment_secrets" {
  scope                = var.deployment_key_vault_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = module.azlocal.resource_provider_object_id
}

output "vault" {
  value = module.deployment.key_vault_host # "kv-azlocal-01.vault.azure.net"
}
```

> 🔒 **This module accepts no credential at all, and that is worth stating positively.** The deployment needs a local
> administrator account and a domain-join account; the schema has **no password field, no `protected_settings`, and no
> sensitive attribute of any kind.** Nothing secret is in the configuration or the state file, and there is no
> `sensitive = true` doing partial work. **That is categorically stronger than accepting a credential and protecting
> it.**
>
> 🔑 **The credentials still exist and still matter.** They are in the vault, and the principal that reads them is the
> Azure Stack HCI **resource provider's** service principal — not your identity and not the instance's managed identity.
> Read access to that vault is administrator-credential access to the cluster, and **no role on this resource limits
> it.**
>
> ⚠️ Missing that role assignment is the classic cause of a deployment that fails hours in.

</details>

<details><summary><strong>12 · The boundary of the one-variable technique</strong></summary>

```hcl
module "deployment" {
  # ...
  arc_resource_ids = [
    "/subscriptions/.../Microsoft.HybridCompute/machines/azl-node-1",
    "/subscriptions/.../Microsoft.HybridCompute/machines/azl-node-2",
  ]

  scale_unit = [{
    physical_node = [
      { name = "azl-node-1", ipv4_address = "10.60.0.11" },
      { name = "azl-node-2", ipv4_address = "10.60.0.12" },
      { name = "azl-node-3", ipv4_address = "10.60.0.13" }, # three nodes, two Arc IDs
    ]
    # ...
  }]
}

output "counts_disagree" {
  value = module.deployment.arc_id_count_matches_node_count # false
}

output "compare_by_hand" {
  value = {
    arc  = module.deployment.arc_machine_names
    node = module.deployment.physical_node_names
  }
}
```

> ⚠️ **A `false` is always a mistake, and it is deliberately a report rather than a rejection.** The two lists are inputs
> to **different variables**, and a `validation` block may only reference its own variable — so this comparison cannot be
> a check without moving one list inside the other, which would misrepresent the provider's schema.
>
> 💡 **That is the honest boundary of the technique in example 3.** It reaches everything inside `scale_unit` and nothing
> outside it. The two published rules that *are* enforced both live inside; this one crosses out.
>
> 🔴 **A matching count is still not proof.** The Arc IDs carry Arc-registration names and `physical_node` carries
> cluster names; nothing here can confirm they describe the same hardware. Read the two lists side by side.

</details>

<details><summary><strong>13 · The rejections, and what each message says instead</strong></summary>

```hcl
# Rejected: a custom location -- which this resource CREATES rather than consumes.
stack_hci_cluster_id = var.custom_location_id

# Rejected: an Arc machine ID in the cluster field, or a cluster ID in the Arc list.
stack_hci_cluster_id = var.arc_machine_ids[0]
arc_resource_ids     = [module.azlocal.id]

# Rejected: an Azure VM cannot be an Azure Local node.
arc_resource_ids = ["/subscriptions/.../Microsoft.Compute/virtualMachines/vm1"]

# Rejected: a duplicate node.
arc_resource_ids = [local.node1_id, local.node1_id]

# Rejected: a source-control-style version.
deployment_version = "v10.0.0.0"

# Rejected: a name_prefix over 8 characters; a URL in azure_service_endpoint;
# a prefix length in subnet_mask; a Resource ID in custom_location.
name_prefix            = "way-too-long"
azure_service_endpoint = "https://core.windows.net"
subnet_mask            = "24"
custom_location        = "/subscriptions/.../customLocations/cl-azlocal"
```

> 🔒 **Each message names the wrong thing rather than reporting a bad string.** The first is the one worth reading twice:
> it says a custom location is not an input **because this deployment creates one** — which is the fact a reader actually
> needs.
>
> 💡 Every Resource-ID check is anchored at both ends, so a child ID or a truncated one is rejected too.
>
> ⚠️ **`witness_path` is the one that fails before any of these.** `"\\fileserver\\witness"` is an invalid HCL escape
> sequence and never reaches a validation — write `"\\\\fileserver\\witness"`, or use a heredoc.

</details>

<details><summary><strong>14 · Raising the timeout, and the `update` that does not exist</strong></summary>

```hcl
module "deployment" {
  # ...
  timeouts = {
    create = "8h"
    delete = "2h"
    # NOTE: there is no `update` attribute on this type, deliberately.
  }
}
```

> 🔴 **There is no update operation on this resource, and the provider does not even define an `update` timeout.** Create,
> read, delete. Every argument is force-new.
>
> 💡 **So this module's `timeouts` type has three attributes rather than four, on purpose.** Object-type conversion
> silently discards unknown keys — a four-key type would have accepted an `update` value and ignored it without a word.
> Omitting the attribute turns the same mistake into a type error that names it.
>
> ℹ️ The provider defaults to **six hours** for create against a documented 2.5–3 hour deployment, so the default is
> generous. Raise it for a large scale unit or a slow link — and expect a failed deployment to consume most of the
> window before reporting.

</details>

<details><summary><strong>15 · 🏗️ End-to-end composition</strong></summary>

```hcl
provider "azurerm" {
  features {}
}

variable "arc_machine_ids" {
  type        = list(string)
  description = "Microsoft.HybridCompute/machines IDs for the nodes, registered with Azure Arc beforehand."
}

variable "deployment_key_vault_id" {
  type        = string
  description = "The key vault holding the deployment credentials. Provisioned out of band."
}

variable "deployment_key_vault_uri" {
  type        = string
  description = "That vault's data-plane URI, e.g. https://kv-azlocal-01.vault.azure.net/"
}

locals {
  # The resource group module takes tags as an input but does not emit them. Neither this
  # resource nor the extension accepts tags at all, so only the instance is tagged.
  common_tags = { environment = "production", platform = "azure-local" }
}

module "rg" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-azlocal"
  location = "eastus2"

  tags = local.common_tags
}

# --- 1. The registration. Fast, and deploys nothing. ---
module "azlocal" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stack-hci-cluster.git?ref=v1.0.0"

  name                = "azlocal-cluster-01"
  resource_group_name = module.rg.name
  location            = "eastus2"

  identity = { type = "SystemAssigned" }

  tags = local.common_tags
}

# --- 2. The grant the deployment cannot proceed without. ---
resource "azurerm_role_assignment" "rp_reads_deployment_secrets" {
  scope                = var.deployment_key_vault_id
  role_definition_name = "Key Vault Secrets User"

  # The RESOURCE PROVIDER's principal, not the instance's identity.
  principal_id = module.azlocal.resource_provider_object_id
}

# --- 3. This module. 2.5-3 hours, and the source of the custom location. ---
module "deployment" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stack-hci-deployment-setting.git?ref=v1.0.0"

  stack_hci_cluster_id = module.azlocal.id
  arc_resource_ids     = var.arc_machine_ids
  deployment_version   = "10.0.0.0"

  scale_unit = [{
    name_prefix                               = "azl"
    domain_fqdn                               = "corp.contoso.com"
    active_directory_organizational_unit_path = "OU=HCI-Prod,OU=Servers,DC=corp,DC=contoso,DC=com"
    secrets_location                          = var.deployment_key_vault_uri

    # All ten set explicitly, so the posture is evidenced rather than inherited.
    bitlocker_boot_volume_enabled   = true
    bitlocker_data_volume_enabled   = true
    credential_guard_enabled        = true
    drift_control_enabled           = true
    drtm_protection_enabled         = true
    hvci_protection_enabled         = true
    side_channel_mitigation_enabled = true
    smb_cluster_encryption_enabled  = true
    smb_signing_enabled             = true
    wdac_enabled                    = true

    # A data-residency decision, not a security one. Refer it to whoever owns
    # data protection where the cluster is installed.
    eu_location_enabled           = false
    episodic_data_upload_enabled  = true
    streaming_data_client_enabled = false

    cluster = {
      # Deliberately NOT any node's name -- enforced at plan time.
      name                   = module.azlocal.name
      azure_service_endpoint = "core.windows.net"
      cloud_account_name     = "stazlocalwitnessprod"

      # Four nodes, so either witness type is legal. With two, Cloud is required.
      witness_type = "Cloud"
      witness_path = "\\\\fileserver\\azlocal-witness"
    }

    # The custom location the five sibling modules need comes from HERE.
    optional_service = { custom_location = "cl-azlocal-prod-eastus2" }

    storage = { configuration_mode = "Express" }

    physical_node = [
      { name = "azl-node-1", ipv4_address = "10.60.0.11" },
      { name = "azl-node-2", ipv4_address = "10.60.0.12" },
      { name = "azl-node-3", ipv4_address = "10.60.0.13" },
      { name = "azl-node-4", ipv4_address = "10.60.0.14" },
    ]

    infrastructure_network = [{
      gateway     = "10.60.0.1"
      subnet_mask = "255.255.255.0"
      dns_server  = ["10.60.1.10", "10.60.1.11"]
      ip_pool     = [{ starting_address = "10.60.0.20", ending_address = "10.60.0.40" }]
    }]

    host_network = {
      intent = [
        {
          name         = "management-compute"
          adapter      = ["Port1", "Port2"]
          traffic_type = ["Compute", "Management"]
        },
        {
          name         = "storage"
          adapter      = ["Port3", "Port4"]
          traffic_type = ["Storage"]

          # Toggle AND block -- the correct pairing.
          adapter_property_override_enabled = true
          adapter_property_override = {
            jumbo_packet              = "9014"
            network_direct            = "Enabled"
            network_direct_technology = "RoCEv2"
          }
        },
      ]

      storage_network = [
        { name = "Storage1", network_adapter_name = "Port3", vlan_id = "711" },
        { name = "Storage2", network_adapter_name = "Port4", vlan_id = "712" },
      ]
    }
  }]

  timeouts = { create = "8h" }

  depends_on = [azurerm_role_assignment.rp_reads_deployment_secrets]
}

# --- 4. A cluster-level agent, on the Arc setting this deployment created. ---
module "monitor_agent" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-stack-hci-extension.git?ref=v1.0.0"

  name           = "AzureMonitorWindowsAgent"
  arc_setting_id = module.azlocal.arc_setting_id
  publisher      = "Microsoft.Azure.Monitor"
  type           = "AzureMonitorWindowsAgent"

  depends_on = [module.deployment]
}

output "azure_local_platform" {
  value = {
    instance_id   = module.azlocal.id
    deployment_id = module.deployment.id

    # The plan-time readiness checks worth reading before a three-hour apply.
    nodes             = module.deployment.physical_node_addresses
    counts_agree      = module.deployment.arc_id_count_matches_node_count
    witness           = module.deployment.witness_in_use
    ignored_field     = module.deployment.witness_field_ignored
    ignored_overrides = module.deployment.intents_with_ignored_overrides
    pool_size         = module.deployment.infrastructure_ip_pool_total_addresses

    posture_off   = module.deployment.security_features_disabled
    posture_unset = module.deployment.security_features_unset

    # A NAME. The custom location does not exist until the deployment finishes.
    custom_location_name = module.deployment.custom_location_name

    agent = module.monitor_agent.extension_identifier
  }
}
```

> 🏗️ **Two of the three ordering edges are not data dependencies, and that is the point.** The role assignment must exist
> before the deployment starts and nothing in the deployment's *arguments* references it — so it is an explicit
> `depends_on`, which is exactly the case that meta-argument exists for. The extension likewise waits on the deployment,
> because the Arc setting it targets does not exist until the deployment creates it.
>
> 🔴 **The five custom-location children are deliberately absent.** They need a Resource ID for a custom location that
> **Terraform never creates**, so it is not an attribute of anything in the graph. Apply them in a later run, or resolve
> the ID with a `data` block once this deployment has finished. A composition that attempts everything in one apply fails
> on the children, not on the deployment — a confusing place for it to fail.
>
> 💡 **Everything in that output block except the two IDs is known at plan time.** Read it before committing to a
> three-hour apply: `counts_agree`, `ignored_overrides` and `posture_unset` each catch a class of mistake that is
> otherwise invisible until hours in, or forever.
>
> ⚠️ **`witness_path` needs doubled backslashes twice over** — `"\\\\fileserver\\azlocal-witness"` is the UNC path
> `\\fileserver\azlocal-witness`. And with `witness_type = "Cloud"`, that value is the field being **ignored**; the
> module names which one in `witness_field_ignored`.

</details>

---

## 📥 Inputs

**Required** — `stack_hci_cluster_id`, `arc_resource_ids`, `deployment_version`, `scale_unit`.

**Optional** — `timeouts`.

> ℹ️ **There is no `tags`, `location` or `resource_group_name` input**, because the resource has none. It is a child of
> the instance. Tag the instance.

<details><summary><strong>Full input schemas</strong></summary>

| Name | Type | Default | Notes |
|---|---|---|---|
| `stack_hci_cluster_id` | `string` | — | Required, force-new. `Microsoft.AzureStackHCI/clusters`, anchored at both ends. A **custom location**, an **Arc machine** ID and the cluster's **`arcSettings`** child are each rejected by name. |
| `arc_resource_ids` | `list(string)` | — | Required, force-new. Every entry `Microsoft.HybridCompute/machines`, anchored. An Azure **VM** ID and an Azure Local ID are rejected by name; duplicates are rejected case-insensitively. |
| `deployment_version` | `string` | — | Required, force-new. **Renamed from the provider's `version`, which Terraform reserves.** Published format: numbers separated by dots. A leading `v` is rejected. |
| `scale_unit` | `list(object(...))` | — | Required, at least one, **every field force-new**. Twelve nested blocks. `cluster`, `optional_service`, `storage` and `host_network` are single objects (min 1/max 1); `physical_node`, `infrastructure_network`, `ip_pool`, `intent` and `storage_network` are lists. See the sections below. |
| `timeouts` | `object({ create, read, delete })` | `null` | **Three keys — no `update`, deliberately.** Provider defaults 6h / 5m / 1h. |

**Inside `scale_unit`** — enforced constraints:

| Field | Constraint | Source |
|---|---|---|
| `name_prefix` | 1–8 characters, letters/numbers/hyphens | Provider docs |
| `domain_fqdn` | Dotted FQDN, no scheme | Shape |
| `active_directory_organizational_unit_path` | Contains `OU=` and `DC=`; not an LDAP URL | Provider's own example |
| `secrets_location` | `https://` URI | Provider docs ("URI to the Key Vault") |
| `cluster.witness_type` | `Cloud` \| `FileShare` — **and `Cloud` is required with exactly two nodes** | Provider docs + Microsoft |
| `cluster.name` | Must differ from every `physical_node[*].name`, case-insensitively | Microsoft |
| `cluster.azure_service_endpoint` | No `://` — a suffix, not a URL | Provider's own example |
| `cluster.witness_path` | Begins `\\` (doubled in HCL) | Shape |
| `optional_service.custom_location` | A **name**, not a Resource ID | Provider docs |
| `storage.configuration_mode` | `Express` \| `InfraOnly` \| `KeepStorage` | Provider docs |
| `physical_node[*].ipv4_address` | Dotted quad; octets ≤ 255 (**separate checks**) | Shape |
| `infrastructure_network[*].gateway`, `.dns_server[*]`, `.ip_pool[*].*` | Dotted quad; octets ≤ 255 (**separate checks**) | Shape |
| `infrastructure_network[*].subnet_mask` | A **contiguous** IPv4 mask, not a prefix length | IPv4 addressing |
| `ip_pool[*]` | `starting_address` ≤ `ending_address` | Inherent |
| `host_network.intent[*].traffic_type[*]` | `Compute` \| `Storage` \| `Management` | Provider docs |
| `host_network.intent[*].adapter` | At least one entry | Shape |
| `…adapter_property_override.network_direct` | `Disabled` \| `Enabled` (a **string**) | Provider docs |
| `…adapter_property_override.jumbo_packet` | Numeric; **no range** — OEM-guided | Provider docs |
| `…qos_policy_override.bandwidth_percentage_smb` | Numeric 0–100 (a **string**) | Provider docs |
| `…qos_policy_override.priority_value8021_action_*` | Numeric 0–7 (**strings**) | IEEE 802.1p |
| `host_network.storage_network[*].vlan_id` | Numeric 1–4094 (a **string**) | IEEE 802.1Q |

Not enforced, deliberately: `load_balancing_algorithm`, `enable_iov` and `network_direct_technology` — none is
enumerated in the documentation, and a closed check would reject a legal value.

</details>

---

## 🧾 Outputs

| Output | Type | Notes |
|---|---|---|
| `id` | `string` | The deployment setting's Resource ID. Emitted first. |
| `stack_hci_cluster_id` | `string` | |
| `cluster_resource_name`, `cluster_resource_group` | `string` | Derived from the instance's ID. |
| `deployment_version` | `string` | Under the module's name, not the provider's. |
| `arc_resource_ids` | `list(string)` | |
| `arc_machine_names` | `list(string)` | Derived. Compare against `physical_node_names`. |
| `node_count` | `number` | Derived. |
| `is_two_node_cluster` | `bool` | Derived. Two is a special case with a published rule. |
| `arc_id_count_matches_node_count` | `bool` | Derived. **A report, not a check — see example 12.** |
| `physical_node_names` | `list(string)` | Derived. |
| `physical_node_addresses` | `map(string)` | Derived. Flattened, because list order carries no meaning. |
| `cluster_name` | `string` | Checked against every node name at plan time. |
| `custom_location_name` | `string` | **The custom location this deployment creates.** A name, not an ID. |
| `witness_in_use` | `string` | `"cloud"` or `"fileshare"`. |
| `witness_field_ignored` | `string` | The required field that will not be used. |
| `security_features_enabled` | `list(string)` | Derived. |
| `security_features_disabled` | `list(string)` | Derived. **Wire this into a policy check.** |
| `security_features_unset` | `list(string)` | Derived. Not the same as "off". |
| `data_handling` | `object` | Telemetry and residency, kept separate from security. |
| `secrets_location` | `string` | The vault URI. **Not sensitive — it is a location.** |
| `key_vault_host` | `string` | Derived. `null` when unparseable. |
| `domain_fqdn`, `name_prefix`, `storage_configuration_mode` | `string` | Echoes. |
| `intent_names` | `list(string)` | Derived. |
| `intent_traffic_types` | `map(list(string))` | Derived. Flattened to a map. |
| `converged_intents` | `list(string)` | Derived. |
| `storage_network_vlan_ids` | `map(string)` | Derived. Strings, as the provider types them. |
| `storage_is_switchless`, `storage_auto_ip`, `uses_dhcp` | `bool` | Derived. |
| `dns_servers` | `list(string)` | Derived, de-duplicated. |
| `infrastructure_ip_pool_total_addresses` | `number` | Derived. Emitted, not checked against a floor. |
| `intents_with_ignored_overrides` | `list(string)` | Derived. **The silent failure.** |
| `intents_with_empty_overrides` | `list(string)` | Derived. Usually benign. |
| `there_is_no_update_operation_on_this_resource` | `bool` | Constant `true`. |
| `no_credential_passes_through_this_module` | `bool` | Constant `true`. |
| `arm_accepts_this_long_before_the_hardware_does` | `bool` | Constant `true`, with a failure-timing table. |
| `this_deployment_creates_the_custom_location_the_rest_of_the_family_needs` | `bool` | Constant `true`. |
| `this_resource_has_no_tags_attribute_so_the_module_carries_no_tags_variable` | `bool` | Constant `true`. |
| `this_is_an_arc_projected_resource_so_azure_state_can_diverge_from_the_hardware` | `bool` | Constant `true`. |
| `the_product_is_now_called_azure_local_but_arm_and_terraform_still_say_stack_hci` | `string` | The ARM type. |
| `secure_by_default_is_partly_applicable_here_and_this_is_exactly_where` | `bool` | Constant `true`, with the compensations named. |

**No output carries key material, because the resource has nowhere to put any.**

---

## 🧠 Architecture Notes

**One variable holds the whole scale unit, and a Terraform constraint is why.** A `validation` block may only reference
the variable it is attached to. Two rules Microsoft publishes span fields the provider puts in different nested blocks:
a two-node cluster must use a `Cloud` witness — comparing `cluster.witness_type` against `length(physical_node)` — and
the instance name must differ from every node name — comparing `cluster.name` against every `physical_node[*].name`.
Split into separate variables, **neither rule would be enforceable at all**, and both would have had to be demoted to
prose. Grouped, both are enforced at plan time, and no validation-suppression question arises because every check
references only `scale_unit`.

**That technique has a boundary, and the module says where.** `arc_resource_ids` is a *different* variable, so the one
comparison that crosses out of the scale unit — whether the Arc ID count matches the node count — is a **report**
(`arc_id_count_matches_node_count`) rather than a check. Moving one list inside the other to make it checkable would
misrepresent the provider's schema, which is a worse trade. And even a matching count is not proof: the Arc IDs carry
Arc-registration names while `physical_node` carries cluster names, so nothing here can confirm the two lists describe
the same hardware.

**The ten security booleans are left unset, and that decision needs defending rather than asserting.** Setting them to
`true` in this module would look like hardening and would actually do something different: it would **pin** a value that
currently tracks the platform's own default — and those defaults are generally the hardened ones. Since every field on
this resource is force-new, a future platform default that this module then contradicted could only be reconciled by
**redeploying the cluster**. So the module reports three states instead: `true` is a deliberate protection, `false` is a
deliberate weakening, and **unset is a decision not made**, which is not the same as "off". `security_features_unset`
says plainly that an unset field cannot be evidenced in an audit, which is the honest way to push a caller towards
setting all ten explicitly.

**There is no update operation, and the provider's own schema admits it by omitting the timeout.** Create, read, delete.
Every argument is force-new, so correcting a VLAN, a node address, a storage mode or a security default replaces the
deployment setting — which means redeploying the cluster. This module's `timeouts` variable therefore has three
attributes rather than four, deliberately: object-type conversion silently discards unknown keys, so a four-key type
would have accepted an `update` value and ignored it without a word. Omitting the attribute turns the same mistake into
a type error that names it. Because `lifecycle` is not valid inside a `module` block, a caller cannot add
`prevent_destroy` from outside either.

**The strongest security property of this module is an absence.** It deploys a cluster that needs a local administrator
account and a domain-join account, and **accepts neither credential** — the schema has no password field, no
`protected_settings`, and no sensitive attribute of any kind. What it takes is `secrets_location`, the URI of a key vault
the credentials are provisioned into out of band, read by the Azure Stack HCI **resource provider's** service principal.
So neither plan nor state access is credential access here, and there is no `sensitive = true` doing partial work. That
is a third distinct answer within one family — the extension holds a secret Azure never returns, the network interface
holds none at all — and it is the pattern to prefer wherever a resource offers it. The credentials still matter: read
access to that vault is administrator access to the cluster, and no role on this resource limits it.

**ARM accepts this long before the hardware does.** Malformed IDs, addresses, masks, VLANs and versions fail at plan, as
do both published cross-field rules. An adapter name that does not exist on the nodes fails hours in, during network
configuration. DNS servers that do not answer fail hours in, reported as a domain error rather than a DNS one. An IP pool
too small for the deployment template version fails partway through. And an override block supplied without its
`*_enabled` toggle **fails never** — it applies cleanly and does nothing. Microsoft's own tooling has a validation-only
deployment mode for exactly this reason; Terraform has no equivalent here, so the plan-time checks in this module are
doing that job as far as they can reach.

**The custom location is created by this deployment, which breaks a dependency chain people expect.** Five sibling
modules require a `custom_location_id`, and it comes into being as a side effect of this apply — named by
`scale_unit.optional_service.custom_location`, which is why that field takes a name rather than an ID. Terraform never
creates that resource, so its ID is not an attribute of anything in the graph and **the ordering cannot be expressed as
a dependency.** Apply the instance and this deployment, then resolve the ID with a `data` block or a later run, then
apply the children.

---

## 🧱 Design Principles

**This is the one resource in the Azure Local family with a real security surface, so secure-by-default reaches further
here than anywhere else in it — and the module still does not flip a single default.** Four arguments are required and
the scale unit's own required fields run to a dozen more, so there is no empty call to make safe. The ten security
booleans are left unset for the reason argued in Architecture Notes: pinning a value the module chose would trade a
tracking default for a frozen one, on fields that are all force-new.

The compensations, and **all three are available here** — unlike on the network interface, which has no closed value set
at all:

| Compensation | How it appears here |
|---|---|
| Enforce what is published | Four closed value sets (`witness_type`, `configuration_mode`, `traffic_type`, `network_direct`); the `name_prefix` limits; the version format; **both published cross-field rules**; IEEE 802.1Q VLAN IDs and 802.1p priority values; the SMB bandwidth percentage; contiguous subnet masks. |
| Name the restrictive fact **inside the error message** | That a custom location is *created* by this resource rather than consumed; that Arc machine IDs are not Azure VM IDs; that `azure_service_endpoint` is a suffix and not a URL; that `subnet_mask` is a mask and not a prefix length; that `witness_path` needs doubled backslashes; that a two-node cluster has no third vote; that Microsoft's ARM guidance allows an empty witness type where the provider does not. |
| Emit what cannot be verified | That ARM accepts this long before the hardware does, with a table of when each error class surfaces; that overrides without their toggle are silently ignored; which witness field is ignored; that the Arc and node lists cannot be cross-checked; that the IP pool's sufficiency is unknowable here; and that there is no update operation at all. |

The defaults that do exist:

| Concern | This module's default | Opt-out |
|---|---|---|
| The ten security booleans | Unset — the platform's defaults govern, and `security_features_unset` says what that costs | Set each explicitly |
| `episodic_data_upload_enabled`, `eu_location_enabled`, `streaming_data_client_enabled` | Unset — reported through `data_handling` | Set them; note `eu_location_enabled` is **residency**, not security |
| `dhcp_enabled` | Unset — static infrastructure addressing, the normal choice | Set `true`, and read `uses_dhcp` |
| `storage_connectivity_switchless_enabled`, `storage_auto_ip_enabled` | Unset — switched storage with explicit addressing | Set them for a small cluster |
| The three override toggles | Unset — platform defaults for each category | Set the toggle **and** supply the block |
| `tags` | **Not available.** The resource has no `tags` attribute; tag the instance | — |

> ⚠️ **Data residency is a privacy question, not a secrecy one, and this module does not answer it.** Whether diagnostic
> data may leave a jurisdiction is a matter for whoever owns data protection where the cluster is installed. The module
> surfaces `eu_location_enabled` and the two telemetry flags in `data_handling` and refers the decision there.

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin the module with `?ref=v1.0.0` — **never a branch.** This library is plan-only; a human applies from CI.

> 🔴 **Read the plan-time outputs before committing to a three-hour apply.** `arc_id_count_matches_node_count`,
> `intents_with_ignored_overrides`, `security_features_unset` and `infrastructure_ip_pool_total_addresses` each catch a
> class of mistake that is otherwise invisible until hours in, or forever.
>
> ⚠️ **Any `# forces replacement` on this resource means redeploying the cluster.** There is no update operation.
>
> 🔒 **Confirm the resource provider's role assignment on the key vault exists before applying.** A missing grant fails
> the deployment hours in.

---

## 🧪 Testing

The offline gate proves the configuration and the type system, and nothing beyond it:

| Covered offline | Only exercised by `plan`/`apply` |
|---|---|
| HCL parses; every nested object rejects unknown attributes; a second `cluster`, `optional_service`, `storage` or `host_network` is **unrepresentable**. | Whether the adapter names exist on the nodes. |
| All 39 validations, provable with `terraform console` and four `.tfvars` files. | Whether DNS resolves and the domain can be joined. |
| **Both published cross-field rules** — the two-node witness rule and the name collision — in both directions. | Whether the IP pool is large enough for the template version. |
| Every derived collection, in both directions: the three-way security split, both override lists, DNS de-duplication, the pool total. | Whether the deployment template version exists. |
| Every Resource-ID check, anchored at both ends, plus all five by-name rejections. | Whether the resource provider can read the key vault. |
| Contiguous subnet masks, IEEE 802.1Q VLAN bounds, IEEE 802.1p priority bounds. | Whether the hardware matches what the scale unit describes. |

> 💡 **`terraform console` fires root-module variable validations** — `terraform validate` on a *calling* configuration
> does not. Feed it a deliberately bad `.tfvars`.
>
> 💡 **Prove validations by line number, not by message text.** Terraform hard-wraps error messages, so grepping a phrase
> from an `error_message` silently matches nothing. Collect the `variables.tf:<line>` references, take their union across
> every bad `.tfvars`, and compare the count against the number of `validation` blocks. For this module that is 39 and
> 39.
>
> ⚠️ **A short error list is not proof a check is missing.** Terraform skips a validation whose referenced variable has
> itself failed — which is precisely why the whole scale unit is one variable rather than twelve.

---

## 💬 Example Output

```
Outputs:

id                     = "/subscriptions/.../providers/Microsoft.AzureStackHCI/clusters/azlocal-cluster-01/deploymentSettings/default"
stack_hci_cluster_id   = "/subscriptions/.../providers/Microsoft.AzureStackHCI/clusters/azlocal-cluster-01"
cluster_resource_name  = "azlocal-cluster-01"
cluster_resource_group = "rg-azlocal"
deployment_version     = "10.0.0.0"

node_count                      = 4
is_two_node_cluster             = false
arc_id_count_matches_node_count = true
physical_node_names             = ["azl-node-1", "azl-node-2", "azl-node-3", "azl-node-4"]
arc_machine_names               = ["azl-node-1", "azl-node-2", "azl-node-3", "azl-node-4"]
physical_node_addresses         = {
  "azl-node-1" = "10.60.0.11"
  "azl-node-2" = "10.60.0.12"
  "azl-node-3" = "10.60.0.13"
  "azl-node-4" = "10.60.0.14"
}

cluster_name          = "azlocal-cluster-01"
custom_location_name  = "cl-azlocal-prod-eastus2"
witness_in_use        = "cloud"
witness_field_ignored = "cluster.witness_path"

security_features_enabled  = ["bitlocker_boot_volume_enabled", "bitlocker_data_volume_enabled", "credential_guard_enabled", "drift_control_enabled", "drtm_protection_enabled", "hvci_protection_enabled", "side_channel_mitigation_enabled", "smb_cluster_encryption_enabled", "smb_signing_enabled", "wdac_enabled"]
security_features_disabled = []
security_features_unset    = []

data_handling = {
  "episodic_data_upload_enabled"  = true
  "eu_location_enabled"           = false
  "streaming_data_client_enabled" = false
}

secrets_location = "https://kv-azlocal-01.vault.azure.net/"
key_vault_host   = "kv-azlocal-01.vault.azure.net"
domain_fqdn      = "corp.contoso.com"
name_prefix      = "azl"

storage_configuration_mode = "Express"
intent_names               = ["management-compute", "storage"]
intent_traffic_types       = {
  "management-compute" = ["Compute", "Management"]
  "storage"            = ["Storage"]
}
converged_intents        = ["management-compute"]
storage_network_vlan_ids = { "Storage1" = "711", "Storage2" = "712" }
storage_is_switchless    = false
storage_auto_ip          = false
uses_dhcp                = false
dns_servers              = ["10.60.1.10", "10.60.1.11"]
infrastructure_ip_pool_total_addresses = 21

intents_with_ignored_overrides = []
intents_with_empty_overrides   = []

there_is_no_update_operation_on_this_resource = true
no_credential_passes_through_this_module      = true
arm_accepts_this_long_before_the_hardware_does = true
this_deployment_creates_the_custom_location_the_rest_of_the_family_needs = true
this_resource_has_no_tags_attribute_so_the_module_carries_no_tags_variable = true
this_is_an_arc_projected_resource_so_azure_state_can_diverge_from_the_hardware = true
the_product_is_now_called_azure_local_but_arm_and_terraform_still_say_stack_hci = "Microsoft.AzureStackHCI/clusters/deploymentSettings"
secure_by_default_is_partly_applicable_here_and_this_is_exactly_where = true
```

> 🔒 Note what is absent: no credential, and no `sensitive` output at all. The resource has nowhere to put one.
>
> ⚠️ `witness_field_ignored = "cluster.witness_path"` — a value was supplied for it, and it will not be used.

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `a TWO-NODE cluster must use cluster.witness_type = "Cloud"…` | Two nodes and a file-share witness. Microsoft requires the cloud witness; with two votes there is no tie-break. | Use `"Cloud"`, or add nodes. |
| `scale_unit.cluster.name collides with a physical_node name.` | The cluster name is also a node name. | Give the cluster a distinct name. The check is case-insensitive. |
| `stack_hci_cluster_id is a CUSTOM LOCATION Resource ID.` | A custom location was passed — understandable, since five siblings take one. **This resource creates one instead.** | Pass the instance's `id`. |
| `an arc_resource_ids entry is an Azure VIRTUAL MACHINE Resource ID…` | `Microsoft.Compute/virtualMachines` in the node list. | Use the `Microsoft.HybridCompute/machines` IDs of the Arc-registered physical nodes. |
| `arc_resource_ids contains a duplicate.` | The same node listed twice. | Remove the duplicate. |
| `deployment_version must be a set of numbers separated by dots…` | A leading `v`, or a non-numeric version. | Write `10.0.0.0`. |
| `scale_unit.name_prefix must be 1-8 characters…` | Too long, or contains a space or underscore. | Shorten to 8 characters of letters, numbers and hyphens. |
| `…subnet_mask must be a valid contiguous IPv4 subnet mask…` | A prefix length (`"24"`), or a non-contiguous mask (`"255.255.0.255"`). | Use a mask: `"255.255.255.0"`. |
| `…azure_service_endpoint must not include a scheme.` | `https://core.windows.net`. | Use `core.windows.net` — it is a suffix, not a URL. |
| `…custom_location looks like a Resource ID, but this field takes a NAME.` | An ID was passed for a resource that does not exist yet. | Pass a name. The custom location is created by this deployment. |
| `…secrets_location must be an https URI…` | A vault name, or a key vault Resource ID. | Pass the data-plane URI, e.g. `https://kv-azlocal-01.vault.azure.net/`. |
| `an ip_pool range runs backwards…` | `starting_address` above `ending_address`. | Swap them. |
| `…vlan_id must be between 1 and 4094.` | `0` or `4095`, both reserved by IEEE 802.1Q. | Use a real VLAN. `0` is not a way to say "untagged" here. |
| `Invalid escape sequence` with no mention of paths | `witness_path` with single backslashes. This fails **before** any validation runs. | Double them: `"\\\\fileserver\\witness"`, or use a heredoc. |
| A `timeouts = { update = ... }` gives a type error | Deliberate. There is **no update operation** on this resource, so the attribute does not exist. | Remove it. Raise `create` instead. |
| The deployment fails hours in, reading its secrets | The **resource provider's** service principal has no access to the key vault. | Grant the cluster module's `resource_provider_object_id` on the vault. |
| The deployment fails hours in with a domain error | Usually DNS, not the domain. The join happens partway through. | Confirm the `dns_server` entries resolve the domain from the nodes' network. |
| The deployment fails during network configuration | An adapter name does not exist on the nodes. Nothing offline can check this. | Compare `intent[*].adapter` against the actual adapter names. |
| The deployment runs out of addresses partway through | The infrastructure IP pool is too small for this template version. | Read `infrastructure_ip_pool_total_addresses` and widen the pool. This module cannot know the required minimum. |
| **Jumbo frames or QoS never took effect, and nothing failed** | An override block was supplied without its `*_enabled` toggle. **This produces no error at any layer.** | Check `intents_with_ignored_overrides` and set the toggle. |
| A witness value is clearly wrong and the deployment succeeded | Both witness fields are required and only one is used. | Check `witness_field_ignored` — the wrong value was in the ignored field. |
| A sibling module fails because the custom location does not exist | Expected. It is created **by this deployment**, and is not a Terraform resource. | Apply this first, then the children in a later run or via a `data` lookup. |
| Terraform says the deployment exists but the cluster was rebuilt by hand | ARM state outlived the cluster, and there is no update operation to reconcile with. | Reconcile against the hardware; correcting the record is a replacement. |
| No `tags` argument is accepted | Expected. The resource has no `tags` attribute. | Tag the instance instead. |

---

## 🔗 Related Docs

- [`azurerm_stack_hci_deployment_setting`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/stack_hci_deployment_setting)
- [Azure Local documentation](https://learn.microsoft.com/azure/azure-local/) — the product's current name; the ARM
  namespace and the Terraform resources still read `stack_hci`.
- [Deploy Azure Local via an Azure Resource Manager template](https://learn.microsoft.com/azure/azure-local/deploy/deployment-azure-resource-manager-template)
  — the source of the deployment duration, the two-node witness rule and the name-collision rule.
- [Deploy Azure Local using local identity with Azure Key Vault](https://learn.microsoft.com/azure/azure-local/deploy/deployment-local-identity-with-key-vault-template)
  — what actually goes into the vault `secrets_location` names.
- [Security features for Azure Local](https://learn.microsoft.com/azure/azure-local/concepts/security-features) — the ten
  security defaults and what each does.
- [Register your machines with Azure Arc and assign deployment permissions](https://learn.microsoft.com/azure/azure-local/deploy/deployment-arc-register-server-permissions)
- Sibling modules: `terraform-azurerm-stack-hci-cluster`, `terraform-azurerm-stack-hci-extension`,
  `terraform-azurerm-stack-hci-logical-network`, `terraform-azurerm-stack-hci-storage-path`,
  `terraform-azurerm-stack-hci-marketplace-gallery-image`, `terraform-azurerm-stack-hci-virtual-hard-disk`,
  `terraform-azurerm-stack-hci-network-interface`, `terraform-azurerm-resource-group`
- This module's [`SCOPE.md`](./SCOPE.md)

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
