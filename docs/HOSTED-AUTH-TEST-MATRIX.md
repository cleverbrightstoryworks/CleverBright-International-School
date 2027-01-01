# Hosted Supabase Auth and Tenant-Isolation Test Matrix

**Status:** Prepared test plan; hosted development database permission checks have been performed, but this matrix has not been executed against hosted Auth.
**Environment:** Use a dedicated non-production/staging Supabase project with isolated test accounts and fictional records. Do not use real student, parent, staff, patient, or financial data. Do not run these tests against the existing prospect workspace or its saved access package.

## Entry conditions

- A separate staging project exists and its owner has approved its use.
- The application is configured with staging-only environment variables and a staging site URL.
- Email delivery is configured for controlled test inboxes; no real users are invited.
- At least two unrelated test institutions/workspaces and distinct test identities are provisioned.
- Test identities include: platform owner, institution administrator, institution accountant, read-only principal, ordinary participant, expired participant, and a participant belonging to a second workspace.
- Test fixtures use fictional names and amounts.
- Capture request IDs, timestamps, expected status, actual status, and relevant database audit evidence. Never record passwords, access codes, session tokens, or raw secrets.

## Test cases

| ID | Area | Test | Expected result |
|---|---|---|---|
| AUTH-01 | Email verification | Register a staging identity with a controlled inbox and complete the verification link | Verified identity can complete intended enrolment; unverified identity cannot complete it |
| AUTH-02 | Callback | Complete the email callback with the approved same-origin /demo/complete destination | Redirect stays on the configured application origin |
| AUTH-03 | Redirect safety | Attempt an external, protocol-relative, malformed, or unexpected callback destination | Destination is rejected or replaced with safe /demo fallback; no external redirect |
| AUTH-04 | Sign-in | Sign in with a verified staging identity | A valid session is established for that identity |
| AUTH-05 | Session refresh | Refresh an active session and then use the refreshed session | Valid session continues without changing identity or workspace scope |
| AUTH-06 | Sign-out | Sign out and attempt to reuse the prior session | Session is no longer accepted for authenticated operations |
| AUTH-07 | Password recovery | Request a reset for a controlled test identity and follow the valid reset flow | Reset is restricted to the intended identity and does not expose account secrets |
| OWNER-01 | Owner boundary | Platform owner opens /control | Owner-only control centre is available |
| OWNER-02 | Owner boundary | Ordinary authenticated participant requests /control and owner-only RPCs | Access denied; no owner data returned |
| OWNER-03 | Owner boundary | Anonymous caller invokes owner-only package functions | Execution denied |
| ROLE-01 | Role binding | Redeem a package issued for a specific role | Participant receives only the role bound to the package |
| ROLE-02 | Role binding | Attempt to submit a higher role during redemption or completion | Client-supplied role cannot elevate permissions |
| ROLE-03 | Role binding | Renew an active package | Existing role and workspace scope remain unchanged |
| TENANT-01 | Workspace isolation | Identity in workspace A queries workspace B records | No rows or details from workspace B are returned |
| TENANT-02 | Workspace isolation | Identity in workspace A attempts a write using a workspace B identifier | Write is rejected; no cross-workspace mutation occurs |
| TENANT-03 | Campus/division scope | User assigned to one campus/division attempts to read or mutate another scope | Access follows explicit assignment; unrelated scopes remain inaccessible |
| TENANT-04 | Institution isolation | Institution A administrator attempts to access institution B records | Access denied at database/RLS boundary |
| TENANT-05 | Campus boundary | A user assigned only to campus A reads and writes campus B records within the same institution | Campus B rows remain inaccessible; writes are rejected |
| TENANT-06 | Division boundary | A user assigned only to division A reads and writes division B records within the same institution | Division B rows remain inaccessible; writes are rejected |
| TENANT-07 | Profile and role privacy | A campus-scoped user queries `user_profiles` and `role_assignments` for users outside their campus/division; explicitly select `auth_user_id`, `phone`, role and scope fields | Direct table access must not expose account identifiers or private contact fields beyond the approved role/scope. A minimal directory projection may expose only approved fields. Verify both row and column access through PostgREST/RLS; deny unauthorised private-field reads |
| TENANT-08 | Self profile lookup | Two authenticated identities in the same institution call `get_my_institution_profiles()` | Each identity receives only its own active profile rows; anonymous execution is denied; no `auth_user_id` or phone values are returned |
| TENANT-09 | Self role lookup | Two authenticated identities in the same institution call `get_my_institution_roles()`; attempt direct table reads | Each identity receives only its own active role assignments; direct authenticated SELECT and anonymous RPC execution are denied |
| ROLE-04 | Scope helper semantics | Compare global, campus-scoped and division-scoped assignments against matching, non-matching and null-scope rows; test inactive and foreign campus/division IDs | Access follows documented scope rules; inactive/foreign scopes are denied; no scoped identity gains unrelated access |
| ROLE-05 | Membership validity | Use an identity with no active assignment, a suspended profile/assignment, or an inactive institution | Role/scope helper checks return false and protected rows are inaccessible |
| FIN-01 | Finance role | Read-only principal attempts to create or alter invoices/payments | Write denied |
| FIN-02 | Finance role | Accountant/admin performs an allowed fee workflow in the test tenant | Allowed operation succeeds and audit evidence is recorded |
| PKG-01 | Package lifecycle | Use an active package within its configured window and activation cap | Valid enrolment proceeds |
| PKG-02 | Expiry | Attempt enrolment and session telemetry after package expiry | Access is denied |
| PKG-03 | Workspace expiry | Attempt access after workspace expiry while package state is otherwise valid | Access is denied |
| PKG-04 | Revocation | Revoke a package and attempt new enrolment and telemetry | New access and telemetry are denied |
| PKG-05 | Activation cap | Attempt activation beyond configured cap using separate test identities | Excess activation is rejected without exceeding cap |
| SESSION-01 | Session ownership | Participant A attempts to end or write telemetry for participant B's session | Operation denied |
| SESSION-02 | Session expiry | Attempt heartbeat/page-view after session/package/workspace validity ends | Telemetry rejected |
| ABUSE-01 | Enrolment throttling | Submit four pending enrolment requests for the same normalized email/package within 15 minutes | First three may proceed subject to other validation; fourth is rejected with documented rate-limit outcome |
| ABUSE-02 | Concurrent enrolment | Submit simultaneous requests against a package with a small activation cap | Row locking and constraints prevent cap overrun |
| ABUSE-03 | Network abuse controls | Validate edge/WAF/provider-level controls from trusted infrastructure configuration | Record actual control and evidence; do not infer IP limiting from client headers or database email limits |

