variable "roles" {
  description = "Custom roles. Map key is the role name; permissions are names from the datadog_permissions data source (for example dashboards_read)."
  type = map(object({
    permissions = list(string)
  }))
  default = {}
}

variable "users" {
  description = "Users keyed by email. roles are built-in role names (Datadog Admin Role, Datadog Standard Role, Datadog Read Only Role) or keys of var.roles."
  type = map(object({
    name  = optional(string)
    roles = list(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for email in keys(var.users) : can(regex("^[^@\\s]+@[^@\\s]+$", email))])
    error_message = "users keys must be email addresses."
  }
}

variable "teams" {
  description = "Teams keyed by handle. admins and members are emails that must exist in var.users."
  type = map(object({
    name        = string
    description = optional(string, "Managed by Terraform")
    admins      = optional(list(string), [])
    members     = optional(list(string), [])
  }))
  default = {}

  validation {
    condition = alltrue(flatten([
      for team in values(var.teams) : [for email in concat(team.admins, team.members) : contains(keys(var.users), email)]
    ]))
    error_message = "Every team admin/member must also be defined in var.users."
  }
}

variable "dashboard_ids" {
  description = "IDs of parent org dashboards to copy into this suborg."
  type        = set(string)
  default     = []
}

variable "pup_parent_org" {
  description = "Name of the pup session (pup auth login --org <name>) for the PARENT org, used to read dashboards. Leave null to use PARENT_DD_API_KEY / PARENT_DD_APP_KEY from the environment or the default pup session."
  type        = string
  default     = null
}
