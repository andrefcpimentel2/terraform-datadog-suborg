terraform {
  required_version = ">= 1.5.0"

  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 4.32"
    }
    external = {
      source  = "hashicorp/external"
      version = "~> 2.3"
    }
  }

  # Use an encrypted remote backend with locking and one state per customer
  # (one workspace per customer).
}

# Credentials of the CHILD org, from the environment only:
#   eval "$(../scripts/child-env.sh <customer>)"
# which exports DD_API_KEY, DD_APP_KEY (and keeps your DD_HOST).
provider "datadog" {}
