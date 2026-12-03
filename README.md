# Datadog suborgs with Terraform

Two independent Terraform root configurations:

| Folder | Purpose | Authenticates as |
|---|---|---|
| `01-suborgs/` | Onboard customers in bulk: one child org per entry in the `customers` map | Parent org |
| `02-suborg-config/` | Configure one customer org: roles, users, teams, copied dashboards | Child org |

```
datadog-suborgs/
├── 01-suborgs/            providers.tf variables.tf main.tf outputs.tf
├── 02-suborg-config/      providers.tf variables.tf main.tf outputs.tf
│   ├── envs/<customer>.tfvars  one non-secret var file per customer
│   └── scripts/fetch_dashboard.sh
└── scripts/child-env.sh   exports child credentials into your shell
```

## Prerequisites

- Terraform >= 1.5, `jq`, and [`pup`](https://github.com/DataDog/pup) (only for dashboard copying).
- Multi-organization enabled on the parent account, with an application key allowed to create orgs.
- The `DD_HOST` (Terraform) and `DD_SITE` (pup) for your Datadog site, for example `https://api.datadoghq.eu` and `datadoghq.eu`.

## Authentication (no credentials in `.tf` or `.tfvars`)

Providers are empty (`provider "datadog" {}`) and read the environment.

| Variable | Used by | Meaning |
|---|---|---|
| `DD_API_KEY`, `DD_APP_KEY` | Terraform provider | Parent keys in stage 1, child keys in stage 2 |
| `DD_HOST` | Terraform provider | API URL of your site |
| `DD_SITE` | pup | Site name |
| `PARENT_DD_API_KEY`, `PARENT_DD_APP_KEY` | `fetch_dashboard.sh` | Optional fallback for reading parent dashboards when no pup session exists |

Load keys from a secrets manager or your shell session, never from a committed file. For parent dashboard reads, prefer a pup OAuth session over long-lived keys:

```bash
export DD_SITE=datadoghq.com
pup auth login --org parent        # browser OAuth, tokens stored in the OS keychain
```

## Usage

### Stage 1: onboard customers (child orgs)

```bash
export DD_API_KEY=... DD_APP_KEY=... DD_HOST=https://api.datadoghq.com   # parent org
cd 01-suborgs
cp terraform.tfvars.example terraform.tfvars    # edit the customers map
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

Add an entry to the `customers` map to onboard another customer; every key is processed in one run. The key is the customer name (lowercase slug, kept stable forever) and `org_name` is the child org's display name:

```hcl
customers = {
  acme-corp = { org_name = "Acme Corp" }
  globex    = { org_name = "Globex Inc" }
}
```

All customers are created in the site/region of the parent org (one provider, one `DD_HOST`). To onboard customers in another region, use a separate parent org and a separate run of this project.

### Stage 2: configure a customer org

```bash
cd 02-suborg-config
cp envs/example.tfvars envs/acme-corp.tfvars         # edit roles, users, teams, dashboards
eval "$(../scripts/child-env.sh acme-corp)"          # sets DD_API_KEY / DD_APP_KEY for emea in this shell
terraform init
terraform workspace select -or-create acme-corp      # one state per customer
terraform plan -var-file=envs/acme-corp.tfvars -out=tfplan
terraform apply tfplan
```

Use a fresh shell (or `unset DD_API_KEY DD_APP_KEY`) when switching customers so credentials never leak between them. To roll out to many customers, loop over keys in CI with one job per customer, each with only its own credentials.

## What stage 2 manages (per customer)

- **Roles and users:** custom roles from `roles`; users from `users`, mapped to built-in or custom roles. Built-in roles are looked up by name.
- **Teams:** `teams` with `admins` and `members`. The provider only supports the `admin` team role; other members are added without a role.
- **Dashboards:** each ID in `dashboard_ids` is read from the parent org by `scripts/fetch_dashboard.sh` (pup), stripped of org-specific fields, and created with `datadog_dashboard_json`.

Dashboard limits: monitors, SLOs, notebooks and restricted roles referenced by ID still point to the parent org's objects; recreate those in the customer org first or edit the JSON. Copies are one-way: changes in the parent are applied on the next `terraform apply`, and edits made in the customer org UI are reverted.

## Best practices

- **Pin versions.** Providers use `~>` constraints; commit `.terraform.lock.hcl` and review upgrades in a PR.
- **Remote state with locking and encryption.** Configure a backend before the first apply (examples are commented in `providers.tf`). Use one state per root and one workspace per customer so a bad apply is contained.
- **Plan, review, then apply** a saved plan file (`-out=tfplan`) in CI. Require approval on the plan for stage 1.
- **Keep the split.** Stage 1 rarely changes and holds org-level power; stage 2 changes often with child-scoped credentials only.
- **Small, typed inputs.** Variables have types and `validation` blocks; keep per-customer values in `envs/<customer>.tfvars` and treat the map keys as permanent identifiers.
- **`for_each` over `count`** so adding or removing an entry does not reshuffle resources.
- **Format and validate** with `terraform fmt -recursive` and `terraform validate`; add `tflint` and `trivy config` to CI.
- **Org removal is deliberate.** `prevent_destroy` blocks removing a customer from the map. To offboard a customer, run `terraform state rm 'datadog_child_organization.this["<customer>"]'`, then disable the org in Datadog. Terraform cannot delete orgs.

## Security

- **State contains secrets.** Stage 1 state includes every customer org API and application key. Use an encrypted backend with restricted access, versioning, and audit logging; never commit state or plans.
- **Least privilege.** The parent application key needs org-management rights only for stage 1. Run stage 2 with the customer org's key only, and scope who can read stage 1 outputs (`customer_credentials` is marked sensitive but is readable by anyone with state access).
- **No static secrets.** Credentials only come from environment variables or pup's OAuth session. `.gitignore` excludes `*.tfstate`, `*.tfplan`, `terraform.tfvars` and `.env*`. Add a secret scanner (for example gitleaks) as a pre-commit hook.
- **Rotate keys.** Rotate child org keys on a schedule and after any exposure; with a replaced key, re-run stage 1 and refresh your shell with `child-env.sh`.
- **Keep CI logs clean.** Do not run `terraform output -json` or `child-env.sh` where output is logged, and mask `DD_API_KEY` and `DD_APP_KEY` in your CI.
- **Isolation of parent reads.** `fetch_dashboard.sh` removes the child's `DD_API_KEY`/`DD_APP_KEY` before calling pup so it can only read from the parent session you configured.
- **Review dashboard JSON.** Copied dashboards can embed links, template variables and tags from the parent; review them for data you do not want exposed to the customer's users.
