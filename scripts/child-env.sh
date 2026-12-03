#!/usr/bin/env bash
# Print shell exports for one customer's credentials, read from 01-suborgs state.
# Usage:  eval "$(scripts/child-env.sh <customer>)"
# Keys never touch disk; they live only in the current shell session.
set -euo pipefail

key="${1:?usage: child-env.sh <customer>}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

creds="$(terraform -chdir="${here}/../01-suborgs" output -json customer_credentials)"

jq -er --arg k "$key" '
  .[$k] // error("unknown customer: " + $k)
  | "export DD_API_KEY=" + (.api_key | @sh),
    "export DD_APP_KEY=" + (.app_key | @sh)
' <<<"$creds"
echo "echo \"Datadog credentials set for customer '${key}'\" >&2"
