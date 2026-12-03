output "team_ids" {
  description = "Map of team handle to team ID."
  value       = { for handle, team in datadog_team.this : handle => team.id }
}

output "role_ids" {
  description = "Map of custom role name to role ID."
  value       = { for name, role in datadog_role.this : name => role.id }
}

output "user_ids" {
  description = "Map of user email to user ID."
  value       = { for email, user in datadog_user.this : email => user.id }
}

output "copied_dashboard_urls" {
  description = "Map of parent dashboard ID to the URL of its copy in this customer org."
  value       = { for id, dashboard in datadog_dashboard_json.copy : id => dashboard.url }
}
