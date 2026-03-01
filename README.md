output "platform_mg_id" {
  value       = azurerm_management_group.platform.id
  description = "Resource ID of the Platform management group"
}

output "corp_mg_id" {
  value       = azurerm_management_group.corp.id
  description = "Resource ID of the Corp landing zone management group"
}

output "landing_zones_mg_id" {
  value       = azurerm_management_group.landing_zones.id
  description = "Resource ID of the Landing Zones parent management group"
}

output "sandbox_mg_id" {
  value       = azurerm_management_group.sandbox.id
  description = "Resource ID of the Sandbox management group"
}
