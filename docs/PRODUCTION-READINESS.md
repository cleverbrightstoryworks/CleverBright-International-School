# CleverBright International School — Production Readiness

**Checkpoint:** 2026-12-31  
**Decision:** Preparation only. Not approved for public release or real school data.

## 1. Verified deployment and CI

- Repository: `cleverbrightstoryworks/CleverBright-International-School`.
- Default branch commit: `d7c8d77c0267c8519d4e25b35ebee3073ed0d97f`.
- CI run #273 passed both `verify` (TypeScript, lint and Next.js production build) and `database` (ordered migrations and isolated PostgreSQL integration tests) on the PR #3 head. The application source in that run is the source merged to `main`.
- Vercel deployment for the current `main` commit is marked `READY`.
- Vercel Authentication (SSO) protection is enabled for **all** deployment targets. The READY deployment is protected and is not a public release.
- The project is still using the development Supabase project for preview configuration. No separate production Supabase project or production environment variables exist.

## 2. Implemented product scope

The prospect demonstration contains working database-backed workflows for admissions enquiries, student records, academic years/terms/classes/subjects/class-subject assignments/timetables/teacher assignments, fee schedules/invoices/manual payment records, and staff directory records/status.

Important limits:
- The authenticated `/portal` institution landing page is a membership/workspace shell, not the complete operational school portal.
- School overview and Communications in the prospect workspace are informational previews.
- Attendance, assessments/results, parent/guardian portals, delivered messaging, full reporting and staff account invitations are not complete.
- Finance supports manually recording demonstration payments; there is no payment gateway or actual payment processing.
- All demonstration records must remain fictional. Do not use this system for real student or school finance data.

## 3. Hosted development database

- Supabase development project is active.
- Migration history is recorded through migration 0025 (`scope_subject_permissions`). All source migrations 0001–0025 are applied to this development project.
- 30/30 public tables have RLS enabled.
- All 10 tables in the `control` schema have RLS enabled. A read-only privilege check found no direct SELECT grant for `anon` or `authenticated` on those tables.
- Current catalogue query: 33 public SECURITY DEFINER functions; 0 without a fixed `search_path`; 1 executable by `anon`; 27 executable by `authenticated`.
- Current Supabase security advisor: zero critical findings. Warnings remain for the intentional anonymous enrolment entry point, authenticated-executable SECURITY DEFINER functions and disabled leaked-password protection. The current health check returned no warning findings.
- These are development-project checks, not production certification or proof of hosted Auth/JWT tenant isolation.

## 4. Security and abuse-control notes

- `request_demo_enrollment` is the one anonymous-executable SECURITY DEFINER entry point. It is required for code-gated prospect enrolment before sign-in. Its database logic validates inputs and hashes, locks package/workspace rows, checks active windows and activation limits, and applies a per-normalized-email/package pending-request limit. No IP-level rate limiting has been verified.
- The 27 authenticated-executable SECURITY DEFINER functions include identity, role/scope, session and owner-management functions. Their execution grants must be assessed function by function; do not blanket-revoke helpers used by RLS or authenticated workflows.
- All 33 SECURITY DEFINER functions in the current public catalogue have a fixed `search_path`. Continue manual review and negative tests for non-owner, cross-workspace, campus/division and expired/revoked access.
- Leaked-password protection is disabled. Confirm plan eligibility and obtain account-owner approval before any paid plan change.
- The project has no verified custom Vercel firewall/IP-rate-limit configuration. Treat trusted edge/provider abuse controls as a launch dependency.
- Repeat the security review after production migrations are applied.

## 5. Hosted Auth and tenant-isolation QA

The [36-case hosted Auth/JWT matrix](./HOSTED-AUTH-TEST-MATRIX.md) is a prepared plan, **not an executed test report**. It covers email verification/callbacks, owner boundaries, role binding, workspace/institution/campus/division isolation, profile/role privacy, finance permissions, package expiry/revocation, session ownership and abuse controls.

The matrix has not been executed because there is no separate staging project with controlled test inboxes and isolated fictional identities. Do not use the existing Christian Fellowship prospect workspace or its saved package for QA. A separate staging environment must be approved and prepared before these tests are run.

## 6. Environment and operational blockers

| Area | Current state | Required before release |
|---|---|---|
| Production database | No separate production Supabase project | Account-owner approval and separate project |
| Production environment variables | None configured | Configure only against the approved production project |
| Preview configuration | Development Supabase URL/public key; `NEXT_PUBLIC_SITE_URL` not configured | Set preview origin and Auth redirect allowlist |
| Auth and email | Hosted Auth/JWT/browser flow not fully tested | Verify email delivery, confirmation, callback, sign-in, recovery and session refresh |
| Owner bootstrap | Production owner not provisioned | Secure, verified owner bootstrap and recovery |
| Backups | No production restore rehearsal | Confirm retention and test restoration |
| Abuse controls | Per-email/package enrolment throttling; no IP control verified | Validate trusted edge/provider-level controls |
| Hosting plan | Vercel team is on Hobby | Account owner to approve an appropriate commercial plan before commercial use |
| Domain | No custom domain connected | Defer until approved |
| Public access | SSO protection enabled for all targets | Keep enabled until all gates pass and explicit release approval is given |

## 7. Release gates

A public release requires all of the following:
- Separate production database, ordered migrations and verified schema/grants/RLS.
- Production/preview environment isolation and exact Auth redirect configuration.
- Verified email delivery, owner bootstrap and account recovery.
- Hosted Auth/JWT and negative tenant-isolation tests passing.
- All owner, role, workspace, institution, campus/division, expiry, revocation and session-ownership checks passing.
- Remaining security warnings reviewed and documented; abuse controls validated.
- Backup/restore, monitoring, incident response and data-handling procedures documented.
- Account-owner approval for any paid hosting, database or domain changes.
- Explicit product-owner approval to remove deployment protection and publish.

## 8. Approval boundary

This checkpoint does not authorise purchases, plan upgrades, billing changes, domain purchases, production project creation, disabling SSO or public release. Keep the existing development project and protected deployment intact while documentation, source QA and test preparation continue.
