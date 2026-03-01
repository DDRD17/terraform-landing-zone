variable "resource_group_name"  { type = string }
variable "location"              { type = string }
variable "org_prefix"            { type = string }
variable "log_retention_days"    { type = number; default = 90 }
variable "soc_email"             { type = string; default = "soc@contoso.com" }
variable "tags"                  { type = map(string); default = {} }
