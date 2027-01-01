# Free-First QA Coverage and Execution Plan

**Prepared:** 2027-01-01  
**Scope:** Repository CI and controlled, no-cost verification preparation  
**Decision:** Maximise disposable CI coverage before requesting any paid or separately provisioned staging environment.

## 1. Operating decision

Do not create a Supabase staging project, paid development branch, extra inbox subscription, production project, or other billable resource as the next step. Use the existing GitHub Actions workflow and its disposable PostgreSQL 15 service first.

The CI database is recreated for each run. Migrations and synthetic fixtures are applied there, and test transactions roll back. This is the safe place to expand SQL/RLS/trigger regression coverage without changing the hosted development database or existing prospect demonstrations.

The hosted development project is not a staging substitute. Until a genuinely isolated hosted environment exists, keep hosted checks read-only and label hosted Auth/browser cases as unexecuted.

## 2. Existing free CI coverage

The current `.github/workflows/application-ci.yml` workflow runs two jobs:

### Application verification
- Node.js 24 dependency installation.
- Student enrolment calendar-date regression tests.
- TypeScript type-check.
- ESLint.
- Next.js production build.

### Disposable database verification
- Starts a fresh PostgreSQL 15 service for the workflow run.
- Creates a minimal Supabase Auth compatibility schema and synthetic roles.
- Applies every migration in `application/supabase/migrations/`, including repository migration 0026.
- Runs the demo access lifecycle suite.
- Runs profile-directory privacy tests.
- Runs authenticated tenant/campus/division RLS tests.
- Runs finance, staff, academic RLS and invoice INSERT/UPDATE scope tests.
- Runs SECURITY DEFINER grant and owner-boundary tests.

The CI database is not the hosted Supabase project. Passing this workflow proves the tested application and SQL behaviour against the disposable test environment; it does not prove hosted email delivery, real GoTrue callbacks, deployed browser behaviour, or hosted JWT configuration.

## 3. Mapping the 36 hosted cases to free CI

| Matrix cases | Free CI evidence | Remaining limitation |
|---|---|---|
| AUTH-01–AUTH-07 | No equivalent hosted Auth service in CI | Email verification, callback origin, real sign-in, refresh, sign-out and recovery remain hosted-only |
| OWNER-01 | Owner RPC and privilege checks in demo lifecycle / SECURITY DEFINER tests | Does not exercise the deployed `/control` browser route |
| OWNER-02–OWNER-03 | Non-owner rejection and anonymous privilege checks in SECURITY DEFINER tests | Hosted JWT and HTTP/PostgREST behaviour remain unverified |
| ROLE-01–ROLE-03 | Package lifecycle, role-bound enrolment and renewal logic in demo lifecycle tests | Real hosted Auth identity and browser redemption flow remain unverified |
| ROLE-04–ROLE-05 | Scope helper and inactive/foreign-scope negative tests in disposable database suite | Hosted JWT claims and deployed membership flows remain unverified |
| TENANT-01–TENANT-06 | Authenticated RLS tests across institution, campus and division scopes; finance/staff/academic tests add scoped records | Must still confirm the same denial through hosted PostgREST with separate hosted identities |
| TENANT-07–TENANT-09 | Profile privacy suite checks restricted columns, direct role-table denial, self-only profile/role RPCs and anonymous denial | Hosted API response shape and two real hosted identities remain unverified |
| FIN-01–FIN-02 | Finance/staff/academic suite checks scoped accountant reads/writes and invoice scope triggers | No live payment gateway is present or claimed; hosted browser flow remains unverified |
| PKG-01–PKG-05 | Demo lifecycle suite checks package access, expiry, revocation, activation limits and related state transitions | Hosted Auth identity and actual deployed session behaviour remain unverified |
| SESSION-01–SESSION-02 | Demo lifecycle suite checks participant-bound session operations and expiry/revocation telemetry | Hosted JWT/browser session lifecycle remains unverified |
| ABUSE-01–ABUSE-02 | Database lifecycle tests cover per-email/package request limits and package activation constraints | CI does not prove trusted edge/IP controls or a realistic distributed concurrency profile |
| ABUSE-03 | No trusted edge/WAF/IP-control test in current CI | Requires provider configuration evidence and controlled network testing; do not infer IP throttling |

This mapping is deliberately conservative. A database test is not described as a hosted Auth test merely because both use JWT-shaped claims.

## 4. Safe zero-cost sequence

1. **Run repository CI on every proposed change.** Keep the full migration and regression suite mandatory for pull requests and main pushes.
2. **Extend disposable SQL tests first.** Add focused positive and negative cases for each newly introduced database invariant. Use synthetic identities and rollback transactions.
3. **Add application-level tests without external services.** Test callback URL validation, route guards, role mapping and form/server-action validation with mocked boundaries where practical.
4. **Review source and hosted metadata read-only.** Do not create test users, alter Auth settings, change hosted schema, or write to existing demo data as a shortcut.
5. **Keep the 36-case matrix open.** Mark a case CI-covered, partially covered, hosted-only, or not yet tested. Never mark hosted-only cases as passed based on local SQL simulations.
6. **Revisit hosted staging only if still necessary.** First confirm whether the remaining hosted-only cases can be run in an owner-approved, isolated free configuration. If no safe free configuration exists, present the exact prerequisites and quoted cost before any resource is created.

## 5. Hosted development safeguards

Until a separately approved test environment is available:
- Keep hosted Supabase checks read-only.
- Do not create Auth users or test inboxes in the shared development project.
- Do not use the existing Christian Fellowship prospect workspace, package, saved access code or participant state.
- Do not apply migration 0026 to hosted Supabase without explicit approval and a backup/rollback plan.
- Keep Vercel SSO protection enabled.
- Do not copy real student, parent, staff or finance data into test fixtures.
- Never put passwords, access codes, tokens, cookies or API secrets in CI logs or test evidence.

## 6. Current evidence and release meaning

The latest PR #12 CI run #328 passed both the application verification and disposable database jobs. The database job applied all repository migrations and completed all five SQL regression suites. This is useful free CI evidence, not hosted Auth certification.

The 36-case hosted Auth/JWT matrix remains unexecuted. Public release and real school data remain blocked until the hosted identity, browser, tenant-isolation, recovery, abuse-control, backup/restore and production-environment gates are independently verified and explicitly approved.
