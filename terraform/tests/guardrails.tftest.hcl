mock_provider "azurerm" {}

run "private_storage_guardrails" {
  command = plan

  assert {
    condition     = azurerm_storage_account.artifacts.public_network_access_enabled == false
    error_message = "Storage public network access must be disabled."
  }

  assert {
    condition     = azurerm_storage_account.artifacts.allow_nested_items_to_be_public == false
    error_message = "Anonymous access to nested storage items must be disabled."
  }

  assert {
    condition     = azurerm_storage_account.artifacts.tags["owner"] == "portfolio-platform"
    error_message = "A workload ownership tag is required."
  }

  assert {
    condition     = contains(azurerm_private_endpoint.artifacts.private_service_connection[0].subresource_names, "blob")
    error_message = "The private endpoint must target Blob Storage."
  }
}
