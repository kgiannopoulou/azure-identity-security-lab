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
scripts/        JavaScript security auditor (audit-rbac.js)
reports/        Generated audit reports
docs/           Architecture and findings
screenshots/    Evidence from the Azure Portal
```

## Progress

- [x] Phase 1 – Repository and project structure
- [ ] Phases 2–8 – In progress

## Usage

```bash
npm run audit
```
