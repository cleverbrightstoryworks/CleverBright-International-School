# Hosted Auth and Tenant-Isolation Staging Execution Plan

**Status:** Preparation only — no staging project or test identities have been created.
**Prepared:** 2026-12-31
**Purpose:** Execute the 36-case hosted Supabase Auth/JWT matrix without touching existing prospect demonstrations or production settings.

## 1. Environment boundary

The current Supabase project is the development project. It is not an approved substitute for an isolated staging environment. A separate staging project must be created only after the account owner approves the organization, region, plan and any quoted recurring or usage cost.

Do not:
- Use the existing Christian Fellowship workspace, package, saved access code or participant state.
- Use real student, parent, staff or financial information.
- copy development or prospect credentials, sessions, tokens, or access codes into test records.
- alter the existing Vercel SSO protection, production-target deployment, billing, domains or production environment variables.
- create a staging project, paid branch, test inbox subscription or other billable resource without approval.

## 2. Required owner decisions and prerequisites

Before execution, obtain:
1. Approval for a separate staging Supabase project and its organization/region/cost.
2. Approval for a staging-only Vercel preview configuration or other isolated application origin.
3. Controlled test inboxes and a permitted email-delivery configuration.
4. Named test operators and permission to create fictional test identities.
5. An agreed retention and cleanup window for test identities, fixtures and logs.

Do not request or record passwords, access codes, session cookies, refresh tokens or API secrets in the test report.

## 3. Test identity and fixture design

Provision only after approval:
- Platform owner identity (staging-only).
- Institution A administrator and accountant.
- Institution A read-only principal.
- Institution A campus/division-scoped participant.
- Institution A ordinary participant.
- Institution A expired/revoked participant.
- Institution B administrator/participant.
- Separate controlled inboxes for identities requiring distinct verification states.

Use two fictional institutions/workspaces, at least two campuses and two divisions, and synthetic student, invoice, payment, staff and academic records. Use distinct browser profiles or isolated test clients. Never copy cookies or tokens between identities.

## 4. Execution sequence

| Phase | Test groups | Entry condition |
|---|---|---|
| A — Auth lifecycle | AUTH-01 to AUTH-07 | Staging email delivery and callback origin verified |
| B — Owner and role boundaries | OWNER-01 to OWNER-03, ROLE-01 to ROLE-05 | Owner and role fixtures provisioned |
| C — Tenant and scope isolation | TENANT-01 to TENANT-09 | Two institutions and scoped identities provisioned |
| D — Finance permissions | FIN-01 to FIN-02 | Fictional finance fixtures provisioned |
| E — Package lifecycle | PKG-01 to PKG-05 | Disposable packages with controlled caps and expiry |
| F — Session ownership | SESSION-01 to SESSION-02 | Separate participant sessions established |
| G — Abuse controls | ABUSE-01 to ABUSE-03 | Test windows, controlled package and trusted infrastructure evidence available |

Use the authoritative case descriptions and expected outcomes in [HOSTED-AUTH-TEST-MATRIX.md](./HOSTED-AUTH-TEST-MATRIX.md). Execute positive and negative cases. For every test, record case ID, environment label, identity class, UTC timestamp, correlation/request ID, expected result, observed HTTP/RPC/database outcome, pass/fail, defect reference and retest result.

## 5. Critical stop conditions

Stop the run and block release if any test indicates:
- Cross-institution, cross-workspace, cross-campus or cross-division data exposure or mutation.
- Non-owner access to Control Centre data or owner-only operations.
- Role escalation or package/workspace scope drift.
- Access after package/workspace expiry or revocation.
- Session ownership bypass.
- Unverified email identity completing an operation that requires verification.

Do not “fix” staging by weakening RLS, bypassing owner checks, reusing privileged credentials or disabling authentication.

## 6. Evidence and cleanup

Store only non-secret evidence: case IDs, timestamps, request IDs, synthetic fixture labels, status codes, redacted error categories and relevant audit references. Do not store raw request headers, cookies, tokens, access codes or passwords.

After execution:
- Re-run failed cases after fixes.
- Confirm no fixture remains outside the staging project.
- Remove test identities and disposable records according to the approved cleanup plan.
- Preserve a redacted test report and CI run references.
- Keep the current Vercel SSO protection in place until all release gates and explicit release approval are satisfied.

## 7. Current status

See [Free-First QA Coverage and Execution Plan](./FREE-FIRST-QA-COVERAGE.md) for the no-cost CI-first sequence and case-by-case mapping of the 36 hosted tests.


The 36-case matrix is prepared but has not been executed against hosted Auth. Existing GitHub Actions tests run against disposable CI PostgreSQL fixtures; they do not verify hosted email delivery, real callback behaviour or hosted JWT tenant isolation. The development database has been inspected read-only. No staging resources or test identities were created for this plan.
