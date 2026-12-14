# Phase 2 – Prepare the Azure environment

## Requirements

- An Azure subscription (a dedicated lab / free-trial subscription, never an employer or production tenant)
- A Microsoft Entra tenant
- Permission to create resource groups and role assignments (Owner, or Contributor + User Access Administrator)

## 2.1 Sign in

Sign in to the [Azure Portal](https://portal.azure.com) with the lab account.

## 2.2 Resource group

| Setting        | Value                         |
|----------------|-------------------------------|
| Subscription   | Lab subscription              |
| Resource group | `rg-identity-security-lab`    |
| Region         | `westeurope` (any available)  |
| Tags           | `Environment=Lab`             |

Portal: **Resource groups → Create → Review + Create → Create**.

CLI equivalent:

```bash
az group create \
  --name rg-identity-security-lab \
  --location westeurope \
  --tags Environment=Lab Project=azure-identity-security-lab
```

## 2.3 Azure CLI

```bash
az login
az account list --output table
az account set --subscription "YOUR_SUBSCRIPTION_ID"
az account show --output table
```

Scope used for every role assignment in this lab:

```bash
SUBSCRIPTION_ID=$(az account show --query id -o tsv)
SCOPE="/subscriptions/$SUBSCRIPTION_ID/resourceGroups/rg-identity-security-lab"
```

## Automated setup

`scripts/setup-environment.sh` performs steps 2.2–2.3 in one go (idempotent):

```bash
az login
./scripts/setup-environment.sh [SUBSCRIPTION_ID] [LOCATION]
source .env.lab   # SUBSCRIPTION_ID, TENANT_ID, RESOURCE_GROUP, SCOPE
```

`.env.lab` is git-ignored: subscription and tenant IDs are not committed.

## Why scope to a resource group?

Assigning roles at the resource-group scope instead of the subscription keeps the
blast radius small: a lab identity can only touch `rg-identity-security-lab`.
This is the first least-privilege decision in the lab.

## Evidence

Screenshots for this phase go in `screenshots/` (`phase2-resource-group.png`,
`phase2-az-account-show.png`). Blur subscription and tenant IDs before committing.
