#!/usr/bin/env bash
# Terraform external data source: fetch a dashboard from the PARENT org.
# stdin : {"dashboard_id": "...", "pup_org": "<pup session name or empty>"}
# stdout: {"json": "<dashboard definition as a JSON string>"}
#
# Auth, in order of preference:
#   1. pup OAuth session (pup auth login --org <pup_org>)
#   2. PARENT_DD_API_KEY / PARENT_DD_APP_KEY environment variables
# The child org's DD_API_KEY / DD_APP_KEY (used by the Terraform provider) are
# deliberately removed so this script can never read from the wrong org.
set -euo pipefail

query="$(cat)"
dashboard_id="$(jq -r '.dashboard_id' <<<"$query")"
pup_org="$(jq -r '.pup_org // ""' <<<"$query")"

args=(dashboards get "$dashboard_id")
[[ -n "$pup_org" ]] && args+=(--org "$pup_org")

env_cmd=(env -u DD_API_KEY -u DD_APP_KEY -u DD_ACCESS_TOKEN
  -u CLAUDECODE -u CLAUDE_CODE -u FORCE_AGENT_MODE)
if [[ -n "${PARENT_DD_API_KEY:-}" && -n "${PARENT_DD_APP_KEY:-}" ]]; then
  env_cmd+=("DD_API_KEY=${PARENT_DD_API_KEY}" "DD_APP_KEY=${PARENT_DD_APP_KEY}")
fi

raw="$("${env_cmd[@]}" pup "${args[@]}" -o json)" || {
  echo "pup failed to fetch dashboard ${dashboard_id} from the parent org" >&2
  exit 1
}

# Tolerate an optional {"data": {...}} envelope; require a dashboard shape.
jq -ce 'if (has("widgets") | not) and has("data") then .data else . end
        | select(has("widgets") and has("title"))
        | {json: tostring}' <<<"$raw" || {
  echo "Unexpected pup output for dashboard ${dashboard_id}" >&2
  exit 1
}
