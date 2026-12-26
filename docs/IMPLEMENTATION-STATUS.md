# CleverBright International School — Implementation Status

**Status date:** 2026-12-26  
**Working branch:** `build/nextjs-foundation`

## Confirmed baseline

- [x] Dedicated repository exists.
- [x] Existing public school demonstration is present at repository root.
- [x] Product requirements document is present.
- [x] Database and permission architecture document is present.
- [x] Demo access and usage analytics requirements are present.
- [x] Shared PostgreSQL database with tenant isolation selected as the initial model.
- [x] Next.js + TypeScript + Supabase baseline selected in the requirements.
- [x] Preserve the static root website while building the application separately.

## Current implementation milestone

- [x] Create isolated Next.js application directory.
- [x] Add package manifest and development scripts (Next.js 16.5.3, React 19.3.1).
- [x] Add TypeScript and Next.js configuration.
- [x] Add application root layout and responsive foundation screen.
- [x] Add portal sign-in/sign-out server actions and Supabase session-refresh proxy.
- [x] Add server-protected school portal and owner-only control centre route foundations.
- [x] Add environment-variable example without real credentials.
- [x] Add Supabase browser/server client factories using only public client configuration.
- [x] Add initial Supabase local project configuration and core tenancy/demo SQL migration.
- [x] Document local setup and security boundaries.
- [x] Document the one-time first-owner bootstrap procedure.

## Current verification and remaining work

- [x] Install dependencies, type-check, lint and run a production build in GitHub Actions on commit `6cc2f1d`.
- [x] Apply migrations 0001–0009 to PostgreSQL 15 in CI and run the demo-access, admissions and student-record integration tests.
- [ ] Provision Supabase development project.
- [x] Add public-environment validation and browser/server Supabase client factories.
- [x] Add versioned database migrations for institutions, owner registry, prospects, demo workspaces/packages, demo participants, sessions, usage events, audit events, campuses, divisions, academic years, terms, profiles, role assignments and explicit control-plane privileges.
- [x] Add initial RLS policies and explicit control-plane table privileges; access-code hashes, participants, account links and session records have no direct browser table grants.
- [ ] Apply migrations 0001–0009 to the actual Supabase development project and verify Supabase Auth/redirect configuration.
- [x] Add PostgreSQL integration coverage for isolated prospect workspaces, verified enrolment, session telemetry, code renewal/revocation, admissions and student creation.
- [ ] Extend automated tests to exercise Supabase JWT/RLS policies using real authenticated and anon database roles.
- [x] Add server-checked database RPCs for owner-only provisioning, access-code redemption and participant session telemetry (migrations 0003, 0005–0007).
- [x] Add atomic owner-only demo workspace provisioning, hashed access-code redemption and revocation RPCs (migrations 0003 and 0005).
- [x] Enforce code expiry, activation caps, workspace isolation and concurrent-session limits in database functions.
- [x] Add authenticated session-start, heartbeat, page-view and end-session telemetry functions with bounded active-time increments (migrations 0003, 0005 and 0007).
- [x] Add owner UI for issuing, listing, renewing/rotating and revoking demo packages; raw codes are displayed once and never persisted.
- [x] Add owner usage summaries for activations, participants, active minutes and last activity (migration 0006).
- [x] Build code-gated, email-verified participant enrolment, callback and workspace access flow (migration 0005).
- [x] Connect workspace/module route telemetry to authenticated session start, heartbeat and end functions.
- [x] Implement the first role-aware admissions enquiry pipeline and student register with campus/division assignment and tenant-scoped database policies.
- [ ] Implement academic, finance, staff and communications workflows and extend RLS tests using real Supabase JWT roles.
- [ ] Configure server-capable hosting and production environment.
- [ ] Complete security, privacy, backup and restore testing.

## Decisions or inputs needed from the product owner

1. Supabase project creation/authorisation and region selection before connecting a real backend.
2. Production domain and hosting preference before public launch.
3. Payment provider and email delivery provider before live integrations.
4. Approval of final school-specific policies and fee amounts before configuring production records.

## Safety gates

- Do not import real student or family data into the demo.
- Do not expose service-role credentials in browser code or Git.
- Do not enable unrestricted public self-registration; demo enrolment must remain code-gated and email-verified.
- Do not expose the CleverBright owner control plane to school users.
- Do not launch owner or tenant operations until server-side authorisation and database policies have been tested.
- Demo payment flows must remain simulated.
