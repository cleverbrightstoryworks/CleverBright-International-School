# CleverBright International School — Application

This directory contains the server-capable Next.js application. The existing root-level static school website is intentionally preserved.

## Requirements

- Node.js 20.9 or later
- npm
- A Supabase project for authentication and database operations

## Connect your Supabase project

1. In the Supabase dashboard, open your project and go to **Project Settings → API** (or **API Keys**, depending on the dashboard layout).
2. Copy the **Project URL** and the **public anon/publishable key**. Never use or share the service-role/secret key in browser configuration.
3. Copy this file to `.env.local` in this directory.
4. Set:
   - `NEXT_PUBLIC_SUPABASE_URL` = your Project URL
   - `NEXT_PUBLIC_SUPABASE_ANON_KEY` = your public anon key
   - `NEXT_PUBLIC_SITE_URL` = `http://localhost:3000` for local development
5. Keep `.env.local` private. It is git-ignored and must never be committed.

## Apply the database migrations

In the Supabase dashboard, open **SQL Editor** and run the SQL migration files in `supabase/migrations/` in numeric order, from `0001` through `0014`. Run each file once, in order. Do not skip migrations.

The migrations create the school tenant structure, secure prospect demo access, verified enrolment, owner management, session telemetry, admissions enquiries, student records, academic classes, subjects, curriculum assignments, teacher records, weekly timetables, fee schedules, student invoices and a manually recorded payment ledger.

## Configure Supabase Auth

1. Open **Authentication → URL Configuration**.
2. Set the local Site URL to `http://localhost:3000`.
3. Add `http://localhost:3000/auth/callback` to the allowed redirect URLs (a wildcard such as `http://localhost:3000/**` is also suitable if supported by your project settings).
4. Configure email OTP/magic-link delivery. Demo participants must verify their email before enrolment is completed.
5. Before deployment, add the production app origin and its `/auth/callback` URL.

Do not enable unrestricted public sign-up. The intended demo registration flow is access-code gated and email verified.

## Run locally

1. Open a terminal in this directory.
2. Install dependencies: `npm install`.
3. Start the app: `npm run dev`.
4. Open `http://localhost:3000`.

## Implemented flows

- Owner-only Control Centre with prospect creation and demo-package management.
- Per-prospect isolated workspace provisioning with Nursery, Primary and Secondary divisions.
- One-time raw access-code display; only SHA-256 hashes are stored.
- Code-gated, email-verified participant enrolment.
- Participant workspace list and module navigation.
- Server-side session start, heartbeat and end telemetry, including route/module feature keys.
- Owner package inventory, usage summary, code rotation/renewal and revocation.
- Admissions enquiry capture and status pipeline.
- Student register, generated student numbers and optional linkage to admissions enquiries.
- Academic class register, division-aware subject catalogue and term-specific class-subject assignments.
- Teacher register, scoped teacher assignments and conflict-aware weekly timetable scheduling.
- Fee schedules, student invoices and a tenant-scoped payment ledger with currency matching and overpayment prevention; prospect-demo payments are manually recorded examples and are not connected to a payment gateway.

Other school modules are being built in staged vertical slices. A module should not be treated as production-ready merely because its preview route is visible.

## Verification and production readiness

GitHub Actions applies all fourteen SQL migrations to a PostgreSQL 15 test database and runs `supabase/tests/demo_access_integration.sql`. This verifies key database workflows in CI, but it is not a substitute for testing against a real hosted Supabase project with actual Auth users, JWT claims, email delivery, redirect allowlists and browser sessions.

Before using real school information, complete hosted Supabase end-to-end testing and a security review of all Row Level Security policies. Use synthetic data only in prospect demonstrations; do not import real student, family, staff or financial records into a prospect demo.

## Commands

- `npm run dev` — local development
- `npm run build` — production build
- `npm run start` — run production build
- `npm run lint` — lint source files
- `npm run typecheck` — TypeScript check

## Security

- Never commit `.env.local`, Supabase service-role keys, database passwords or other secrets.
- Browser code may use only the Supabase public anonymous/publishable key.
- Keep service-role/secret keys server-side only; the current browser setup does not need one.
- Owner and participant operations must be authorized server-side and through narrowly scoped database functions.
- Apply and test all RLS policies before introducing real school data.
