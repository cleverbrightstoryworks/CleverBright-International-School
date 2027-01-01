# CleverBright International School — Production Readiness

**Checkpoint:** 2027-01-01  
**Verified main commit:** `0100ad21c35b68eaee481c5e498ee84adeae163a`  
**Decision:** Preparation only. Not approved for public release or real school data.

## Repository, CI and deployment
- PR #1, #3, #4 and #5 are merged into `main`.
- PR #6 (main-branch CI trigger and authenticated tenant RLS tests) is merged into `main` as `0100ad21c35b68eaee481c5e498ee84adeae163a`; PR CI run #279 passed.
- PR #7 (invoice scope integrity and finance/staff/academic RLS tests) remains open and unmerged. Its latest head `33a2146ac9a93a846a02d24996ac21d7bfc37bdc` passed CI run #310, including invoice INSERT/UPDATE scope assertions and SECURITY DEFINER owner-boundary tests.
- PR #8's latest documentation head `d8796f0bf40b3f33ee630bfe8f9ac4228d37569e` passed CI run #312; the PR remains open and unmerged.
- PR #6 is now part of `main`. PR #7 remains a proposal, not part of `main` or the hosted development database.
- Vercel deployment is marked READY, but SSO protects all deployment targets. READY is not a public release.
- Preview configuration uses the development Supabase project. No separate production Supabase project or production environment variables exist.

## Implemented product scope
The private prospect demonstration contains database-backed workflows for admissions enquiries, student records, academic years/terms/classes/subjects/class-subject assignments/timetables/teacher assignments, fee schedules/invoices/manual payment records, and staff directory records/status.

Limits:
- The authenticated `/portal` institution landing page is a membership/workspace shell, not the complete operational school portal.
- School overview and Communications in the prospect workspace are informational previews.
- Attendance, assessments/results, parent/guardian portals, delivered messaging, full reporting and staff account invitations are not complete.
- Finance supports manually recording demonstration payments; there is no payment gateway or actual payment processing.
- Demonstration records must remain fictional. Do not use this system for real school data.

## Hosted development database
- Hosted migration history is recorded through source migration 0025 (`scope_subject_permissions`). Migration 0026 from PR #7 is not applied.
- 30/30 public tables have RLS enabled. All 10 `control` tables have RLS enabled; the read-only privilege review found no direct SELECT grant for `anon` or `authenticated` on those tables.
- Current public catalogue: 33 SECURITY DEFINER functions; all 33 have fixed `search_path`; one is executable by `anon`, 27 by `authenticated`.
- Security checks report zero critical findings. Warnings remain for the intentional anonymous enrolment entry point, authenticated-executable SECURITY DEFINER functions and disabled leaked-password protection. Eleven informational RLS-without-policy notices are deny-by-default tables. See [security review](./AUTH-ROLE-SECURITY-REVIEW.md).
- Current health check completed with no findings. These development checks are not production certification or proof of hosted Auth/JWT tenant isolation.

## Auth, role and abuse controls
- `request_demo_enrollment` is the one anonymous-executable SECURITY DEFINER entry point, required for code-gated prospect enrolment before sign-in. It validates inputs and hashes, locks package/workspace rows, checks lifecycle and activation limits, and limits pending requests to three per normalized email/package within 15 minutes. No IP-level rate limiting has been verified.
- Completion requires an authenticated, email-verified identity and a one-time intent expiring after 15 minutes.
- Package role is database-bound; client-supplied role cannot elevate access.
- Review the 27 authenticated-executable SECURITY DEFINER functions individually; do not blanket-revoke helpers used by RLS or authenticated workflows.
- Leaked-password protection is disabled. Any paid plan change requires account-owner approval.
- No custom Vercel firewall/IP-rate-limit configuration has been verified.

## Hosted Auth and tenant-isolation QA
The [36-case hosted Auth/JWT matrix](./HOSTED-AUTH-TEST-MATRIX.md) is prepared but **not executed**. A separate staging project, controlled test inboxes and isolated fictional identities are not yet available. The [staging execution plan](./STAGING-AUTH-EXECUTION-PLAN.md) defines prerequisites and sequence. Do not use the existing Christian Fellowship prospect workspace or saved package for QA.

CI runs #279, #310 and #312 cover application verification and isolated PostgreSQL tests; they do not establish hosted Auth email delivery, real callback behaviour or hosted JWT tenant isolation.

## Environment and release blockers
| Area | Current state | Required before release |
|---|---|---|
| Staging database | Not created | Owner approval for organisation, region and cost |
| Production database | No separate production project | Account-owner approval and separate project |
| Production environment variables | None configured | Configure only against approved production project |
| Auth/email | Hosted Auth/JWT/browser flow not fully tested | Verify email, callbacks, sign-in, recovery and refresh |
| Owner bootstrap | Production owner not provisioned | Secure verified owner bootstrap and recovery |
| Backups | No production restore rehearsal | Confirm retention and test restoration |
| Abuse controls | Per-email/package limit; no IP control verified | Validate trusted edge/provider controls |
| Hosting plan | Vercel team on Hobby | Account-owner approval before commercial use |
| Domain | No custom domain connected | Defer until approved |
| Public access | SSO enabled for all targets | Keep enabled until gates pass and release is approved |

A public release requires isolated staging Auth/JWT and browser negative tests, production DB and environment isolation, verified Auth/email and owner bootstrap, tenant/role/expiry/revocation/session checks, reviewed security warnings and abuse controls, backup/restore and monitoring, and explicit approvals for paid services and public release.

## Approval boundary
This checkpoint does not authorise purchases, plan upgrades, billing changes, domain purchases, staging/production project creation, disabling SSO or public release. Keep the existing development project and protected deployment intact.
