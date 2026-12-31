# CleverBright International School — Current Implementation Status

**Checkpoint:** 2026-12-31  
**Default branch:** `main`  
**Verified main commit:** `d7c8d77c0267c8519d4e25b35ebee3073ed0d97f`

This document supersedes the earlier implementation notes below the historical checkpoint. Git history retains previous project records; this file describes the current verified state.

## Repository and deployment

- PR #1 and PR #3 are merged into `main`.
- CI run #273 passed both jobs on the PR #3 head: application type-check, lint and production build; ordered migrations and isolated PostgreSQL integration tests.
- Vercel has a deployment marked `READY` for the current `main` commit.
- Vercel Authentication (SSO) protection applies to **all** deployment targets. No public release has been authorised.
- The root static school website is preserved. The Next.js app is under `application/`.

## Implemented prospect-demo workflows

- Owner Control Centre with server-side owner verification, prospect records and access-package management.
- Code-gated, email-verified prospect enrolment and isolated demo workspaces.
- Role-bound access packages, campus/division scope, expiry, renewal and revocation controls.
- Admissions enquiry creation and status updates.
- Student record creation and enrolment-status updates.
- Academic years, terms, classes, subjects, class-subject assignments, timetables and teacher assignments.
- Fee schedules, student invoices, manually recorded payments and balances. No payment gateway is connected.
- Staff directory creation and status updates. Portal-account linking and invitation management are not included.

The separate authenticated `/portal` institution page remains a membership/workspace landing shell. In the prospect workspace, School overview and Communications are informational previews. Attendance, assessments/results, parent/guardian experiences, delivered messaging and full reporting are not complete.

## Hosted development database verification

- Supabase development project is active.
- Hosted migration history is recorded through migration 0025, `scope_subject_permissions`.
- 30 of 30 public tables have row-level security enabled.
- All 10 `control` schema tables have RLS enabled; a read-only privilege check found no direct SELECT access for `anon` or `authenticated` on those tables.
- The current catalogue check found 33 public SECURITY DEFINER functions; all 33 have a fixed `search_path`.
- Supabase security advisor: zero critical findings. Warnings include one anonymous-executable SECURITY DEFINER enrolment entry point, 27 authenticated-executable SECURITY DEFINER functions, and disabled leaked-password protection. These warnings require continued review and negative testing; zero critical findings is not a security certification.
- The current health check returned no warning findings.

## QA status

See [QA-CHECKPOINT-2026-12-31.md](./QA-CHECKPOINT-2026-12-31.md). Source review and read-only hosted database checks have been completed. The 36-case hosted Auth/JWT test matrix has **not** been executed. No separate staging project with controlled test identities and inboxes is available. Do not test against or modify the existing Christian Fellowship prospect workspace/package.

## Remaining work and release gates

1. Obtain approval for an isolated staging environment and controlled test identities/inboxes; execute the hosted Auth/JWT and tenant-isolation matrix.
2. Complete browser-level workflows for owner controls and each implemented prospect module using disposable fictional data.
3. Resolve the remaining application-scope gaps and accurately label preview-only areas.
4. Review the anonymous enrolment endpoint, authenticated SECURITY DEFINER functions, leaked-password protection and trusted edge abuse controls.
5. Create a separate production Supabase project only after account-owner approval of any costs.
6. Configure and verify production environment variables, site origin, Auth redirects, email delivery, owner bootstrap, backups and restore.
7. Confirm an appropriate commercial hosting plan and domain with the account owner.
8. Obtain explicit approval before removing SSO protection or making a public release.

## Operating safeguards

- Never import real children's, family, staff or financial records into prospect demonstrations.
- Never expose or change the saved Christian Fellowship demo access package.
- Keep preview and development data separate from production.
- Do not make purchases, billing changes, create paid infrastructure, disable SSO or publicly release without the required explicit approval.
