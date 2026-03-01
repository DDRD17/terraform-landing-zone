variable "resource_group_name"       { type = string }
variable "location"                   { type = string }
variable "org_prefix"                 { type = string }
variable "hub_vnet_address_space"     { type = list(string) }
variable "log_analytics_workspace_id" { type = string }
variable "firewall_sku_tier"          { type = string; default = "Standard" }
variable "tags"                       { type = map(string); default = {} }