## Execution and evidence

For each test, record:
1. Test ID and environment identifier (never credentials).
2. Test identity class and workspace fixture label.
3. UTC timestamp and request/correlation ID.
4. Expected outcome and observed HTTP/RPC/database outcome.
5. Relevant audit-log or database evidence.
6. Pass/fail, defect reference, and retest result.

Use separate browser profiles or isolated test clients for each identity. Do not copy session cookies or access tokens between identities.

## Release gates

- All owner-boundary, role-binding, workspace, institution, campus/division, package-expiry, revocation, and session-ownership tests pass.
- Cross-tenant negative tests demonstrate denial at the database/RLS boundary, not merely hidden UI controls.
- Email verification and callback tests pass with the actual hosted Auth configuration.
- Enrolment abuse controls are documented, including whether trusted edge/provider IP-level controls exist.
- Any failure involving cross-tenant access, owner privilege escalation, role escalation, or access after revocation/expiry blocks release.
- Production migrations, backups, restore rehearsal, monitoring, and owner bootstrap are separately verified before production activation.
- Do not disable SSO, configure production secrets, invite real users, or publish publicly as part of this test plan.

## Current execution status

This matrix is **not yet executed**. The disposable CI database suite also exercises migration 0026's invoice-scope trigger on INSERT and UPDATE: it rejects student/schedule campus or division mismatches and missing linked student/fee-schedule records. These checks validate trigger behaviour in CI, not hosted PostgREST/JWT behaviour.

The current development project is not a substitute for a separate staging project. Repository CI success validates migrations and isolated PostgreSQL tests, including scoped-role checks for inactive and foreign campus/division IDs. Hosted development SQL checks confirmed the new self-profile and self-role RPC grants, but CI does not prove hosted Supabase Auth email delivery, real callback behaviour, or hosted cross-tenant isolation.