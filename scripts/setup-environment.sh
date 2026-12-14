#!/usr/bin/env bash
# Phase 2 - Prepare the Azure environment for the CloudSecure Ltd. lab.
#
# Usage:
#   az login
#   ./scripts/setup-environment.sh [SUBSCRIPTION_ID] [LOCATION]
#
# Idempotent: re-running it keeps the existing resource group.
# Writes the subscription and scope to .env.lab (git-ignored) so later
# phases can `source .env.lab`.
set -euo pipefail

RESOURCE_GROUP="rg-identity-security-lab"
SUBSCRIPTION_ID="${1:-}"
LOCATION="${2:-westeurope}"

if ! az account show >/dev/null 2>&1; then
  echo "Not signed in. Run 'az login' first." >&2
  exit 1
fi

if [[ -n "$SUBSCRIPTION_ID" ]]; then
  az account set --subscription "$SUBSCRIPTION_ID"
fi

echo "== Active subscription =="
az account show --output table

SUBSCRIPTION_ID=$(az account show --query id -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)

if [[ "$(az group exists --name "$RESOURCE_GROUP")" == "true" ]]; then
  echo "Resource group $RESOURCE_GROUP already exists."
else
  echo "Creating resource group $RESOURCE_GROUP in $LOCATION..."
  az group create \
    --name "$RESOURCE_GROUP" \
    --location "$LOCATION" \
    --tags Environment=Lab Project=azure-identity-security-lab \
    --output table
fi

SCOPE="/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"

cat > .env.lab <<ENV
SUBSCRIPTION_ID=$SUBSCRIPTION_ID
TENANT_ID=$TENANT_ID
RESOURCE_GROUP=$RESOURCE_GROUP
SCOPE=$SCOPE
ENV

echo
echo "== Resource group =="
az group show --name "$RESOURCE_GROUP" --query "{name:name, location:location, tags:tags}" --output json
echo
echo "SCOPE=$SCOPE"
echo "Saved to .env.lab - load it in later phases with: source .env.lab"
