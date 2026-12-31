# CleverBright International School — Production Readiness

**Checkpoint date:** 2026-12-31  
**Status:** Preparation only. The application is not approved for public release or real school data.

## 1. Verified deployment baseline

- GitHub repository: `cleverbrightstoryworks/CleverBright-International-School`.
- Application root: `application/`; framework: Next.js 16.
- Vercel project: `cleverbright-school-platform`, correctly linked to this repository.
- Control Centre remains separate: `clever-bright-control-centre` → `CleverBright-Control-Centre`.
- Preview deployment on `build/nextjs-foundation` is READY. SSO protection remains enabled.
- The preview deployment currently uses the development Supabase project. It must not be used with real school records.
- The development Supabase project is active and its hosted migration history is verified through migration 0025. Migration 0025 was applied to hosted development after CI run #272 passed.
- Source-controlled SQL migrations are numbered 0001–0025 on the readiness branch. Migrations 0021–0025 are applied to the hosted development database and recorded in its migration history. Migration 0025 passed CI run #272 (both application verification and isolated database integration tests) before being applied. Hosted inspection confirms the division-scope helper has fixed `search_path`/`row_security=off`, denies anonymous execution, allows authenticated execution for RLS use, and the four `subjects` policies distinguish global and division-scoped permissions. Division-scoped demo packages can read shared subject rows, while shared rows remain read-only to those packages; campus-scoped demo packages do not gain subject-catalogue access through the division helper. Full hosted Auth/JWT behavioural testing remains outstanding.

## 2. Latest automated verification

- GitHub Actions Application CI run **259** completed successfully through migration 0024. CI run **265** exposed a migration 0025 dollar-quote delimiter error, corrected in commit `3789e2dd4e5a3964bbeca56943cd628e018c063f`. CI run **267** exposed a division-scoped shared-subject access assertion; commits `c98bb404018dab8d13161dd694d11bcd8eab5d18` and `1fd9a408f79128abd9de71dc9e52420dec275242` corrected the helper and RLS write rules. A follow-up test setup issue was corrected in commits `2767a0198671a8113b13829c9554ee7e295ba63a` and `cc4b5e0055d9a01ca11e115a25135af3a4a999ef`. CI run **272** passed both `verify` and `database` jobs on `cc4b5e0055d9a01ca11e115a25135af3a4a999ef`. Migration 0025 was then applied to hosted development and its migration history and subject-policy definitions were inspected.
- The latest verified Vercel preview remains READY on an earlier branch commit; SSO protection remains enabled. No new preview has been deployed for the migration 0024 commit.
- CI validates repository checks and an isolated database test environment; it does not validate hosted Supabase Auth, real email delivery or production tenant isolation.

## 3. Current blockers — do not release

| Area | Current state | Required before launch |
|---|---|---|
| Production database | No separate production Supabase project exists | Create a separate production project after authorised account-owner approval |
| Vercel production variables | No production environment variables are configured | Configure only after the production project and canonical domain/origin are approved |
| Preview isolation | Preview variables point to development Supabase | Keep preview on development; never point previews at production data |
| Site origin | `NEXT_PUBLIC_SITE_URL` is documented and required by the demo email-verification flow, but is not configured in Vercel | Set the correct preview/production origin and Auth redirect allowlist |
| Auth redirects | Callback route is `/auth/callback` | Set the production Site URL and exact production callback URL; add only the required preview URLs |
| Owner bootstrap | Requires a verified Auth user and an explicit owner-registry insert | Perform once, securely, against the production project; verify recovery access |
| Hosted QA | CI covers migration application and selected SQL integration tests, not full hosted Auth/browser flows | Test actual Auth users, email delivery, JWT claims, role/scope isolation and owner controls |
| Backups and recovery | Not yet validated for a production project | Confirm plan, backup retention, restore procedure and recovery ownership |
| Public access | Vercel SSO protection is enabled | Keep protection until all launch gates pass and release is explicitly authorised |

## 4. Environment variable inventory

