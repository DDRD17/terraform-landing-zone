output "hub_vnet_id"             { value = azurerm_virtual_network.hub.id }
output "hub_vnet_name"           { value = azurerm_virtual_network.hub.name }
output "firewall_private_ip"     { value = azurerm_firewall.hub.ip_configuration[0].private_ip_address }
output "spoke_route_table_id"    { value = azurerm_route_table.spoke_to_hub.id }
output "private_dns_zone_ids"    { value = { for k, v in azurerm_private_dns_zone.zones : k => v.id } }
output "connectivity_rg_name"    { value = azurerm_resource_group.connectivity.name }
