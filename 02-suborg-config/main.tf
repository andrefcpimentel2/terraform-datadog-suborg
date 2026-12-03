locals {
  # Fields set by Datadog or tied to the parent org; stripped before copying.
  dashboard_readonly_keys = [
    "id",
    "url",
    "author_handle",
    "author_name",
    "created_at",
    "modified_at",
    "restricted_roles",
  ]

  dashboards = {
    for id, source in data.external.parent_dashboard : id => jsonencode({
      for key, value in jsondecode(source.result.json) : key => value
      if !contains(local.dashboard_readonly_keys, key)
    })
  }

  # Role names referenced by users that are not custom roles (built-in roles).
  builtin_role_names = toset([
    for role in distinct(flatten([for user in var.users : user.roles])) : role
    if !contains(keys(var.roles), role)
  ])

  # Flattened team <-> user pairs for membership resources.
  team_memberships = merge([
    for handle, team in var.teams : merge(
      { for email in team.admins : "${handle}:${email}" => { team = handle, email = email, role = "admin" } },
      { for email in team.members : "${handle}:${email}" => { team = handle, email = email, role = null } if !contains(team.admins, email) },
    )
  ]...)
}

# ---------------------------------------------------------------------------
# Roles and users
# ---------------------------------------------------------------------------
data "datadog_permissions" "this" {}

data "datadog_role" "builtin" {
  for_each = local.builtin_role_names

  filter = each.key
}

resource "datadog_role" "this" {
  for_each = var.roles

  name = each.key

  dynamic "permission" {
    for_each = toset(each.value.permissions)

    content {
      id = data.datadog_permissions.this.permissions[permission.value]
    }
  }
}

resource "datadog_user" "this" {
  for_each = var.users

  email = each.key
  name  = each.value.name

  roles = [
    for role in each.value.roles :
    contains(keys(var.roles), role) ? datadog_role.this[role].id : data.datadog_role.builtin[role].id
  ]
}

# ---------------------------------------------------------------------------
# Teams
# ---------------------------------------------------------------------------
resource "datadog_team" "this" {
  for_each = var.teams

  handle      = each.key
  name        = each.value.name
  description = each.value.description
}

resource "datadog_team_membership" "this" {
  for_each = local.team_memberships

  team_id = datadog_team.this[each.value.team].id
  user_id = datadog_user.this[each.value.email].id
  role    = each.value.role
}

# ---------------------------------------------------------------------------
# Dashboards: read from the parent org (pup / parent credentials), create here
# ---------------------------------------------------------------------------
data "external" "parent_dashboard" {
  for_each = var.dashboard_ids

  program = ["${path.module}/scripts/fetch_dashboard.sh"]

  query = {
    dashboard_id = each.key
    pup_org      = coalesce(var.pup_parent_org, "")
  }
}

resource "datadog_dashboard_json" "copy" {
  for_each = local.dashboards

  dashboard = each.value
}