The current application uses the following public configuration:

- `NEXT_PUBLIC_SUPABASE_URL`: Supabase project URL.
- `NEXT_PUBLIC_SUPABASE_ANON_KEY`: public anonymous/publishable key. The browser may use this public key; never substitute a service-role or secret key.
- `NEXT_PUBLIC_SITE_URL`: canonical application origin used to construct the verified-email callback URL.

The current Vercel preview environment has the Supabase URL and public key only. `NEXT_PUBLIC_SITE_URL` is absent. The Vercel project has no production variables configured.

The current application client factories use the public Supabase URL/key. No service-role key is required by the inspected browser/server client factories. Do not add a service-role or secret key unless a separately reviewed server-only requirement is established.

## 5. Authentication and owner bootstrap

The email enrolment flow constructs:

`{NEXT_PUBLIC_SITE_URL}/auth/callback?next=/demo/complete...`

The callback exchanges the Supabase Auth code for a session and only accepts a same-origin destination at `/demo/complete`; other destinations fall back to `/demo`.

Before production use:

1. Choose and control the canonical production origin.
2. Set the Supabase Auth Site URL to that exact origin.
3. Add the exact production `/auth/callback` URL to allowed redirects.
4. Add only the required preview and local development redirect patterns.
5. Verify email delivery, confirmation, sign-in, sign-out, password recovery and session refresh.
6. Bootstrap the platform owner only after verifying the intended Auth identity. Never grant owner status through browser-controlled input.
7. Verify that a prospect or school account cannot access `/control`, owner functions or another tenant.

