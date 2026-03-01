##############################################################################
# Management Group Hierarchy
# Implements Microsoft CAF recommended structure:
# Root → Platform/LandingZones/Sandbox/Decommissioned
##############################################################################

resource "azurerm_management_group" "platform" {
  name                       = "mg-${var.org_prefix}-platform"
  display_name               = "${title(var.org_prefix)} Platform"
  parent_management_group_id = "/providers/Microsoft.Management/managementGroups/${var.root_mg_id}"
}

resource "azurerm_management_group" "platform_identity" {
  name                       = "mg-${var.org_prefix}-identity"
  display_name               = "Identity"
  parent_management_group_id = azurerm_management_group.platform.id
}

resource "azurerm_management_group" "platform_management" {
  name                       = "mg-${var.org_prefix}-management"
  display_name               = "Management"
  parent_management_group_id = azurerm_management_group.platform.id
}

resource "azurerm_management_group" "platform_connectivity" {
  name                       = "mg-${var.org_prefix}-connectivity"
  display_name               = "Connectivity"
  parent_management_group_id = azurerm_management_group.platform.id
}

resource "azurerm_management_group" "landing_zones" {
  name                       = "mg-${var.org_prefix}-landingzones"
  display_name               = "${title(var.org_prefix)} Landing Zones"
  parent_management_group_id = "/providers/Microsoft.Management/managementGroups/${var.root_mg_id}"
}

resource "azurerm_management_group" "corp" {
  name                       = "mg-${var.org_prefix}-corp"
  display_name               = "Corp"
  parent_management_group_id = azurerm_management_group.landing_zones.id
}

resource "azurerm_management_group" "online" {
  name                       = "mg-${var.org_prefix}-online"
  display_name               = "Online"
  parent_management_group_id = azurerm_management_group.landing_zones.id
}

resource "azurerm_management_group" "sandbox" {
  name                       = "mg-${var.org_prefix}-sandbox"
  display_name               = "Sandbox"
  parent_management_group_id = "/providers/Microsoft.Management/managementGroups/${var.root_mg_id}"
}

resource "azurerm_management_group" "decommissioned" {
  name                       = "mg-${var.org_prefix}-decommissioned"
  display_name               = "Decommissioned"
  parent_management_group_id = "/providers/Microsoft.Management/managementGroups/${var.root_mg_id}"
}

##############################################################################
# RBAC — Platform Engineering team gets Contributor on Platform MG
##############################################################################

resource "azurerm_role_assignment" "platform_contributor" {
  count                = length(var.platform_team_object_ids)
  scope                = azurerm_management_group.platform.id
  role_definition_name = "Contributor"
  principal_id         = var.platform_team_object_ids[count.index]
}

# Sandbox — give devs Owner for experimentation
resource "azurerm_role_assignment" "sandbox_owner" {
  count                = length(var.dev_team_object_ids)
  scope                = azurerm_management_group.sandbox.id
  role_definition_name = "Owner"
  principal_id         = var.dev_team_object_ids[count.index]
}
