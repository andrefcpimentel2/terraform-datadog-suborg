variable "customers" {
  description = "Customers to onboard, all in the single Datadog site/region of the parent org. The map key is the customer name as a stable lowercase slug (used in state and by the configuration stage); org_name is the display name of the customer's child org in Datadog."
  type = map(object({
    org_name = string
  }))

  validation {
    condition     = alltrue([for customer in keys(var.customers) : can(regex("^[a-z0-9][a-z0-9-]*$", customer))])
    error_message = "customers keys must be lowercase slugs (a-z, 0-9, hyphens)."
  }

  validation {
    condition     = alltrue([for customer in values(var.customers) : length(trimspace(customer.org_name)) > 0])
    error_message = "Every customer needs a non-empty org_name."
  }

  validation {
    condition     = length(distinct([for customer in values(var.customers) : customer.org_name])) == length(var.customers)
    error_message = "org_name values must be unique."
  }
}
