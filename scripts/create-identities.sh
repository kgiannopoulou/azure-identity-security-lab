#!/usr/bin/env bash
# Phase 3 - Create CloudSecure Ltd. users and security groups in Microsoft Entra ID.
#
# Usage:
#   az login                         # as an admin of the LAB tenant
#   ./scripts/create-identities.sh [DOMAIN]
#
# DOMAIN defaults to the tenant's default verified domain
# (e.g. yourlab.onmicrosoft.com).
#
# Idempotent: existing groups, users and memberships are kept.
# Temporary passwords for newly created users are written to
# .lab-credentials.txt (git-ignored). Users must change them at first sign-in.
set -euo pipefail

# group | description
SEC_GROUPS=(
  "CloudSecure-Resource-Admins|Manage lab resources"
  "CloudSecure-Developers|Work with application resources"
  "CloudSecure-Security-Readers|Read security configurations"
)

# user | display name | department | job title | group
USERS=(
  "lab-admin|Lab Admin|IT|IT Administrator|CloudSecure-Resource-Admins"
  "lab-developer|Lab Developer|Development|Developer|CloudSecure-Developers"
  "lab-analyst|Lab Analyst|Security|Security Analyst|CloudSecure-Security-Readers"
)

CREDS_FILE=".lab-credentials.txt"
umask 077   # credentials file is readable by the owner only

if ! az account show >/dev/null 2>&1; then
  echo "Not signed in. Run 'az login' first." >&2
  exit 1
fi

DOMAIN="${1:-}"
if [[ -z "$DOMAIN" ]]; then
  DOMAIN=$(az rest --method get \
    --url "https://graph.microsoft.com/v1.0/domains" \
    --query "value[?isDefault].id | [0]" -o tsv)
fi
echo "Tenant domain: $DOMAIN"

# Random temporary password that meets Entra complexity rules
# (upper, lower, digit, symbol; 16 chars).
gen_password() {
  local body
  # Read a fixed number of bytes so no pipe stage dies of SIGPIPE under pipefail.
  body=$(head -c 48 /dev/urandom | base64 | LC_ALL=C tr -dc 'A-Za-z0-9' | cut -c1-12)
  printf 'Lb%s#7' "$body"
}

group_id() {
  az ad group list --filter "displayName eq '$1'" --query "[0].id" -o tsv
}

echo
echo "== Security groups =="
for entry in "${SEC_GROUPS[@]}"; do
  IFS='|' read -r name description <<<"$entry"
  if [[ -n "$(group_id "$name")" ]]; then
    echo "exists   $name"
  else
    # az ad group create makes a security group with assigned membership.
    az ad group create \
      --display-name "$name" \
      --mail-nickname "$name" \
      --description "$description" \
      --output none
    echo "created  $name"
  fi
done

echo
echo "== Test users =="
for entry in "${USERS[@]}"; do
  IFS='|' read -r alias display department title group <<<"$entry"
  upn="$alias@$DOMAIN"

  if user_id=$(az ad user show --id "$upn" --query id -o tsv 2>/dev/null); then
    echo "exists   $upn"
  else
    password=$(gen_password)
    user_id=$(az ad user create \
      --display-name "$display" \
      --user-principal-name "$upn" \
      --password "$password" \
      --force-change-password-next-sign-in true \
      --query id -o tsv)
    echo "$upn  $password" >>"$CREDS_FILE"
    echo "created  $upn (temporary password saved to $CREDS_FILE)"
  fi

  # az ad user create has no department field: set it through Microsoft Graph.
  az rest --method patch \
    --url "https://graph.microsoft.com/v1.0/users/$user_id" \
    --headers "Content-Type=application/json" \
    --body "{\"department\":\"$department\",\"jobTitle\":\"$title\",\"companyName\":\"CloudSecure Ltd.\"}" \
    --output none

  gid=$(group_id "$group")
  if [[ "$(az ad group member check --group "$gid" --member-id "$user_id" --query value -o tsv)" == "true" ]]; then
    echo "         already in $group"
  else
    az ad group member add --group "$gid" --member-id "$user_id"
    echo "         added to $group"
  fi
done

echo
echo "== Verification =="
for entry in "${SEC_GROUPS[@]}"; do
  IFS='|' read -r name _ <<<"$entry"
  echo "-- $name"
  az ad group member list --group "$name" \
    --query "[].{user:userPrincipalName, name:displayName}" -o table
done
echo
# az ad user list does not return department, so query Graph with $select.
az rest --method get \
  --url "https://graph.microsoft.com/v1.0/users?\$filter=startswith(userPrincipalName,'lab-')&\$select=userPrincipalName,displayName,department,jobTitle" \
  --query "value[].{upn:userPrincipalName, name:displayName, department:department, title:jobTitle}" -o table
