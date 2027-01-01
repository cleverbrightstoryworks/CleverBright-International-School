# Functional QA Checkpoint — 2026-12-31

## Scope and method

This checkpoint records source-level review, GitHub Actions evidence and read-only hosted development database checks. It does not claim that authenticated browser workflows or hosted Auth/JWT tenant isolation have passed. No hosted records, schema, Auth settings or deployment settings were changed during this checkpoint.

## Results

| Check | Result | Evidence |
|---|---|---|
| Main branch | PASS | Main is at `0100ad21c35b68eaee481c5e498ee84adeae163a` |
| Merged documentation and privacy CI | PASS | PR #4 and #5 merged; PR #5 CI passed application and database jobs |
| Tenant/campus/division RLS CI | PASS — PR only | PR #6 run #279 passed; PR #6 is merged into `main` as `0100ad21c35b68eaee481c5e498ee84adeae163a` |
| Finance/staff/academic and SECURITY DEFINER CI | PASS — PR only | PR #7 rebased head run #304 passed both jobs, including invoice INSERT/UPDATE scope and SECURITY DEFINER grant/owner-boundary regression tests; PR #7 remains open and unmerged |
| Vercel deployment | READY / protected | SSO protection applies to all deployment targets; not a public release |
| Hosted migrations | PASS | Development migration history through source migration 0025, `scope_subject_permissions`; PR #7 migration 0026 is not applied |
| Public table RLS | PASS | 30/30 public tables have RLS enabled |
| Control schema access | PASS | All 10 control tables have RLS enabled; read-only privilege review found no direct SELECT privilege for anon/authenticated |
| SECURITY DEFINER configuration | PASS with warnings | 33 public functions; all have fixed search_path; one anon-executable and 27 authenticated-executable |
| Critical security findings | PASS | Current Supabase security checks report zero critical findings |
| Informational RLS notices | REVIEWED | 11 RLS-enabled/no-policy notices; RLS remains deny-by-default, and control tables have no direct client SELECT grant in the privilege review |
| Health findings | PASS | Current health check completed with no findings |
| Hosted Auth/JWT matrix | BLOCKED / NOT RUN | 36 cases documented; separate staging, controlled inboxes and isolated identities required |
| Authenticated browser QA | BLOCKED / NOT RUN | No approved staging identity set; Vercel SSO remains enabled |

## Source-reviewed workflow scope

The prospect demo includes server-backed workflows for:
- Admissions: create enquiries and update statuses.
- Students: create records and update enrolment status.
- Academics: academic years, terms, classes, subjects, class-subject assignments, timetables and teacher assignments.
- Fees: fee schedules, invoices and manually recorded payment entries/balances. No payment gateway is connected.
- Staff: staff directory entries and status updates. Account linking and invitation management are not included.

Each implemented module obtains the signed-in user's demo workspace context before loading or mutating workspace records, and server actions apply role checks before writes. This is source review and CI evidence, not a substitute for hosted browser testing using separate identities and cross-tenant negative tests.

## Invoice scope regression — verified

PR #7 adds trigger-level INSERT and UPDATE assertions to ensure invoice scope matches the linked student's campus/division and any scoped fee schedule. The accountant permission test remains under the authenticated accountant identity. The UPDATE trigger assertion runs under the disposable database test owner after `RESET ROLE`, avoiding the accountant's intentionally absent table-level UPDATE grant and directly exercising the trigger. The corrected original PR #7 head `11c2496d311dc44827bc71e2dc056a0e6fed4980` passed CI run #297. After rebasing onto current `main`, head `11cf5fa8cdacac95c930bf47c1bb425ae9e90cfc` passed fresh CI run #304: application type-check, lint and build; all migrations; demo lifecycle; finance/staff/academic RLS and invoice INSERT/UPDATE scope boundaries; SECURITY DEFINER grant/owner checks; tenant scope and profile privacy. All database fixtures are rolled back. PR #7 remains open and unmerged; migration 0026 has not been applied to hosted Supabase.

## Documentation branch verification\n\nPR #8's rebased documentation head `eacba58207d8445830ad5623ec0efc1b95807df5` passed fresh CI run #305, including application verification and database jobs. PR #8 remains open and unmerged.\n\n## Known incomplete areas

- The authenticated `/portal` institution landing page is still a membership/workspace shell.
- School overview and Communications in the prospect demo are informational previews.
- Attendance, assessment/results, parent/guardian portals, delivered messaging, full reporting and staff account invitations are not complete.
- Finance is a demonstration ledger only; no external payment processor is integrated.

## Security observations

- One anonymous-executable SECURITY DEFINER function is the intended `request_demo_enrollment` entry point. Do not revoke it without replacing the public prospect-enrolment flow.
- 27 authenticated-executable SECURITY DEFINER functions remain flagged for review. All 33 public SECURITY DEFINER functions have a fixed search_path, but this does not prove every permission path is safe; retain function-by-function review and negative tests.
- Eleven informational RLS-without-policy notices concern deny-by-default tables; do not add broad policies simply to silence the notices.
- Leaked-password protection remains disabled.
- No IP-level rate limiting has been verified for prospect enrolment.
- Zero critical advisor findings is not a security certification.

## Data protection during QA

The existing Christian Fellowship prospect workspace, access package and participant state must not be used as test fixtures or modified for QA. Future tests must use fictional data in a separately approved staging environment. Do not store passwords, access codes, session cookies, tokens or raw secrets in evidence.

## Next QA stage

1. Obtain account-owner approval for a separate staging project and any associated cost.
2. Provision controlled fictional identities and test inboxes only after approval.
3. Execute all 36 hosted Auth/JWT cases using [the staging execution plan](./STAGING-AUTH-EXECUTION-PLAN.md).
4. Run browser-level positive and negative workflows for owner controls and each implemented module.
5. Fix defects on dedicated branches, rerun CI and obtain explicit approval before merging or releasing.

## Release decision

**Not approved for public release or real school data.** Keep SSO protection enabled. Do not create paid infrastructure, change billing, connect a domain, disable SSO or publish publicly without explicit approval.
