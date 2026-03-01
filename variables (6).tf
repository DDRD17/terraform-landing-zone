##############################################################################
# Centralized Monitoring — Log Analytics + Defender for Cloud + Alerts
##############################################################################

resource "azurerm_resource_group" "management" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# ─── Log Analytics Workspace ──────────────────────────────────────────────────
resource "azurerm_log_analytics_workspace" "central" {
  name                = "law-${var.org_prefix}-platform"
  resource_group_name = azurerm_resource_group.management.name
  location            = azurerm_resource_group.management.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days

  # Enable data export for long-term archival
  internet_ingestion_enabled = true
  internet_query_enabled     = true
  tags                       = var.tags
}

# ─── Automation Account (for Update Management + Runbooks) ───────────────────
resource "azurerm_automation_account" "platform" {
  name                = "aa-${var.org_prefix}-platform"
  resource_group_name = azurerm_resource_group.management.name
  location            = azurerm_resource_group.management.location
  sku_name            = "Basic"
  tags                = var.tags

  identity { type = "SystemAssigned" }
}

resource "azurerm_log_analytics_linked_service" "automation" {
  resource_group_name = azurerm_resource_group.management.name
  workspace_id        = azurerm_log_analytics_workspace.central.id
  read_access_id      = azurerm_automation_account.platform.id
}

# ─── Microsoft Defender for Cloud ────────────────────────────────────────────
# Enable Defender plans for key resource types
locals {
  defender_plans = [
    "Arm", "Containers", "Dns", "KeyVaults",
    "KubernetesService", "OpenSourceRelationalDatabases",
    "SqlServers", "SqlServerVirtualMachines",
    "StorageAccounts", "VirtualMachines"
  ]
}

resource "azurerm_security_center_subscription_pricing" "plans" {
  for_each      = toset(local.defender_plans)
  tier          = "Standard"
  resource_type = each.value
}

resource "azurerm_security_center_workspace" "central" {
  scope        = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
  workspace_id = azurerm_log_analytics_workspace.central.id
}

resource "azurerm_security_center_contact" "soc" {
  email               = var.soc_email
  alert_notifications = true
  alerts_to_admins    = true
}

# ─── Azure Monitor Action Group (email + webhook alerts) ─────────────────────
resource "azurerm_monitor_action_group" "platform_alerts" {
  name                = "ag-platform-critical"
  resource_group_name = azurerm_resource_group.management.name
  short_name          = "plt-crit"
  tags                = var.tags

  email_receiver {
    name                    = "platform-team"
    email_address           = var.soc_email
    use_common_alert_schema = true
  }
}

# ─── Alert: Defender High Severity Recommendation ────────────────────────────
resource "azurerm_monitor_activity_log_alert" "defender_high" {
  name                = "alert-defender-high-severity"
  resource_group_name = azurerm_resource_group.management.name
  scopes              = ["/subscriptions/${data.azurerm_client_config.current.subscription_id}"]
  description         = "Fires when Defender for Cloud flags a High severity finding"
  tags                = var.tags

  criteria {
    category       = "Security"
    level          = "Error"
  }

  action {
    action_group_id = azurerm_monitor_action_group.platform_alerts.id
  }
}

# ─── Alert: Policy Non-Compliance ────────────────────────────────────────────
resource "azurerm_monitor_activity_log_alert" "policy_deny" {
  name                = "alert-policy-deny-triggered"
  resource_group_name = azurerm_resource_group.management.name
  scopes              = ["/subscriptions/${data.azurerm_client_config.current.subscription_id}"]
  description         = "Fires when Azure Policy denies a resource deployment"
  tags                = var.tags

  criteria {
    category       = "Policy"
    operation_name = "Microsoft.Authorization/policies/deny/action"
  }

  action {
    action_group_id = azurerm_monitor_action_group.platform_alerts.id
  }
}

data "azurerm_client_config" "current" {}
