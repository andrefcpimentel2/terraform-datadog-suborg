terraform {
  required_version = ">= 1.5.0"

  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 4.32"
    }
  }

  # Use an encrypted remote backend with state locking. This state holds the
  # child org API/application keys. Example (S3):
  #
  # backend "s3" {
  #   bucket       = "my-tf-state"
  #   key          = "datadog/suborgs/terraform.tfstate"
  #   region       = "us-east-1"
  #   encrypt      = true
  #   use_lockfile = true
  # }
}

# Parent org credentials come from the environment only:
#   DD_API_KEY, DD_APP_KEY, DD_HOST (for example https://api.datadoghq.eu)
provider "datadog" {}
