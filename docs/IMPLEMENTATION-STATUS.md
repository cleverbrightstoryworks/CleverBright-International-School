# CleverBright International School — Current Implementation Status

**Checkpoint:** 2027-01-01  
**Verified main commit:** `a10d08bd253cad5df2ff1422b98a3b299d589f51`

This describes the merged repository state and the separately verified hosted development environment. A merged repository migration is not assumed to be applied to the hosted database.

## Repository and deployment

- School PRs #1, #3, #4, #5, #6, #7, #8, #9, #10 and #11 are merged into `main`.
- PR #7 adds invoice/student/fee-schedule scope enforcement and finance, staff, academic and SECURITY DEFINER regression coverage.
- PR #8 adds the hosted Auth/JWT staging execution plan and security review documentation.
- PR #9 corrects owner guidance for demo-package renewal, expiry and revocation.
- PR #10 documents workspace workflow authorization boundaries.
- PR #11 adds strict calendar-date validation for student enrolment, with automated regression tests.
- Latest main-branch CI run #325 passed both application verification and database regression jobs.
- The root static school website is preserved. The Next.js app is under `application/`.
- Vercel has a READY production-target deployment, but SSO protection applies to all deployments and the project is not marked live. This is not a public release.

## Implemented prospect-demo workflows

- Owner Control Centre with server-side owner verification, prospect records and access-package management.
- Code-gated, email-verified enrolment and isolated demo workspaces.
- Role-bound packages, campus/division scope, expiry, renewal and revocation.
- Admissions enquiry creation and status updates.
- Student record creation and enrolment-status updates, including real calendar-date validation.
- Academic years, terms, classes, subjects, class-subject assignments, timetables and teacher assignments.
- Fee schedules, invoices, manually recorded payments and balances. No payment gateway.
- Staff directory creation and status updates. Portal-account linking and invitations are not included.

The authenticated `/portal` institution page remains a membership/workspace shell. School overview and Communications are informational previews. Attendance, assessments/results, parent/guardian experiences, delivered messaging and full reporting are incomplete.

## Hosted development database

- Hosted migration history remains through source migration 0025 (`scope_subject_permissions`). Migration 0026 is merged in GitHub but has **not** been applied to hosted Supabase.
- A read-only preflight for migration 0026 found one existing invoice and zero missing-student, student-scope, missing-fee-schedule or fee-schedule-scope mismatches.
- 30/30 public tables have RLS enabled.
- All 10 `control` tables have RLS enabled; read-only privilege review found no direct SELECT grant to `anon` or `authenticated`.
- The public catalogue contains 33 SECURITY DEFINER functions; all 33 have a fixed `search_path` and `row_security=off`.
- One function is executable by `anon`; 27 are executable by `authenticated`. These grants require function-by-function review, not blanket revocation.
- Current security advisor checks report zero critical findings, 11 informational RLS-without-policy notices, one anonymous-executable SECURITY DEFINER warning, 27 authenticated-executable SECURITY DEFINER warnings, and leaked-password protection disabled.
- Ten RLS-without-policy notices concern the `control` schema; the eleventh concerns `public.demo_enrollment_intents`. The tables remain deny-by-default, and the control tables have no direct client SELECT grants.
- No staging branches are currently listed for this project. No hosted schema or data was changed during this checkpoint.

## QA status


For the no-cost repository-first approach and an explicit mapping of all 36 cases to existing CI evidence and remaining hosted-only gaps, see [Free-First QA Coverage and Execution Plan](./FREE-FIRST-QA-COVERAGE.md).

- Latest main CI run #325 passed the application job (date tests, type-check, lint and build) and the database job (migrations, demo lifecycle, profile privacy, tenant scope, finance/staff/academic RLS, invoice INSERT/UPDATE scope and SECURITY DEFINER owner-boundary tests).
- The 36-case hosted Auth/JWT matrix has **not** been executed. A separate staging project, controlled inboxes and isolated identities are not available.
- No hosted Auth email/callback/browser test result is claimed.
- The existing Christian Fellowship prospect workspace/package was not used as a test fixture and must remain untouched.

## Remaining work

1. Obtain account-owner approval for an isolated staging environment, controlled test inboxes/identities and any associated costs; then execute the 36-case Auth/JWT matrix.
2. Obtain explicit approval before applying migration 0026 to hosted Supabase. The read-only preflight is clean, but it is not a substitute for a migration backup/rollback plan and approved execution.
3. Complete browser-level owner and implemented-module workflows with disposable fictional data.
4. Review the anonymous enrolment endpoint, authenticated SECURITY DEFINER functions, leaked-password protection and trusted edge abuse controls.
5. Resolve remaining product-scope gaps and label preview-only areas accurately.
6. Create a production Supabase project only after account-owner approval of costs and configuration.
7. Verify production environment variables, site origin, Auth redirects, email delivery, owner bootstrap, backups and restore.
8. Obtain explicit approval before removing SSO protection or publishing.

## Operating safeguards

- Never import real children's, family, staff or financial records into prospect demonstrations.
- Never expose or change the saved Christian Fellowship access package.
- Keep preview, staging, development and production data separate.
- No purchases, billing changes, paid infrastructure, SSO removal, hosted migrations or public release without the required approval.
