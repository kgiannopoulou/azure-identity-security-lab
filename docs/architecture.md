# Architecture

Fictional company: **CloudSecure Ltd.**

```
Microsoft Entra ID        Users · Groups · Applications · MFA
        │
Azure RBAC                Least privilege · Role assignments · Scope
        │
Azure Resources           Resource groups and services
        │
Security Controls         MFA · Conditional Access
        │
JavaScript Auditor        Collect role assignments · Identify risks · Generate reports
```

## Departments and intended access

| Department        | Role             | Permissions                               |
|-------------------|------------------|-------------------------------------------|
| IT Administrators | Administrator    | Manage selected Azure resources           |
| Developers        | Developer        | Access application resources              |
| Security Analysts | Security Analyst | Read security configurations and reports  |

## Identities (Phase 3)

| Department        | Entra security group             | Test user       |
|-------------------|----------------------------------|-----------------|
| IT Administrators | `CloudSecure-Resource-Admins`    | `lab-admin`     |
| Developers        | `CloudSecure-Developers`         | `lab-developer` |
| Security Analysts | `CloudSecure-Security-Readers`   | `lab-analyst`   |

All groups are security groups with assigned membership. Azure roles are granted
to groups, never directly to users, and scoped to `rg-identity-security-lab`.

## Role assignments (Phase 4)

| Group                          | Azure role  | Scope                      |
|--------------------------------|-------------|----------------------------|
| `CloudSecure-Resource-Admins`  | Contributor | `rg-identity-security-lab` |
| `CloudSecure-Developers`       | Reader      | `rg-identity-security-lab` |
| `CloudSecure-Security-Readers` | Reader      | `rg-identity-security-lab` |

Nobody in the lab groups is Owner, so none of them can grant access to others.
See [phase-04-rbac.md](phase-04-rbac.md).

## Identity protection (Phase 5)

| Licence  | Control                                                                  |
|----------|--------------------------------------------------------------------------|
| Free     | Security Defaults enabled for the whole tenant                           |
| P1 or P2 | `CA-Require-MFA-Lab`: lab groups only, report-only first, emergency account excluded |

See [phase-05-mfa-conditional-access.md](phase-05-mfa-conditional-access.md).

_Detailed design is added as each phase is completed._