Supabase recommends exact redirect URLs for production rather than broad wildcards. See [Supabase redirect URL guidance](https://supabase.com/docs/guides/auth/redirect-urls).

## 6. Development database security review

The current development project’s Supabase security checks completed with **zero critical findings**. This is not a production security certification.

Current findings and authorization review:

- The latest security advisor reports **zero critical findings**, one anonymous-executable `SECURITY DEFINER` function, 24 authenticated-executable `SECURITY DEFINER` functions, and leaked-password protection disabled.
- `request_demo_enrollment` is intentionally callable by anonymous prospects so access-code-gated enrolment can begin before sign-in. Its current database controls validate hashes and input lengths/formats, lock the package and workspace rows, enforce active package/workspace windows and activation caps, and limit pending requests to three per normalized email and package in a rolling 15-minute window. **No IP-level rate limiting has been verified. The Vercel project has no custom firewall configuration; the default firewall applies. Treat custom edge/WAF rate limiting as an outstanding launch control, and validate legitimate prospect flows before enabling any mitigation.** Review edge/WAF or platform-level abuse controls before public launch; do not trust spoofable client headers as identity.
- The 24 authenticated-executable functions comprise identity-bound workspace/role/scope helpers, authenticated enrolment and session telemetry, and platform-owner package operations. Reviewed definitions use fixed `search_path` and `row_security=off`. Role/scope helpers bind checks to `auth.uid()` and active institution/participant assignments. Owner operations check an active `platform_owners` row for `auth.uid()`. The three `provision_demo_workspace` overloads delegate to the owner-checked base function. Session telemetry checks session ownership and active package/workspace validity. Continue negative tests for non-owner and cross-workspace calls; do not blanket-revoke helpers required by RLS.
- A further review of the 30 public `SECURITY DEFINER` functions confirmed fixed `search_path` and `row_security=off` settings across the catalogue. The public execution grants remain limited to the intended anonymous enrolment entry point; owner operations are guarded by the active owner registry, while session functions bind to the authenticated participant and active package/workspace. No blanket privilege changes were made.
- **Profile/role privacy mitigation applied to hosted development, not production:** Migration 0021 revokes unrestricted table-level SELECT on `user_profiles` and `role_assignments` from `authenticated`, then grants only approved directory/profile and role/scope columns. In particular, `user_profiles.auth_user_id` and `phone` are no longer directly selectable by authenticated browser users. CI run #243 passed the initial migration 0021 checks; CI run #251 passed the complete ordered migration set through 0023 and the application verification jobs. A follow-up review found that the portal previously filtered profiles directly on `auth_user_id`, which migration 0021 would break. Migration 0022 adds `get_my_institution_profiles()`, a SECURITY DEFINER RPC that returns only the authenticated caller's active profile rows, and the portal page/layout use it. A further review found that the portal's role list directly queried `role_assignments`, whose institution-wide policy could expose other members' role/scope metadata. Migration 0023 therefore revokes all direct authenticated SELECT on `role_assignments` and adds `get_my_institution_roles()`, which returns only the caller's active assignments. The portal now uses this RPC. Regression tests verify caller-only profile and role results and RPC execution grants. Migrations 0021–0023 and the updated portal passed repository CI run #251 (database migration/integration tests plus application type-check, lint and production build). All four migrations were subsequently applied to the existing hosted development Supabase project on 2026-12-31. A live privilege check confirmed authenticated users have no direct SELECT on either table, cannot read `auth_user_id`, `phone` or role metadata directly, can execute both self-scoped RPCs, and anonymous users cannot execute either RPC. Migration 0024 hardens `has_institution_scope` and `has_institution_division_role` so active campus/division records in the requested institution are required. Migration 0025 is intended to distinguish institution-global roles from division-only roles for subjects, prevent campus-scoped assignments from accessing campus-less subject records, and close a null-division bypass in demo subject-catalogue scope checks. Regression tests cover global/division/campus scope and package access to null, matching, and other divisions. CI run #265 exposed a dollar-quote delimiter error, corrected in commit `3789e2dd4e5a3964bbeca56943cd628e018c063f`. CI run #267 then applied all migrations but failed an integration assertion: division-scoped demo packages were expected to retain read access to shared (NULL-division) subject catalogue entries. Commits `c98bb404018dab8d13161dd694d11bcd8eab5d18` and `1fd9a408f79128abd9de71dc9e52420dec275242` correct that read scope while keeping shared catalogue rows read-only to division-scoped packages. CI run #272 passed both jobs. Migration 0025 was subsequently applied to hosted development. Hosted migration history includes `scope_subject_permissions`; live inspection confirmed the helper configuration/grants and all four `subjects` RLS policy expressions. This is a structural/privilege verification, not a full hosted Auth/JWT test; the 36-case hosted matrix remains outstanding. Hosted Supabase Auth/JWT behaviour still requires the planned controlled test matrix. This rollout is development-only, not production.
- **Institution-wide role helper scope:** `has_institution_role` checks active membership at institution level, not campus/division scope. Institution-wide member-read RLS policies remain in place for the approved directory surface, but authenticated table/column grants now restrict which fields are selectable. The self-scoped portal RPCs expose only the caller's own active profile and role rows. This distinction is important: RLS controls row visibility while SQL grants control column/table access. Migration 0024 now verifies active campus/division IDs in institution-scoped role helpers. Continue hosted Auth/RLS boundary tests and review any future directory requirements before using real school data.
- Leaked-password protection is disabled. Confirm plan eligibility and enable it before real accounts are invited; no plan or billing change is authorised by this checkpoint.
- A live catalog check found 40 RLS-enabled tables. Eleven have no policies: ten are in the `control` schema and one is `public.demo_enrollment_intents`. The same check confirmed no direct SELECT or INSERT privileges for `anon` or `authenticated` on those eleven tables. Keep these tables out of direct client access and continue verifying schema/API exposure.
- The latest Supabase health check completed with **zero health findings**. Do not carry forward earlier Auth/RLS policy-count or performance-warning totals; they are not present in the current health result. Re-run the advisor after future schema changes.

The security review must be repeated on the separate production project after migrations are applied. Verify RLS on every exposed table, function grants, fixed search paths, owner checks, tenant boundaries, campus/division scope and direct API access.

Relevant Supabase guidance:
- [Database security linter](https://supabase.com/docs/guides/database/database-linter)
- [Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security)
- [Password security](https://supabase.com/docs/guides/auth/password-security)

## 7. Migration and test plan

1. Create a clean, separate production Supabase project only after the authorised account owner approves any cost or billing implications.
2. Review the full ordered migration set 0001–0025 and the current development migration history before applying anything to a new environment. Migrations 0021–0024 are already recorded in the existing hosted development project; migration 0025 remains pending.
3. Apply migrations 0001–0024 to an empty production project in order only after a separately approved rollout; never copy prospect/demo records or the development database wholesale. The existing development project has migration records through 0024.
4. Confirm every migration is recorded and the expected tables, functions, grants, RLS and indexes exist.
5. Run the repository’s PostgreSQL migration/integration tests and add hosted tests for actual Supabase Auth/JWT behaviour.
6. Verify owner-only package creation, exact expiry changes, renewal and revocation; confirm expiry never affects the platform owner’s own access.
7. Verify prospect package role binding, activation caps, email verification, session expiry and cross-workspace denial.
8. Verify admissions, students, academic structure, timetable, fees and payment-ledger permissions with separate test identities.
9. Use fictional records only in prospect demonstrations. Do not import real children’s, family, staff or financial records into demos.

Supabase CLI v3 changes hosted command defaults: database commands now target the local stack unless `--remote` is specified, and hosted changes require explicit confirmation. Any future migration automation must account for this. See [Supabase CLI v3 breaking change](https://supabase.com/changelog/supabase-cli-v3).

## 8. Hosted Auth test plan

The detailed hosted Auth and tenant-isolation test matrix is maintained in [HOSTED-AUTH-TEST-MATRIX.md](./HOSTED-AUTH-TEST-MATRIX.md). It contains 36 planned cases, including campus/division boundary checks, profile/role privacy, self-scoped profile and role lookups, and global-versus-scoped helper semantics. The profile review identified direct SELECT exposure of `auth_user_id` and `phone` to authenticated institution members. Migrations 0021–0023 narrow direct access and provide self-scoped profile and role RPCs; migration 0024 validates active campus/division scope; migration 0025 narrows subject permissions to global/division-only authority and closes demo subject null-division/campus-scope bypasses. CI run #259 passed the complete ordered migration and integration test suite through 0024, and migrations 0021–0024 are applied to the hosted development project. Migration 0025's first CI attempt failed on a delimiter syntax error. The next run passed migration application but exposed a division-scoped shared-subject read assertion; the policy/helper correction is committed and a fresh CI result is pending. Live privilege and rollback-only scope checks for migrations 0021–0024 passed. Hosted Supabase Auth and tenant-isolation tests remain outstanding before real school data. It is a prepared plan, not an executed test report. Execution requires a separately approved staging project, controlled test inboxes, and isolated fictional identities. The existing development project and repository CI do not establish hosted Auth or production tenant-isolation readiness.

## 9. Release gates

A public release requires all of the following:

- Production database exists, migrations are verified, and backups/restore have been tested.
- Production and preview environment variables are isolated correctly.
- Canonical domain, Auth Site URL, exact redirect allowlist and email delivery are verified.
- Owner bootstrap and recovery are verified.
- Critical security findings are zero; remaining warnings are reviewed, documented and accepted or remediated.
- Hosted tenant/RLS/auth tests pass.
- Monitoring, incident response, data retention and school-data handling are documented.
- The authorised account owner approves any paid plan/billing changes.
- The product owner explicitly approves removing deployment protection and making the application public.

## 10. Commercial and account safeguards

This checkpoint does not authorise purchases, plan upgrades, billing changes, domain purchases, disabling SSO, production database creation or public release. Those steps require the account owner’s informed approval. Vercel currently reports the team on Hobby; commercial operation must wait until the account owner confirms an appropriate plan.

**Current decision:** keep the development project and protected preview intact. Continue code review, test coverage and documentation while production provisioning remains on hold for explicit account-owner approval.
