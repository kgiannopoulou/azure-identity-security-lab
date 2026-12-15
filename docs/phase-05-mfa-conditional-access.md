# Phase 5 – MFA and Conditional Access

Goal: a stolen password alone must not be enough to sign in as a CloudSecure user.

## 5.1 Check Security Defaults

[Entra admin center](https://entra.microsoft.com) → **Identity → Overview →
Properties → Manage security defaults**. Note whether it is **Enabled** before
changing anything. New tenants normally have it on.

### Which option does the licence allow?

| Capability                            | Free | P1  | P2  |
|---------------------------------------|:----:|:---:|:---:|
| Security Defaults                     | ✅   | ✅  | ✅  |
| Custom Conditional Access policies    | ❌   | ✅  | ✅  |
| Risk-based Conditional Access, PIM    | ❌   | ❌  | ✅  |

P1 is also included in some bundles, such as Microsoft 365 Business Premium.

### Choosing between them

| Tenant   | Use in this lab                                                    |
|----------|--------------------------------------------------------------------|
| Free     | Security Defaults, left **Enabled** (Path A)                       |
| P1 or P2 | `CA-Require-MFA-Lab` in **Report-only**, reviewed before use (Path B) |

## 5.2 Configure MFA

### Path A – Security Defaults (Free)

1. **Manage security defaults → Enabled → Save**
2. Sign in as each `lab-*` user and register Microsoft Authenticator.

Every user must register for MFA. Administrators are asked for it at every
sign-in, other users when Microsoft considers it necessary. Legacy
authentication is blocked. There is nothing to tune: no exclusions, no per-group
targeting and no report-only mode.

### Path B – Conditional Access (P1 or higher)

**Protection → Conditional Access → Policies → New policy**

| Setting          | Value                                                          |
|------------------|----------------------------------------------------------------|
| Name             | `CA-Require-MFA-Lab`                                           |
| Users – include  | The three `CloudSecure-*` groups, **not** All users            |
| Users – exclude  | Emergency access account                                       |
| Target resources | All resources (formerly "All cloud apps")                      |
| Grant            | Grant access → Require multifactor authentication              |
| Enable policy    | **Report-only**                                                |

All resources is a safe target here because only the lab groups are included.
It also avoids leaving an app unprotected by accident.

### Safety rules

- **Emergency access account.** Cloud-only, used for nothing else, protected by
  a passkey (FIDO2) and excluded from the policy, so a mistake cannot lock
  everyone out. Microsoft recommends having two.
- **Do not switch Security Defaults off just to try Conditional Access.**
  `CA-Require-MFA-Lab` covers only the lab groups, so every other account,
  including the real administrator, would lose its MFA baseline. Security
  Defaults has to be off before custom policies are enforced, so first prepare a
  policy that also covers administrators.
- **Report-only before On.** Review real sign-ins first, then enable.

### Automated alternative (PowerShell)

```powershell
Install-Module Microsoft.Graph.Authentication -Scope CurrentUser

# Read only: Security Defaults, licence level, policy state
./scripts/configure-mfa.ps1

# Create CA-Require-MFA-Lab in report-only mode (P1 or higher)
./scripts/configure-mfa.ps1 -CreatePolicy -EmergencyAccount breakglass@<domain>
```

The script never enforces a policy, never edits an existing one and never
changes Security Defaults. It refuses to create the policy without an emergency
account to exclude.

## 5.3 Test MFA

Use a private browser window and a `lab-*` user. The test cases and the results
table are in [mfa-testing.md](mfa-testing.md).

**Test report-only at [myapps.microsoft.com](https://myapps.microsoft.com), not
in the Azure portal.** Microsoft enforces MFA itself for the Azure portal and the
Entra admin center, whatever the tenant's policies say. A prompt there does not
show that the lab policy works.

Then check **Monitoring & health → Sign-in logs** → select the sign-in:

| Tab                    | What to look for                                         |
|------------------------|----------------------------------------------------------|
| Basic info             | Status, and the error code for failed sign-ins           |
| Authentication Details | Password step, MFA method and whether each succeeded     |
| Report-only            | Result for `CA-Require-MFA-Lab` (Path B)                 |

Report-only results:

| Result                              | Meaning                                              |
|-------------------------------------|------------------------------------------------------|
| Report-only: Success                | MFA was already satisfied                            |
| Report-only: User action required   | The user **would have been** prompted for MFA        |
| Report-only: Not applied            | The user or app is outside the policy, or excluded   |

Entries can take some minutes to appear. Entra ID Free keeps sign-in logs for
7 days, P1 and P2 for 30, so capture the evidence soon after testing.

## 5.4 Enforce (Path B only)

Switch the policy to **On** only when all of these are true:

- [ ] Every lab user has registered an MFA method
- [ ] Report-only shows the expected result for each lab user
- [ ] The emergency account can sign in and shows *Not applied*
- [ ] Administrators stay covered by MFA once Security Defaults is off

Rollback: set the policy back to **Report-only**, and re-enable Security Defaults
if it was switched off.

## Evidence

Added once the tests have been run (blur tenant ID, domain, IP addresses and real
account names):

| File                                         | Shows                                  |
|----------------------------------------------|----------------------------------------|
| `screenshots/phase5-security-defaults.png`   | Security Defaults state                |
| `screenshots/phase5-ca-policy.png`           | Policy in report-only mode (Path B)    |
| `screenshots/phase5-mfa-prompt.png`          | MFA prompt for a lab user              |
| `screenshots/phase5-signin-log.png`          | Authentication Details of that sign-in |
| `screenshots/phase5-report-only.png`         | Report-only tab (Path B)               |

## References

- [Security defaults](https://learn.microsoft.com/entra/fundamentals/security-defaults)
- [Conditional Access report-only mode](https://learn.microsoft.com/entra/identity/conditional-access/concept-conditional-access-report-only)
- [Mandatory MFA for Azure and admin portals](https://learn.microsoft.com/entra/identity/authentication/concept-mandatory-multifactor-authentication)
- [Emergency access accounts](https://learn.microsoft.com/entra/identity/role-based-access-control/security-emergency-access)
