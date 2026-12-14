mock_provider "azapi" {}
mock_provider "azurerm" {}
mock_provider "modtm" {}
mock_provider "random" {}
mock_provider "time" {}

override_module {
  target = module.avm_utl_regions
  outputs = {
    regions = [{ name = "uksouth", display_name = "UK South", paired_region_name = "ukwest" }]
  }
}

override_module {
  target = module.storage_account
  outputs = {
    resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/test"
  }
}

variables {
  create_byor                         = true
  private_endpoint_subnet_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/test"
  base_name                           = "test"
  location                            = "uksouth"
  resource_group_resource_id          = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test"
  storage_account_definition = {
    omitted = {}
    defaults = {
      network_rules = { default_action = "Allow" }
    }
    deny = {
      network_rules = { default_action = "Deny" }
    }
    no_bypass = {
      network_rules = { default_action = "Allow", bypass = [] }
    }
    custom_bypass = {
      network_rules = { default_action = "Allow", bypass = ["AzureServices", "Logging"] }
    }
    ip = {
      network_rules = { default_action = "Allow", ip_rules = ["192.0.2.1"] }
    }
    subnet = {
      network_rules = { default_action = "Allow", virtual_network_subnet_ids = ["/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/test"] }
    }
    resource = {
      network_rules = {
        default_action      = "Allow"
        private_link_access = [{ endpoint_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/test/providers/Microsoft.CognitiveServices/accounts/test" }]
      }
    }
  }
}

run "with_private_endpoints" {
  command = plan
  variables {
    create_private_endpoints = true
  }

  assert {
    condition     = local.storage_account_network_rules.defaults == null
    error_message = "AzureRM omits the default Allow/AzureServices block on refresh."
  }

  assert {
    condition     = local.storage_account_network_rules.omitted.default_action == "Deny"
    error_message = "Missing rules must still default to Deny with private endpoints."
  }

  assert {
    condition = alltrue([
      for key in ["deny", "no_bypass", "custom_bypass", "ip", "subnet", "resource"] :
      local.storage_account_network_rules[key] == var.storage_account_definition[key].network_rules
    ])
    error_message = "Explicit non-default rules must pass through unchanged."
  }
}

run "without_private_endpoints" {
  command = plan
  assert {
    condition     = local.storage_account_network_rules.omitted == null && local.storage_account_network_rules.defaults == null
    error_message = "Missing and default rules must both omit the block without private endpoints."
  }
}
