# Functional QA Checkpoint — 2026-12-31

## Scope and method

This checkpoint records source-level review, CI evidence and read-only hosted development database checks. It does not claim that authenticated browser workflows or hosted Auth/JWT tenant isolation have passed. No records were created, updated or deleted during this review.

## Results

| Check | Result | Evidence |
|---|---|---|
| Main branch | PASS | Main is at `d7c8d77c0267c8519d4e25b35ebee3073ed0d97f` |
| Application CI | PASS | Run #273: type-check, lint and production build completed successfully |
| Database CI | PASS | Run #273: all ordered migrations and isolated demo-access lifecycle integration tests completed successfully |
| Vercel deployment | PASS / protected | Current main commit deployment marked READY; SSO protection applies to all deployment targets |
| Hosted migrations | PASS | Development migration history through `scope_subject_permissions` (0025) |
| Public table RLS | PASS | 30/30 public tables have RLS enabled |
| Control schema access | PASS | All 10 control tables have RLS enabled; no direct client SELECT privilege found for anon/authenticated |
| SECURITY DEFINER configuration | PASS with warnings | 33 public functions; all have fixed search_path; 1 anon-executable and 27 authenticated-executable |
| Critical security findings | PASS | Supabase advisor returned zero critical findings |
| Health findings | PASS | Current health check returned zero warning findings |
| Hosted Auth/JWT matrix | BLOCKED / NOT RUN | 36 cases are documented but require a separate staging project, controlled inboxes and isolated identities |
| Authenticated browser QA | BLOCKED / NOT RUN | No approved staging identity set; Vercel SSO remains enabled |

## Source-reviewed workflow scope

The prospect demo route contains server-backed modules and server actions for:
- Admissions: create enquiries and update statuses.
- Students: create records and update enrolment status.
- Academics: academic years, terms, classes, subjects, class-subject assignments, timetables and teacher assignments.
- Fees: fee schedules, invoices and manually recorded payment entries/balances. No payment gateway is connected.
- Staff: staff directory entries and status updates. Account linking and invitation management are not part of this workflow.

Each implemented module obtains the signed-in user's demo workspace context before loading or mutating workspace records, and server actions apply role checks before writes. This is source review, not a substitute for browser execution using separate identities and cross-tenant negative tests.

## Known incomplete areas

- The authenticated `/portal` institution landing page is still a membership/workspace shell.
- School overview and Communications in the prospect demo are informational previews.
- Attendance, assessment/results, parent/guardian portals, delivered messaging, full reporting and staff account invitations are not complete.
- Finance is a demonstration ledger only; no external payment processor is integrated.
- The root README and earlier implementation notes had drifted from the current implementation; this branch updates those descriptions and the readiness record.

## Security observations

- One anonymous-executable SECURITY DEFINER function is the intended `request_demo_enrollment` entry point. Do not revoke it without replacing the public prospect-enrolment flow.
- 27 authenticated-executable SECURITY DEFINER functions remain flagged by the advisor. All 33 public SECURITY DEFINER functions have a fixed search_path, but this does not prove every permission path is safe; retain function-by-function review and negative tests.
- Leaked-password protection remains disabled.
- No IP-level rate limiting has been verified for prospect enrolment.
- Zero critical advisor findings is not a security certification.

## Data protection during QA

No test records were inserted. The existing Christian Fellowship prospect workspace, access package and participant state were not accessed or modified. Do not use them for test fixtures. All future demo tests must use fictional data in a separately approved staging environment.

## Next QA stage

1. Prepare an isolated staging project only after account-owner approval of any costs.
2. Provision controlled fictional identities and test inboxes.
3. Execute all 36 hosted Auth/JWT cases, capturing outcomes without storing passwords, access codes, cookies or tokens.
4. Run browser-level positive and negative workflows for owner controls and each implemented module.
5. Fix defects on a dedicated branch, rerun CI, and obtain explicit approval before merging or releasing.

## Release decision

**Not approved for public release or real school data.** Keep SSO protection enabled. Do not create paid infrastructure, change billing, connect a domain, disable SSO or publish publicly without explicit approval.
