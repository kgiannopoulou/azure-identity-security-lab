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

_Detailed design is added as each phase is completed._
