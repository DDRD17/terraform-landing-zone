variable "tenant_id"              { type = string }
variable "root_mg_id"             { type = string }
variable "root_mg_name"           { type = string }
variable "org_prefix"             { type = string }
variable "platform_team_object_ids" { type = list(string); default = [] }
variable "dev_team_object_ids"      { type = list(string); default = [] }
