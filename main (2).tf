##############################################################################
# Hub Virtual Network + Azure Firewall + Private DNS + VPN Gateway
##############################################################################

resource "azurerm_resource_group" "connectivity" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# ─── Hub VNet ─────────────────────────────────────────────────────────────────
resource "azurerm_virtual_network" "hub" {
  name                = "vnet-hub-${var.org_prefix}"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  address_space       = var.hub_vnet_address_space
  tags                = var.tags
}

resource "azurerm_subnet" "firewall" {
  name                 = "AzureFirewallSubnet" # Must be this exact name
  resource_group_name  = azurerm_resource_group.connectivity.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [cidrsubnet(var.hub_vnet_address_space[0], 8, 0)] # /24
}

resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet" # Must be this exact name
  resource_group_name  = azurerm_resource_group.connectivity.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [cidrsubnet(var.hub_vnet_address_space[0], 8, 1)]
}

resource "azurerm_subnet" "bastion" {
  name                 = "AzureBastionSubnet" # Must be this exact name
  resource_group_name  = azurerm_resource_group.connectivity.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [cidrsubnet(var.hub_vnet_address_space[0], 11, 8)] # /27 minimum for Bastion
}

resource "azurerm_subnet" "shared_services" {
  name                 = "snet-shared-services"
  resource_group_name  = azurerm_resource_group.connectivity.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [cidrsubnet(var.hub_vnet_address_space[0], 8, 2)]
}

# ─── Azure Firewall ───────────────────────────────────────────────────────────
resource "azurerm_public_ip" "firewall" {
  name                = "pip-fw-hub-${var.org_prefix}"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags
}

resource "azurerm_firewall" "hub" {
  name                = "fw-hub-${var.org_prefix}"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  sku_name            = "AZFW_VNet"
  sku_tier            = var.firewall_sku_tier # "Standard" or "Premium"
  tags                = var.tags

  ip_configuration {
    name                 = "fw-ipconfig"
    subnet_id            = azurerm_subnet.firewall.id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }
}

# Firewall Diagnostics → Log Analytics
resource "azurerm_monitor_diagnostic_setting" "firewall" {
  name                       = "fw-diag-to-law"
  target_resource_id         = azurerm_firewall.hub.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log { category = "AzureFirewallApplicationRule" }
  enabled_log { category = "AzureFirewallNetworkRule" }
  enabled_log { category = "AzureFirewallDnsProxy" }
  metric { category = "AllMetrics" }
}

# ─── Firewall Policy + Rules ──────────────────────────────────────────────────
resource "azurerm_firewall_policy" "hub" {
  name                = "fwpol-hub-${var.org_prefix}"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  sku                 = var.firewall_sku_tier
  tags                = var.tags

  dns {
    proxy_enabled = true # Enables FQDN filtering in network rules
  }
}

resource "azurerm_firewall_policy_rule_collection_group" "platform" {
  name               = "rcg-platform-rules"
  firewall_policy_id = azurerm_firewall_policy.hub.id
  priority           = 100

  application_rule_collection {
    name     = "arc-allow-azure"
    priority = 100
    action   = "Allow"

    rule {
      name = "allow-windows-update"
      source_addresses  = ["10.0.0.0/8"]
      destination_fqdns = ["*.windowsupdate.microsoft.com", "*.update.microsoft.com"]
      protocols { type = "Https"; port = 443 }
      protocols { type = "Http";  port = 80 }
    }

    rule {
      name = "allow-azure-services"
      source_addresses  = ["10.0.0.0/8"]
      destination_fqdns = ["*.azure.com", "*.microsoft.com", "*.microsoftonline.com"]
      protocols { type = "Https"; port = 443 }
    }
  }

  network_rule_collection {
    name     = "nrc-allow-dns"
    priority = 200
    action   = "Allow"

    rule {
      name                  = "allow-dns"
      source_addresses      = ["10.0.0.0/8"]
      destination_addresses = ["168.63.129.16"]
      destination_ports     = ["53"]
      protocols             = ["TCP", "UDP"]
    }
  }
}

# ─── Azure Bastion ────────────────────────────────────────────────────────────
resource "azurerm_public_ip" "bastion" {
  name                = "pip-bastion-hub-${var.org_prefix}"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags
}

resource "azurerm_bastion_host" "hub" {
  name                = "bas-hub-${var.org_prefix}"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  sku                 = "Standard"
  tags                = var.tags

  ip_configuration {
    name                 = "bastion-ipconfig"
    subnet_id            = azurerm_subnet.bastion.id
    public_ip_address_id = azurerm_public_ip.bastion.id
  }
}

# ─── Private DNS Zones ────────────────────────────────────────────────────────
locals {
  private_dns_zones = [
    "privatelink.blob.core.windows.net",
    "privatelink.file.core.windows.net",
    "privatelink.vaultcore.azure.net",
    "privatelink.azurewebsites.net",
    "privatelink.database.windows.net",
    "privatelink.servicebus.windows.net",
    "privatelink.azure-automation.net",
    "privatelink.monitor.azure.com"
  ]
}

resource "azurerm_private_dns_zone" "zones" {
  for_each            = toset(local.private_dns_zones)
  name                = each.value
  resource_group_name = azurerm_resource_group.connectivity.name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "hub_links" {
  for_each              = toset(local.private_dns_zones)
  name                  = "link-${replace(each.value, ".", "-")}-hub"
  resource_group_name   = azurerm_resource_group.connectivity.name
  private_dns_zone_name = azurerm_private_dns_zone.zones[each.value].name
  virtual_network_id    = azurerm_virtual_network.hub.id
  registration_enabled  = false
  tags                  = var.tags
}

# ─── Route Table — force tunnel spoke traffic through Firewall ────────────────
resource "azurerm_route_table" "spoke_to_hub" {
  name                          = "rt-spoke-to-fw"
  resource_group_name           = azurerm_resource_group.connectivity.name
  location                      = azurerm_resource_group.connectivity.location
  disable_bgp_route_propagation = true
  tags                          = var.tags

  route {
    name                   = "default-to-firewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.hub.ip_configuration[0].private_ip_address
  }
}
