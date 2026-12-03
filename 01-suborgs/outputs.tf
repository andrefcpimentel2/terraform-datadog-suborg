output "customers" {
  description = "Child organizations keyed by customer."
  value = {
    for customer, org in datadog_child_organization.this : customer => {
      id        = org.id
      org_name  = org.name
      public_id = org.public_id
    }
  }
}

# Consumed by scripts/child-env.sh to export DD_API_KEY / DD_APP_KEY for the
# configuration stage. Never print this in CI logs.
output "customer_credentials" {
  description = "Per-customer API and application keys."
  sensitive   = true
  value = {
    for customer, org in datadog_child_organization.this : customer => {
      api_key = org.api_key[0].key
      app_key = org.application_key[0].hash
    }
  }
}
