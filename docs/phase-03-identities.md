# Phase 3 – Create users and security groups

Tool: [Microsoft Entra admin center](https://entra.microsoft.com) (lab tenant only).

## 3.1 Security groups

**Identity → Groups → All groups → New group**

| Group name                     | Purpose                          | Group type | Membership type |
|--------------------------------|----------------------------------|------------|-----------------|
| `CloudSecure-Resource-Admins`  | Manage lab resources             | Security   | Assigned        |
| `CloudSecure-Developers`       | Work with application resources  | Security   | Assigned        |
| `CloudSecure-Security-Readers` | Read security configurations     | Security   | Assigned        |

## 3.2 Test users

**Identity → Users → All users → New user → Create new user**

| Test user       | Department  | Job title         |
|-----------------|-------------|-------------------|
| `lab-admin`     | IT          | IT Administrator  |
| `lab-developer` | Development | Developer         |
| `lab-analyst`   | Security    | Security Analyst  |

- UPN: `<user>@<lab-tenant>.onmicrosoft.com`
- Auto-generated temporary password, **Require password change at first sign-in** on
- These are test identities. My own administrator account is not used for any of
  the department roles.

## 3.3 Group membership

**Groups → _group_ → Members → Add members**

| User            | Group                          |
|-----------------|--------------------------------|
| `lab-admin`     | `CloudSecure-Resource-Admins`  |
| `lab-developer` | `CloudSecure-Developers`       |
| `lab-analyst`   | `CloudSecure-Security-Readers` |

## Automated alternative (Azure CLI)

`scripts/create-identities.sh` does 3.1–3.3 in one idempotent run:

```bash
az login                                # admin of the lab tenant
./scripts/create-identities.sh          # or: ./scripts/create-identities.sh yourlab.onmicrosoft.com
```

What it does:

1. Detects the tenant's default domain through Microsoft Graph (or takes it as an argument).
2. Creates the three security groups (`az ad group create`: security-enabled, assigned membership).
3. Creates the three users with a random 16-character temporary password and
   `--force-change-password-next-sign-in true`.
4. Sets `department`, `jobTitle` and `companyName` through Microsoft Graph
   (`az ad user create` has no department option).
5. Adds each user to their group if not already a member.
6. Prints each group's members and the users' departments for verification.

Temporary passwords are written only to `.lab-credentials.txt` (git-ignored,
owner-readable). Delete the file once the users have signed in for the first time.

Manual CLI equivalents, one per resource:

```bash
az ad group create --display-name CloudSecure-Developers --mail-nickname CloudSecure-Developers
az ad user create  --display-name "Lab Developer" \
  --user-principal-name lab-developer@<domain> \
  --password '<temporary>' --force-change-password-next-sign-in true
az ad group member add --group CloudSecure-Developers \
  --member-id $(az ad user show --id lab-developer@<domain> --query id -o tsv)
```

## Why groups, not users?

Roles in the next phase are assigned to **groups**, never to individual users.
Access then follows membership: moving someone between departments, or removing
a leaver, is one membership change instead of hunting down role assignments.
It also keeps the RBAC audit readable — every assignment maps to a department.

## Expected result

Three departments, each with a separate identity and its own access group:

```
CloudSecure-Resource-Admins   ← lab-admin      (IT)
CloudSecure-Developers        ← lab-developer  (Development)
CloudSecure-Security-Readers  ← lab-analyst    (Security)
```

No Azure roles are assigned yet: at the end of this phase the groups hold
identities but grant no access.

## Evidence

Save to `screenshots/` (blur tenant ID and domain where visible):

| File                                    | Shows                                   |
|-----------------------------------------|-----------------------------------------|
| `phase3-groups.png`                     | All groups filtered on `CloudSecure-`   |
| `phase3-members-resource-admins.png`    | Members of CloudSecure-Resource-Admins  |
| `phase3-members-developers.png`         | Members of CloudSecure-Developers       |
| `phase3-members-security-readers.png`   | Members of CloudSecure-Security-Readers |
| `phase3-users.png`                      | All users filtered on `lab-`            |
