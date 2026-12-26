# CleverBright International School — Application

This directory contains the server-capable Next.js application. The existing root-level static school website is intentionally preserved.

## Requirements

- Node.js 20.9 or later
- npm
- A Supabase project for authentication and database operations

## Local setup

1. Open a terminal in this directory.
2. Install dependencies: `npm install`.
3. Copy `.env.example` to `.env.local`.
4. Set `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` using the project's public URL and anon/publishable key.
5. Set `NEXT_PUBLIC_SITE_URL` to the canonical app origin (for local development, `http://localhost:3000`).
6. Apply every SQL migration in `supabase/migrations/` in numeric order (currently 0001–0007).
7. In Supabase Authentication URL Configuration, set the Site URL and add the app's `/auth/callback` URL as an allowed redirect. For local development, allow `http://localhost:3000/**`; add the production origin before deployment.
8. Configure Supabase email/OTP delivery. Demo participants join only after supplying a valid code and verifying their email.
9. Follow `../docs/OWNER-BOOTSTRAP.md` to create the first platform owner.
10. Start the app with `npm run dev` and open http://localhost:3000.

## Implemented flows

- Owner-only control centre with prospect creation.
- Per-prospect isolated workspace provisioning with Nursery, Primary and Secondary divisions.
- One-time raw access-code display; only SHA-256 hashes are stored.
- Code-gated, email-verified participant enrolment.
- Participant workspace list and module navigation.
- Server-side session start, heartbeat and end telemetry, including route/module feature keys.
- Owner package inventory, usage summary, code rotation/renewal and revocation.

The module pages currently describe the intended school workflows. Student, admissions, academic, fee and staff record CRUD workflows are not yet connected to production tables.

## Database verification\n\nGitHub Actions applies all SQL migrations to a PostgreSQL 15 test database and runs `supabase/tests/demo_access_integration.sql`. This verifies the database-side demo lifecycle without requiring a live Supabase project. A real Supabase development project is still required to validate hosted Auth email delivery, redirect allowlists, environment variables and end-to-end browser sessions.\n\n## Commands

- `npm run dev` — local development
- `npm run build` — production build
- `npm run start` — run production build
- `npm run lint` — lint source files
- `npm run typecheck` — TypeScript check

## Security

- Never commit `.env.local`, Supabase service-role keys, database passwords or other secrets.
- Browser code may use only the Supabase public anonymous key.
- Do not enable unrestricted public sign-up. Demo sign-up is code-gated and requires email verification.
- Owner and participant operations use server-side authorization and narrowly scoped database functions.
- Apply and test all RLS policies before introducing real school data.
- Use synthetic data only in demonstrations; never import real student, family, staff or financial records.
