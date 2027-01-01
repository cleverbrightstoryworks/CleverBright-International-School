# Authentication, Role and Demo-Access Security Review

**Review date:** 2027-01-01  
**Environment:** Hosted Supabase development project; read-only SQL inspection and repository source/CI evidence.  
**Status:** Read-only hosted review refreshed after school PRs #7–#11 were merged. No hosted schema, data, Auth settings or deployment settings changed.

## Confirmed controls

- All 30 public tables have RLS enabled.
- All 10 control-schema tables have RLS enabled; the read-only privilege review found no direct SELECT grant to `anon` or `authenticated`.
- The hosted public function catalogue contains 33 SECURITY DEFINER functions. A direct catalogue query confirmed all 33 have both a fixed `search_path` and `row_security=off`.
- Function ACL inspection confirmed that only `request_demo_enrollment` is executable by `anon`. It is the intentional code-gated prospect-enrolment entry point.
- Legacy `redeem_demo_access_code` is not executable by `anon` or `authenticated`; trigger-only functions are not directly executable by authenticated clients.
- The 27 authenticated-executable SECURITY DEFINER functions include caller-scoped membership/workspace predicates and self-service/session operations, plus owner-management RPCs. Their count alone does not indicate a vulnerability.
- Source review confirmed the three `provision_demo_workspace` overloads delegate to the base owner-checked function; renewal, revocation and expiry changes check active platform-owner identity; package listing checks `is_platform_owner()`.
- The anonymous demo-enrolment entry point validates request inputs and hashes, checks package/workspace lifecycle and activation limits, locks package/workspace rows, and applies a maximum of three pending requests per normalized email/package within 15 minutes.
- Enrolment completion requires an authenticated, email-verified identity and a one-time intent that expires after 15 minutes.
- Package role is database-bound; client-supplied role cannot elevate the role assigned by the package.
- CI includes regression suites for profile directory privacy, tenant/campus/division RLS, and finance/staff/academic scope. These run against isolated disposable PostgreSQL fixtures, not hosted Auth identities.

## Direct RPC exposure interpretation

Authenticated execution is intentional for functions used by RLS policies and authenticated application workflows. The role/scope predicates bind their checks to `auth.uid()`; callers can query only whether their own identity satisfies a requested institution/workspace/role predicate. These functions should remain subject to negative tests for inactive memberships, foreign scope identifiers, expired packages and revoked participants.

Owner RPCs are also callable by authenticated clients because the owner Control Centre uses them. Database-side owner checks must remain the decisive control; hiding the Control Centre route is not sufficient. The SECURITY DEFINER grants and non-owner rejection regression test passed in PR #7 CI runs #297 and #304. The invoice UPDATE assertion was separated from the accountant permission test: accountant INSERT and finance RLS checks remain under the authenticated accountant role, while the trigger-specific UPDATE assertion runs under the disposable database test owner after `RESET ROLE`. The corrected test passed in PR #7 run #310 after rebasing; the merged main-branch CI run #325 also passed both application and database jobs, including invoice scope regression tests. PR #7 is now merged into `main`; its migration 0026 is still not applied to the hosted development database.

## Current advisor findings

The current Supabase security checks report:
- Zero critical findings.
- One anonymous-executable SECURITY DEFINER function: `request_demo_enrollment`. This is the intended public, code-gated prospect-enrolment entry point; revoking it without a replacement would break that flow.
- 27 authenticated-executable SECURITY DEFINER functions. This is an inventory requiring function-by-function review, not proof that all 27 are unsafe. Do not blanket-revoke functions used by RLS helpers or authenticated workflows.
- Leaked-password protection is disabled.
- Eleven informational RLS-without-policy notices: ten control-schema tables and `public.demo_enrollment_intents`. RLS with no policy is deny-by-default; the control tables also have no direct client SELECT grant in the reviewed privilege check. Preserve the boundary and verify service/owner RPC access separately.
- The health check completed with no findings.

## Remaining risks and unverified controls

- Hosted Auth/JWT matrix has not been executed; real email verification, callback, session refresh, recovery and hosted cross-tenant behaviour remain unverified.
- No IP-level rate limiting has been verified for demo enrolment. The database limit is per normalized email/package, not an IP control.
- Trusted edge/WAF/provider controls have not been independently evidenced.
- Leaked-password protection remains disabled; enabling it may require a paid plan and account-owner action.
- Zero critical advisor findings is not a security certification.

## Latest CI evidence

- PR #7 run #297 passed on its original corrected head; rebased PR #7 run #304 passed both jobs: type-check, lint, build, all migrations, demo lifecycle, finance/staff/academic RLS including invoice INSERT/UPDATE scope boundaries, SECURITY DEFINER grants/owner boundaries, tenant scope and profile privacy.
- PR #6 run #279 passed both application and database jobs, including authenticated tenant/campus/division RLS regression tests. PR #6 merged into `main` as `0100ad21c35b68eaee481c5e498ee84adeae163a`; its PR-head CI run #279 passed.
- PR #8 rebased documentation head run #305 passed both application and database jobs.

## Additional hosted verification — 2027-01-01

- Read-only migration 0026 preflight found one existing invoice and zero missing-student, student-scope, missing-fee-schedule or fee-schedule-scope mismatches. Migration 0026 remains unapplied; the preflight does not authorise execution.
- Supabase currently lists no development branches for this project. No staging identities or test inboxes exist.
- Current Vercel project state remains `live: false`; its latest production-target deployment is READY but SSO protection remains enabled for all deployments.

## Required next steps

1. Obtain account-owner approval for a separate staging project, region, cost, controlled test inboxes and test identities.
2. Execute the 36-case matrix in `HOSTED-AUTH-TEST-MATRIX.md` using the procedure in `STAGING-AUTH-EXECUTION-PLAN.md`.
3. Review the authenticated-executable SECURITY DEFINER functions against their callers, grants, input validation, ownership/scope checks and negative tests. Do not revoke by category alone.
4. Obtain explicit approval and a backup/rollback plan before applying migration 0026 to hosted Supabase.
5. Evidence trusted network abuse controls or explicitly document the absence of IP-level protection and its release impact.
6. Reassess leaked-password protection with the account owner before any plan change.
7. Keep Vercel SSO protection and the existing prospect demo state unchanged.

## Scope limitation

This review is not a penetration test, production audit or hosted Auth test report. No existing prospect workspace/package, including Christian Fellowship, was used as a fixture.
