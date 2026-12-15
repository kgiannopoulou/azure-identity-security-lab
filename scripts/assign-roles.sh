#!/usr/bin/env bash
# Phase 4 - Assign Azure roles to the CloudSecure Ltd. groups (least privilege).
#
# Usage:
#   az login                        # Owner or User Access Administrator on the lab
#   ./scripts/assign-roles.sh            # assign, verify, export
#   ./scripts/assign-roles.sh --verify   # verify and export only, changes nothing
#
# Idempotent: existing assignments are kept. Nothing is ever removed: access that
# does not match the design is reported and the script exits with status 1.
#
# Writes:
#   reports/rbac-assignments.json            raw export (git-ignored)
#   reports/rbac-assignments.redacted.json   IDs and account names removed, safe to commit
set -euo pipefail

# Git Bash on Windows would rewrite /subscriptions/... into a C:/ path.
export MSYS_NO_PATHCONV=1

RESOURCE_GROUP="rg-identity-security-lab"
RAW_REPORT="reports/rbac-assignments.json"
REDACTED_REPORT="reports/rbac-assignments.redacted.json"

# group | role (always at resource group scope)
ASSIGNMENTS=(
  "CloudSecure-Resource-Admins|Contributor"
  "CloudSecure-Developers|Reader"
  "CloudSecure-Security-Readers|Reader"
)

VERIFY_ONLY=false
case "${1:-}" in
  "") ;;
  --verify) VERIFY_ONLY=true ;;
  *) echo "Usage: $0 [--verify]" >&2; exit 2 ;;
esac

cd "$(dirname "$0")/.."

if ! az account show >/dev/null 2>&1; then
  echo "Not signed in. Run 'az login' first." >&2
  exit 1
fi

# tsv output without the carriage returns the Windows CLI can add.
az_tsv() { az "$@" --output tsv | tr -d '\r'; }

SUBSCRIPTION_ID=$(az_tsv account show --query id)
SCOPE="/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"

if [[ "$(az_tsv group exists --name "$RESOURCE_GROUP")" != "true" ]]; then
  echo "Resource group $RESOURCE_GROUP not found. Run ./scripts/setup-environment.sh first." >&2
  exit 1
fi

# Resolve every group before changing anything.
GROUP_IDS=()
for entry in "${ASSIGNMENTS[@]}"; do
  IFS='|' read -r group _ <<<"$entry"
  gid=$(az_tsv ad group list --filter "displayName eq '$group'" --query "[0].id")
  if [[ -z "$gid" ]]; then
    echo "Group $group not found. Run ./scripts/create-identities.sh first." >&2
    exit 1
  fi
  GROUP_IDS+=("$gid")
done

# Roles a group holds directly at the resource group, one per line.
roles_of() {
  az_tsv role assignment list --resource-group "$RESOURCE_GROUP" \
    --query "[?principalId=='$1'].roleDefinitionName"
}

if [[ "$VERIFY_ONLY" == false ]]; then
  echo "== Role assignments =="
  for i in "${!ASSIGNMENTS[@]}"; do
    IFS='|' read -r group role <<<"${ASSIGNMENTS[$i]}"
    current=$(roles_of "${GROUP_IDS[$i]}")
    if grep -Fxq "$role" <<<"$current"; then
      echo "exists   $group -> $role"
    else
      az role assignment create \
        --assignee-object-id "${GROUP_IDS[$i]}" \
        --assignee-principal-type Group \
        --role "$role" \
        --scope "$SCOPE" \
        --output none
      echo "created  $group -> $role"
    fi
  done
  echo
fi

echo "== Assignments on $RESOURCE_GROUP =="
az role assignment list --resource-group "$RESOURCE_GROUP" --output table

echo
echo "== Check against the design =="
problems=0
for i in "${!ASSIGNMENTS[@]}"; do
  IFS='|' read -r group role <<<"${ASSIGNMENTS[$i]}"
  current=$(roles_of "${GROUP_IDS[$i]}")
  current="${current:-no role}"
  if [[ "$current" == "$role" ]]; then
    echo "OK       $group: $role"
  else
    echo "MISMATCH $group: expected $role, found ${current//$'\n'/, }"
    problems=$((problems + 1))
  fi
done

# Access should come from groups, so any direct user assignment is worth a look.
direct=$(az_tsv role assignment list --resource-group "$RESOURCE_GROUP" \
  --query "[?principalType=='User'].roleDefinitionName")
if [[ -n "$direct" ]]; then
  echo "MISMATCH roles assigned directly to users: ${direct//$'\n'/, }"
  problems=$((problems + 1))
fi

mkdir -p reports
az role assignment list --resource-group "$RESOURCE_GROUP" --output json >"$RAW_REPORT"

# Keep only what a reviewer needs; mask the subscription ID and real accounts.
az role assignment list --resource-group "$RESOURCE_GROUP" \
  --query "[].{principalName:principalName, principalType:principalType, role:roleDefinitionName, scope:scope}" \
  --output json |
  sed -E \
    -e 's#/subscriptions/[^/"]+#/subscriptions/<subscription-id>#g' \
    -e 's#"principalName": "[^"]*@[^"]*"#"principalName": "<user>"#' \
    >"$REDACTED_REPORT"

echo
echo "Saved $RAW_REPORT (git-ignored) and $REDACTED_REPORT"

if ((problems > 0)); then
  echo "$problems problem(s) found. Review them in Access control (IAM)." >&2
  exit 1
fi
