# CleverBright International School — Production Readiness

**Checkpoint:** 2027-01-01  
**Verified main commit:** `9300f10e94b5c4b4b1e5c2099e740388fdddc22c`  
**Decision:** Preparation only. Not approved for public release or real school data.

## Repository, CI and deployment

- School PRs #1, #3–#11 are merged into `main`; the obsolete dashboard PR #2 was closed as superseded.
- PR #7 adds invoice/student/fee-schedule scope enforcement and finance/staff/academic RLS regression tests.
- PR #8 adds the staging Auth/JWT execution plan and security review documentation.
- PR #9 corrects owner guidance for demo-package management.
- PR #10 documents workspace workflow authorization boundaries.
- PR #11 adds strict calendar-date validation and regression tests for student enrolment.
- Latest main-branch CI run #338 passed both application and database jobs.
- Vercel's latest deployment is READY and targets production, but SSO protection applies to all deployment targets and the project is not marked live. READY is not public availability.
- Preview configuration still uses the development Supabase project. No separate production Supabase project or production environment variables exist.

## Implemented product scope

The private prospect demonstration contains database-backed workflows for admissions enquiries, student records, academic years/terms/classes/subjects/class-subject assignments/timetables/teacher assignments, fee schedules/invoices/manual payment records, and staff directory records/status.

Limits:
- The authenticated `/portal` institution landing page is a membership/workspace shell, not the complete operational school portal.
- School overview and Communications in the prospect workspace are informational previews.
- Attendance, assessments/results, parent/guardian portals, delivered messaging, full reporting and staff account invitations are not complete.
- Finance supports manually recording demonstration payments; there is no payment gateway or actual payment processing.
- Demonstration records must remain fictional. Do not use this system for real school data.

## Hosted development database

- Hosted development migration history is applied through source migration 0026 (`validate_student_fee_invoice_scope`). Migration 0026 is applied to the hosted **development** Supabase project only; it has not been applied to a production project.
- The pre-application read-only preflight for migration 0026 found one existing invoice and zero missing-student, student-scope, missing-fee-schedule or fee-schedule-scope mismatches. The migration was subsequently applied to hosted development; verification confirmed the function and trigger exist and the existing invoice remains present.
- 30/30 public tables have RLS enabled. All 10 `control` tables have RLS enabled; no direct SELECT grant to `anon` or `authenticated` was found on those control tables.
- Current public catalogue: 33 SECURITY DEFINER functions; all 33 have fixed `search_path` and `row_security=off`; one is executable by `anon`, 27 by `authenticated`.
- Security advisor checks report zero critical findings. Warnings remain for the intentional anonymous enrolment entry point, authenticated-executable SECURITY DEFINER functions and disabled leaked-password protection. Eleven informational RLS-without-policy notices concern ten control tables and `public.demo_enrollment_intents`; RLS remains deny-by-default. See [security review](./AUTH-ROLE-SECURITY-REVIEW.md).
- Current health check completed with no findings. These development checks are not production certification or proof of hosted Auth/JWT tenant isolation.

## Auth, role and abuse controls

- `request_demo_enrollment` is the one anonymous-executable SECURITY DEFINER entry point, required for code-gated prospect enrolment before sign-in. It validates inputs and hashes, locks package/workspace rows, checks lifecycle and activation limits, and limits pending requests to three per normalized email/package within 15 minutes. No IP-level rate limiting has been verified.
- Completion requires an authenticated, email-verified identity and a one-time intent expiring after 15 minutes.
- Package role is database-bound; client-supplied role cannot elevate access.
- Review the 27 authenticated-executable SECURITY DEFINER functions individually; do not blanket-revoke functions used by RLS or authenticated workflows.
- Leaked-password protection is disabled. Any paid plan change requires account-owner approval.
- No custom Vercel firewall/IP-rate-limit configuration has been verified.

## Hosted Auth and tenant-isolation QA


For the no-cost repository-first approach and an explicit mapping of all 36 cases to existing CI evidence and remaining hosted-only gaps, see [Free-First QA Coverage and Execution Plan](./FREE-FIRST-QA-COVERAGE.md).

The [36-case hosted Auth/JWT matrix](./HOSTED-AUTH-TEST-MATRIX.md) is prepared but **not executed**. No separate staging project or development branch is currently listed. Controlled test inboxes and isolated fictional identities are not available. The [staging execution plan](./STAGING-AUTH-EXECUTION-PLAN.md) defines prerequisites and sequence. Do not use the existing Christian Fellowship prospect workspace or saved package for QA.

Main CI run #338 covers application verification and isolated PostgreSQL tests; it does not establish hosted Auth email delivery, real callback behaviour or hosted JWT tenant isolation.

## Environment and release blockers

| Area | Current state | Required before release |
|---|---|---|
| Staging database | Not created; no Supabase branch listed | Owner approval for organisation, region and cost |
| Production database | No separate production project | Account-owner approval and separate project |
| Production environment variables | None configured | Configure only against approved production project |
| Auth/email | Hosted Auth/JWT/browser flow not fully tested | Verify email, callbacks, sign-in, recovery and refresh |
| Owner bootstrap | Production owner not provisioned | Secure verified owner bootstrap and recovery |
| Backups | No production restore rehearsal | Confirm retention and test restoration |
| Abuse controls | Per-email/package limit; no IP control verified | Validate trusted edge/provider controls |
| Hosting plan | Vercel team on Hobby | Account-owner approval before commercial use |
| Domain | No custom domain connected | Defer until approved |
| Public access | SSO enabled for all targets | Keep enabled until gates pass and release is approved |
| Hosted migration 0026 | Applied to hosted development only | Production migration requires a separate project, approval, backup/rollback plan and controlled execution |

A public release requires isolated staging Auth/JWT and browser negative tests, production DB and environment isolation, verified Auth/email and owner bootstrap, tenant/role/expiry/revocation/session checks, reviewed security warnings and abuse controls, backup/restore and monitoring, and explicit approvals for paid services and public release.

## Approval boundary

This checkpoint does not authorise purchases, plan upgrades, billing changes, domain purchases, staging/production project creation, hosted migration execution, disabling SSO or public release. Keep the existing development project and protected deployment intact.


## Post-merge verification addendum — 2027-01-01

- School PR #14 is merged to `main` at `9300f10e94b5c4b4b1e5c2099e740388fdddc22c`; main-branch Application CI run #338 passed.
- Vercel deployment `dpl_6ToJM1Rp4tBgfxYEW6LP8XJf2B2V` is READY, targets `production`, and was built from that exact main commit. Project `live` remains `false`; SSO protection remains enabled for all deployment targets. A READY deployment is not proof of public availability or release approval.
- Hosted development migration 0026 is applied and its function/trigger presence was verified. There is still no separate production Supabase project or production environment configuration.
- PR #12 and #13 readiness notes are merged, and PR #14 updates visitor-facing concept wording only. None of these merges authorises public release or real school data.
