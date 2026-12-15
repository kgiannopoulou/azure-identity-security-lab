# Azure Identity Security Lab

Hands-on Azure identity security lab covering Microsoft Entra ID, RBAC, MFA and JavaScript security auditing.

## Scenario

I act as the security engineer for **CloudSecure Ltd.**, a fictional company with three departments: IT Administrators, Developers and Security Analysts. The goal is to make sure nobody has more access than they need.

## Objectives

- Identity management with Microsoft Entra ID (users, groups, applications)
- Least-privilege access with Azure RBAC (role assignments and scope)
- Multi-factor authentication and Conditional Access
- Automated RBAC auditing with Node.js

## Tools

Azure Portal · Microsoft Entra ID · Azure RBAC · Azure CLI · Node.js · VS Code · GitHub

## Repository layout

```
scripts/        Environment setup (setup-environment.sh), Entra identities
                (create-identities.sh), role assignments (assign-roles.sh),
                MFA policy (configure-mfa.ps1) and RBAC auditor (audit-rbac.js)
test/           Auditor tests
reports/        Generated audit reports
docs/           Architecture and findings
screenshots/    Evidence from the Azure Portal
```

## Progress

- [x] Phase 1 – Repository and project structure
- [x] Phase 2 – Azure environment (resource group, Azure CLI, scope) – [docs](docs/phase-02-environment.md)
- [x] Phase 3 – Entra ID users and security groups – [docs](docs/phase-03-identities.md)
- [x] Phase 4 – Azure RBAC role assignments – [docs](docs/phase-04-rbac.md)
- [x] Phase 5 – MFA and Conditional Access – [docs](docs/phase-05-mfa-conditional-access.md), [test plan](docs/mfa-testing.md)
- [x] Phase 6 – Node.js RBAC auditor – [docs](docs/phase-06-rbac-auditor.md)
- [ ] Phases 7–8 – In progress

Each phase provides the script and the documentation. Evidence (screenshots and
exports) is added after the phase has been run in the lab tenant.

## Usage

```bash
az login
./scripts/setup-environment.sh   # creates rg-identity-security-lab, writes .env.lab
source .env.lab
./scripts/create-identities.sh   # groups, test users, memberships
./scripts/assign-roles.sh        # least-privilege roles, verification, export
AZURE_SCOPE="$SCOPE" npm run audit:rbac   # flags roles that can grant access
npm test                         # auditor tests, no Azure needed
```

MFA status (PowerShell, needs the `Microsoft.Graph.Authentication` module):

```powershell
./scripts/configure-mfa.ps1      # Security Defaults, licence level, policy state
```
