# Phase 6 – RBAC security auditor (Node.js)

`scripts/audit-rbac.js` reads the role assignments that affect a scope and marks
the ones that could allow privilege escalation. It is read only and has no npm
dependencies.

## How it works

1. Validates `AZURE_SCOPE`.
2. Reads role assignments through the signed-in Azure CLI session, so the script
   never handles a password, token or secret.
3. Classifies each assignment as `OK` or `REVIEW`.
4. Writes a JSON report.

| Status   | When                                                                               |
|----------|------------------------------------------------------------------------------------|
| `REVIEW` | Owner, User Access Administrator or Role Based Access Control Administrator        |
| `REVIEW` | The role name could not be resolved, so the access cannot be judged automatically  |
| `OK`     | Everything else                                                                    |

**`REVIEW` does not mean vulnerability.** It means a person should check that the
role is needed, that the scope is as narrow as possible and that the holder is
still the right one. The account that owns the subscription normally appears here
as an inherited Owner.

**`OK` does not mean risk free.** It only means the role is not on the list above.
Contributor, for example, is `OK` because it cannot grant access, but it can still
delete resources. Custom roles are not inspected for individual permissions.

### Which assignments are included

| `scopeLevel`  | Meaning                                                                 |
|---------------|-------------------------------------------------------------------------|
| `inherited`   | Made above the scope (subscription, management group) but still applies |
| `at scope`    | Made on the audited scope itself                                        |
| `below scope` | Made on a single resource inside it, easy to miss in the portal         |

Azure CLI rejects `--all` together with `--scope`, so the script runs two queries
and merges them by assignment ID. Only standing Azure role assignments are read:
Entra directory roles and PIM-eligible assignments are out of scope.

## Run it

Requirements: Node.js 18+, Azure CLI, and read access to role assignments
(Reader on the subscription is enough).

```bash
az login
az account show --output table
```

Set the scope. Bash:

```bash
export AZURE_SCOPE="/subscriptions/YOUR_SUBSCRIPTION_ID/resourceGroups/rg-identity-security-lab"
```

PowerShell:

```powershell
$env:AZURE_SCOPE="/subscriptions/YOUR_SUBSCRIPTION_ID/resourceGroups/rg-identity-security-lab"
```

After Phase 2 the value is already in `.env.lab`: `source .env.lab && export AZURE_SCOPE="$SCOPE"`.

```bash
npm run audit:rbac
```

Illustrative output (real numbers depend on the environment):

```
Starting Azure RBAC audit...

Audit completed!
Total assignments: 4
Items requiring review: 1
  REVIEW  owner@example.com - Owner (inherited): Role can grant access to others
Report saved: reports/rbac-audit.json
Redacted copy: reports/rbac-audit.redacted.json
```

The exit code is 0 when the audit completes, even with items to review, and 1
when it fails.

## Reports

| File                               | Content                                              | In Git |
|------------------------------------|------------------------------------------------------|--------|
| `reports/rbac-audit.json`          | Full report with account names and subscription ID   | No     |
| `reports/rbac-audit.redacted.json` | Same results, only group names kept                  | Yes    |

Each `REVIEW` item is assessed by hand and the decision recorded in
[findings.md](findings.md).

## Tests

```bash
npm test
```

The tests use made-up data and need no Azure access. They cover scope validation,
merging of the two queries, classification and redaction.

## Evidence

Added once the audit has been run in the lab tenant:
`reports/rbac-audit.redacted.json` and `screenshots/phase6-audit-output.png`.
