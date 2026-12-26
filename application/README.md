# CleverBright International School — Application

This directory contains the server-capable Next.js application. The existing root-level HTML/CSS/JavaScript website is intentionally preserved as the public demonstration while the portal is developed.

## Requirements

- Node.js 20.9 or later
- npm
- A Supabase project (needed when authentication and database integration are implemented)

## Local setup

1. Open a terminal in this directory.
2. Install dependencies: `npm install`
3. Copy `.env.example` to `.env.local`.
4. Add the Supabase project URL and public anonymous key when a project has been provisioned.
5. Start the development server: `npm run dev`
6. Open http://localhost:3000.

The foundation screen does not yet authenticate users or read/write school data. Do not enter real student, parent, staff or financial information.

## Commands

- `npm run dev` — local development
- `npm run build` — production build
- `npm run start` — run production build
- `npm run lint` — lint source files
- `npm run typecheck` — TypeScript check

## Security

- Never commit `.env.local`, Supabase service-role keys, database passwords or other secrets.
- Browser code may use only the Supabase public anonymous key.
- Privileged operations must run on the server and enforce owner/tenant permissions.
- RLS policies must be implemented and tested before any real tenant data is introduced.
