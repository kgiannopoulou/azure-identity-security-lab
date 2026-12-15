# MFA testing

Setup and background: [phase-05-mfa-conditional-access.md](phase-05-mfa-conditional-access.md).

**Status: not run yet.** The *Actual result* column is filled in only from real
sign-ins in the lab tenant. A test that behaves differently from the expectation
is recorded as it happened and added to [findings.md](findings.md).

## Test environment

| Item                             | Value          |
|----------------------------------|----------------|
| Date tested                      | _not recorded_ |
| Entra ID licence (Free, P1, P2)  | _not recorded_ |
| Security Defaults                | _not recorded_ |
| `CA-Require-MFA-Lab` state       | _not recorded_ |

## Results

Path A = Security Defaults, Path B = Conditional Access.

| #  | Path | Test                                                    | Expected result                                                        | Actual result | Pass/Fail |
|----|------|---------------------------------------------------------|------------------------------------------------------------------------|---------------|-----------|
| T1 | Both | `lab-developer` signs in and completes everything asked | Authentication succeeds                                                | _not run_     |           |
| T2 | A    | `lab-developer` signs in for the first time             | MFA registration is required                                           | _not run_     |           |
| T3 | Both | Registered `lab-admin` opens the Azure portal           | Additional verification required, then access                          | _not run_     |           |
| T4 | Both | `lab-developer` enters an invalid password              | Sign-in denied, failure in the log (error 50126)                       | _not run_     |           |
| T5 | Both | `lab-admin` repeats T3 but rejects the MFA request        | Sign-in denied although the password is correct                        | _not run_     |           |
| T6 | B    | Lab user opens My Apps, policy in report-only           | No prompt from the policy, log shows *Report-only: User action required* | _not run_   |           |
| T7 | B    | Emergency account signs in                              | Log shows *Report-only: Not applied*                                   | _not run_     |           |
| T8 | B    | Lab user opens My Apps in a new session, policy **On**  | Additional verification required, policy result *Success*              | _not run_     |           |

Tests for the path that is not used are marked `N/A`.

- T4: enter the wrong password once or twice only. Repeated failures trigger
  smart lockout and change the result.
- T6: use a new private window. If MFA was already completed in the session, the
  log shows *Report-only: Success* instead.
- T8: only after the checklist in section 5.4 of the phase document is complete.

## Sign-in log evidence

One row per test, from **Sign-in logs**. Leave out IP addresses, tenant IDs and
real account names.

| Test | Time (UTC) | Status | Authentication requirement | MFA method | Policy result |
|------|------------|--------|----------------------------|------------|---------------|
|      |            |        |                            |            |               |

## Conclusion

_Written after the tests: what was enforced, what behaved differently than
expected and what was changed as a result._
