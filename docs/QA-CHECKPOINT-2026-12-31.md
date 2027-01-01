# Functional QA Checkpoint — 2027-01-01

## Scope and method

This checkpoint records the merged repository state, GitHub Actions evidence and read-only hosted development database checks. It does not claim that authenticated browser workflows or hosted Auth/JWT tenant isolation have passed. No hosted records, schema, Auth settings or deployment settings were changed during this checkpoint.

## Results

| Check | Result | Evidence |
|---|---|---|
| Main branch | PASS | Verified main commit `a10d08bd253cad5df2ff1422b98a3b299d589f51` |
| School repository PRs | PASS — merged | PRs #1, #3–#11 are merged; obsolete PR #2 was closed as superseded |
| Latest application CI | PASS | Main CI run #325: calendar-date tests, type-check, lint and build |
| Latest database CI | PASS | Main CI run #325: migrations, demo lifecycle, profile privacy, tenant scope, finance/staff/academic RLS, invoice scope and SECURITY DEFINER owner-boundary tests |
| Vercel deployment | READY / protected | Latest production-target deployment is READY; SSO protection applies to all deployment targets; project is not marked live |
| Hosted migrations | PARTIAL | Hosted history through source migration 0025; migration 0026 is merged in GitHub but not applied to hosted Supabase |
| Migration 0026 data preflight | PASS — read-only | One existing invoice; zero missing-student, student-scope, missing-fee-schedule or fee-schedule-scope mismatches |
| Public table RLS | PASS | 30/30 public tables have RLS enabled |
| Control schema access | PASS | All 10 control tables have RLS enabled; no direct SELECT grant for anon/authenticated |
| SECURITY DEFINER configuration | PASS with warnings | 33 public functions; all have fixed search_path and row_security=off; one anon-executable and 27 authenticated-executable |
| Security advisor | REVIEW | Zero critical findings; 11 informational RLS-without-policy notices; leaked-password protection disabled |
| Hosted Auth/JWT matrix | BLOCKED / NOT RUN | 36 cases documented; separate staging, controlled inboxes and isolated identities required |
| Authenticated browser QA | BLOCKED / NOT RUN | No approved staging identity set; Vercel SSO remains enabled |

## Source-reviewed workflow scope

The prospect demo includes server-backed workflows for:
- Admissions: create enquiries and update statuses.
- Students: create records and update enrolment status; real calendar-date validation is covered by automated tests.
- Academics: academic years, terms, classes, subjects, class-subject assignments, timetables and teacher assignments.
- Fees: fee schedules, invoices and manually recorded payment entries/balances. No payment gateway is connected.
- Staff: staff directory entries and status updates. Account linking and invitation management are not included.

Each implemented module obtains the signed-in user's demo workspace context before loading or mutating workspace records, and server actions apply role checks before writes. This is source review and CI evidence, not a substitute for hosted browser testing using separate identities and cross-tenant negative tests.

## Invoice scope regression — merged and CI-verified

School PR #7 is merged. Its trigger-level INSERT and UPDATE assertions ensure invoice scope matches the linked student's campus/division and any scoped fee schedule. The accountant permission test remains under the authenticated accountant identity. The UPDATE trigger assertion runs under the disposable database test owner after `RESET ROLE`, avoiding the accountant's intentionally absent table-level UPDATE grant and directly exercising trigger logic. The full rebased PR #7 suite passed CI run #310. The latest main-branch run #325 also passed the database regression suite.

The migration is merged in the repository but has not been applied to hosted Supabase. A read-only hosted preflight found one invoice and no current mismatches. Do not treat that preflight as migration approval or proof that the migration has been applied.

## Hosted security observations

- 30/30 public tables and all 10 control-schema tables have RLS enabled.
- No direct SELECT grant to anon/authenticated was found on the control tables.
- All 33 public SECURITY DEFINER functions have fixed search_path and row_security=off.
- One anonymous-executable SECURITY DEFINER function is the intended `request_demo_enrollment` entry point. Do not revoke it without replacing the public prospect-enrolment flow.
- 27 authenticated-executable SECURITY DEFINER functions remain flagged for function-by-function review. Do not blanket-revoke helpers used by RLS or authenticated workflows.
- Eleven informational RLS-without-policy notices concern deny-by-default tables; do not add broad policies merely to silence the notices.
- Leaked-password protection remains disabled.
- No IP-level rate limiting has been verified for prospect enrolment.
- Zero critical advisor findings is not a security certification.

## Staging and data protection

The 36-case hosted Auth/JWT matrix remains prepared but unexecuted. No Supabase staging project or development branch is currently listed, and no controlled test identities or inboxes have been created. The existing Christian Fellowship prospect workspace, access package and participant state must not be used as test fixtures or modified for QA. Future tests must use fictional data in a separately approved staging environment. Do not store passwords, access codes, session cookies, tokens or raw secrets in evidence.

## Next QA stage

1. Obtain account-owner approval for a separate staging project, region, cost and controlled test inboxes/identities.
2. Provision fictional identities and fixtures only after approval.
3. Execute all 36 hosted Auth/JWT cases using the staging execution plan.
4. Obtain explicit approval before applying migration 0026 to hosted Supabase; take and verify an appropriate backup/rollback plan first.
5. Run browser-level positive and negative workflows for owner controls and each implemented module.
6. Fix defects on dedicated branches, rerun CI and update this checkpoint with evidence.

## Release decision

**Not approved for public release or real school data.** Keep SSO protection enabled. Do not create paid infrastructure, change billing, connect a domain, apply hosted migrations, disable SSO or publish publicly without the required explicit approval.
