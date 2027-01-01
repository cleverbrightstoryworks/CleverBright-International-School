# CleverBright International School — Current Implementation Status

**Checkpoint:** 2026-12-31  
**Verified main commit:** `0100ad21c35b68eaee481c5e498ee84adeae163a`

This describes verified `main`. Changes in open PRs are not treated as merged or deployed functionality.

## Repository and deployment
- PR #1, #3, #4 and #5 are merged into `main`.
- PR #6 is merged into `main` as `0100ad21c35b68eaee481c5e498ee84adeae163a`; PR-head CI run #279 passed application verification and authenticated tenant/campus/division RLS tests.
- PR #7 remains open and unmerged. Its original head passed CI run #297, including finance/staff/academic RLS, invoice INSERT/UPDATE scope boundaries and SECURITY DEFINER owner-boundary tests. The branch has now been rebased onto the current `main`; fresh CI is pending.
- The root static school website is preserved. The Next.js app is under `application/`.
- Vercel is marked READY, but SSO protects all deployment targets. No public release is authorised.

## Implemented prospect-demo workflows
- Owner Control Centre with server-side owner verification, prospect records and access-package management.
- Code-gated, email-verified enrolment and isolated demo workspaces.
- Role-bound packages, campus/division scope, expiry, renewal and revocation.
- Admissions enquiry creation and status updates.
- Student record creation and enrolment-status updates.
- Academic years, terms, classes, subjects, class-subject assignments, timetables and teacher assignments.
- Fee schedules, invoices, manually recorded payments and balances. No payment gateway.
- Staff directory creation and status updates. Portal-account linking and invitations are not included.

The authenticated `/portal` institution page remains a membership/workspace shell. School overview and Communications are informational previews. Attendance, assessments/results, parent/guardian experiences, delivered messaging and full reporting are incomplete.

## Hosted development database
- Migration history recorded through source migration 0025 (`scope_subject_permissions`). Migration 0026 in open PR #7 is not applied.
- 30/30 public tables have RLS enabled.
- All 10 `control` tables have RLS enabled; read-only privilege review found no direct SELECT access for `anon` or `authenticated`.
- 33 public SECURITY DEFINER functions; all have fixed `search_path`. One is executable by `anon`, 27 by `authenticated`.
- Security checks report zero critical findings; leaked-password protection remains disabled. Eleven informational RLS-without-policy notices are deny-by-default tables. See [security review](./AUTH-ROLE-SECURITY-REVIEW.md).
- Current health check completed with no findings. Zero critical findings is not security certification.

## QA status
- CI run #279 (PR #6) and #297 (PR #7) passed on their respective PR heads. PR #6 and PR #7 remain open and unmerged. PR #8 documentation branch run #301 passed on the previous head; the current rebased documentation head needs fresh CI. PR #8 remains open and unmerged.
- The 36-case hosted Auth/JWT matrix has not been executed. A separate staging project, controlled inboxes and isolated identities are not available.
- No hosted Auth email/callback/browser test result is claimed.
- Do not test against or modify the existing Christian Fellowship prospect workspace/package.

## Remaining work
1. Obtain approval for isolated staging and controlled test identities/inboxes; execute the hosted Auth/JWT matrix.
2. Complete browser-level owner and implemented-module workflows with disposable fictional data.
3. Review the anonymous enrolment endpoint, authenticated SECURITY DEFINER functions, leaked-password protection and trusted edge abuse controls.
4. Resolve remaining product-scope gaps and label preview-only areas accurately.
5. Create a production Supabase project only after account-owner approval of costs.
6. Verify production environment variables, site origin, Auth redirects, email delivery, owner bootstrap, backups and restore.
7. Confirm commercial hosting and domain arrangements with the account owner.
8. Obtain explicit approval before removing SSO protection or publishing.

## Operating safeguards
- Never import real children's, family, staff or financial records into prospect demonstrations.
- Never expose or change the saved Christian Fellowship access package.
- Keep preview, staging, development and production data separate.
- No purchases, billing changes, paid infrastructure, SSO removal or public release without required approval.
