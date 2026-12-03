# One child org per customer. All orgs are created in the site/region of the
# parent org, because a single provider configuration (DD_HOST) is used.
resource "datadog_child_organization" "this" {
  for_each = var.customers

  name = each.value.org_name

  # Datadog cannot delete orgs through Terraform; destroy only drops state.
  # Block accidental removal from the map. To offboard a customer on purpose,
  # run `terraform state rm` and disable the org in Datadog.
  lifecycle {
    prevent_destroy = true
  }
}
