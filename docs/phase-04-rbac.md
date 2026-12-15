# Phase 4 – Configure Azure RBAC

Azure RBAC controls what users and groups can do with Azure resources. Every
role assignment combines three things:

| Part               | Question it answers       | In this lab                        |
|--------------------|---------------------------|------------------------------------|
| Security principal | Who gets access?          | The three `CloudSecure-*` groups   |
| Role               | What can they do?         | Contributor or Reader              |
| Scope              | Where does it apply?      | `rg-identity-security-lab` only    |

## 4.1 Role design

| Group                          | Azure role  | Scope              | Reason                                    |
|--------------------------------|-------------|--------------------|-------------------------------------------|
| `CloudSecure-Resource-Admins`  | Contributor | Lab resource group | Manages resources, cannot grant access    |
| `CloudSecure-Developers`       | Reader      | Lab resource group | Safe baseline until a need is shown       |
| `CloudSecure-Security-Readers` | Reader      | Lab resource group | Reviews configuration, changes nothing    |

- **Contributor, not Owner, for admins.** Contributor cannot create or delete
  role assignments, so a compromised `lab-admin` cannot give itself or anyone
  else more access.
- **Reader for developers at first.** Extra access is added later as a
  deliberate, documented change (see 4.5).
- **No test user gets Owner**, not even to demonstrate the role.

## 4.2 Assign the roles in the portal

Creating assignments requires Owner, User Access Administrator or Role Based
Access Control Administrator on the resource group.

1. **Resource groups → `rg-identity-security-lab` → Access control (IAM)**
2. **Add → Add role assignment**
3. **Role** tab: choose **Contributor** (listed under *Privileged administrator roles*)
4. **Members** tab: *User, group, or service principal* → **Select members** →
   `CloudSecure-Resource-Admins`
5. **Review + assign**

Repeat with **Reader** (under *Job function roles*) for `CloudSecure-Developers`
and `CloudSecure-Security-Readers`.

### Automated alternative (Azure CLI)

```bash
az login
./scripts/assign-roles.sh            # assign, verify and export
./scripts/assign-roles.sh --verify   # verify and export only
```

The script can be re-run safely. It never removes access: if a group holds a
different or additional role, or a role is assigned directly to a user, it
reports a `MISMATCH` and exits with status 1.

## 4.3 Verify the assignments

```bash
az role assignment list \
  --resource-group rg-identity-security-lab \
  --output table
```

Expected: three rows, one per group, with the roles from 4.1.

This lists only assignments made **on the resource group**. Roles granted higher
up are inherited and also apply, so check them too:

```bash
az role assignment list \
  --resource-group rg-identity-security-lab \
  --include-inherited \
  --output table
```

The account that owns the subscription normally appears here as Owner. None of
the `CloudSecure-*` groups or `lab-*` users should have an inherited role.

### Export the evidence

```bash
az role assignment list \
  --resource-group rg-identity-security-lab \
  --output json > reports/rbac-assignments.json
```

The raw export contains the subscription ID, object IDs and possibly real account
names, so it is git-ignored. `assign-roles.sh` also writes
`reports/rbac-assignments.redacted.json` with those values removed. That is the
version to commit.

## 4.4 The security difference

| Action                                | Reader | Contributor | Owner |
|---------------------------------------|:------:|:-----------:|:-----:|
| View resources and their settings     | ✅     | ✅          | ✅    |
| Create, change or delete resources    | ❌     | ✅          | ✅    |
| Assign roles to other people          | ❌     | ❌          | ✅    |

Scenario: a developer tries to delete a resource. As Reader the request is
refused. As Contributor it would succeed, but only inside the assigned scope.

### Test it

As the lab owner, create a disposable resource (an empty network security group
has no charge):

```bash
az network nsg create --resource-group rg-identity-security-lab --name nsg-rbac-test
```

Sign in as each test user (`az login`, ideally in a private browser window) and try:

```bash
# 1. Read
az network nsg show --resource-group rg-identity-security-lab --name nsg-rbac-test --query name

# 2. Delete
az network nsg delete --resource-group rg-identity-security-lab --name nsg-rbac-test
```

| Signed in as    | 1. Read | 2. Delete             |
|-----------------|---------|-----------------------|
| `lab-developer` | Works   | `AuthorizationFailed` |
| `lab-analyst`   | Works   | `AuthorizationFailed` |
| `lab-admin`     | Works   | Works (test it last)  |

These are the expected results. New assignments can take up to 10 minutes to
apply; sign out and in again if access looks wrong.

## 4.5 Optional: controlled change for developers

If a test scenario needs developers to deploy resources, replace the role, then
roll it back. Add the new role first and remove the old one after, so there is no
gap in access:

```bash
source .env.lab
export MSYS_NO_PATHCONV=1   # Git Bash on Windows only: keeps the scope path intact
GROUP_ID=$(az ad group show --group CloudSecure-Developers --query id -o tsv)

az role assignment create --assignee-object-id "$GROUP_ID" \
  --assignee-principal-type Group --role Contributor --scope "$SCOPE"
az role assignment delete --assignee "$GROUP_ID" --role Reader --scope "$SCOPE"
```

While the change is active, `assign-roles.sh --verify` reports a mismatch for
`CloudSecure-Developers`. To roll back, run the same commands with the two roles
swapped.

## Evidence

Added once the assignments exist in the lab tenant (blur IDs and real account names):

| File                                     | Shows                                        |
|------------------------------------------|----------------------------------------------|
| `reports/rbac-assignments.redacted.json` | Exported role assignments                    |
| `screenshots/phase4-iam-assignments.png` | IAM → Role assignments on the resource group |
| `screenshots/phase4-cli-list.png`        | `az role assignment list` table output       |
| `screenshots/phase4-reader-denied.png`   | `AuthorizationFailed` for `lab-developer`    |

## References

- [What is Azure RBAC?](https://learn.microsoft.com/azure/role-based-access-control/overview)
- [Azure RBAC best practices](https://learn.microsoft.com/azure/role-based-access-control/best-practices)
- [Azure built-in roles](https://learn.microsoft.com/azure/role-based-access-control/built-in-roles)
