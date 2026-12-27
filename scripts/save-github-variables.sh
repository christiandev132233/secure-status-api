#!/bin/bash
# Copies the Terraform outputs into GitHub, so the pipeline knows where to deploy.
# These are names and IDs, not secrets.
set -euo pipefail
cd "$(dirname "$0")/.."

terraform -chdir=terraform output -json github_variables \
  | jq -r 'to_entries[] | "\(.key) \(.value)"' \
  | while read -r name value; do
      gh variable set "$name" --body "$value" < /dev/null
    done
