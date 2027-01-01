# CleverBright International School

A fictional school website and a protected demonstration of the CleverBright school-management platform, developed by CleverBright StoryWorks.

## Explore the project

- [School website](./index.html)
- [Portal access](./portal-access.html)
- [Interactive school portal preview](./portal-preview.html)
- [Product requirements](./docs/PRODUCT-REQUIREMENTS.md)
- [Database and permission architecture](./docs/DATABASE-AND-PERMISSION-ARCHITECTURE.md)
- [Current implementation status](./docs/IMPLEMENTATION-STATUS.md)
- [Production readiness](./docs/PRODUCTION-READINESS.md)
- [Latest QA checkpoint](./docs/QA-CHECKPOINT-2026-12-31.md)
- [Authentication and role security review](./docs/AUTH-ROLE-SECURITY-REVIEW.md)
- [Hosted Auth staging execution plan](./docs/STAGING-AUTH-EXECUTION-PLAN.md)
- [Workspace workflow authorization matrix](./docs/WORKSPACE-WORKFLOW-AUTHORIZATION-MATRIX.md)

## What is implemented

The Next.js application lives in `application/` and uses Supabase authentication and database access.

The private prospect demonstration workspace includes database-backed workflows for:
- Admissions enquiry capture and status updates.
- Student records, identifiers and enrolment status.
- Academic years, terms, classes, subjects, class-subject assignments, timetables and teacher assignments.
- Fee schedules, student invoices, manually recorded payments and outstanding balances. This is a ledger workflow, not a payment gateway.
- Staff directory records and staff status management. Staff directory entries do not create portal accounts or send invitations.

The private CleverBright owner Control Centre supports prospect records and owner-managed demonstration access packages, including role-bound access, workspace scope, expiry and revocation controls. Owner checks are enforced server-side and in the database.

## What is not yet implemented or verified

- The authenticated `/portal` institution landing page is currently a membership/workspace shell, not the complete operational school portal.
- The School overview and Communications areas in the prospect workspace are informational previews.
- Attendance, assessment/result management, parent/guardian portals, messaging delivery, reporting and staff account invitations are not complete operational workflows.
- No live payment gateway or real payment processing is connected.
- Hosted Supabase Auth/JWT and full tenant-isolation testing remains outstanding.

## Safety and environment

All demonstration people, records and figures must be fictional. Do not enter real student, family, staff or financial information.

The Vercel deployment is protected by Vercel Authentication (SSO) for all deployment targets. A deployment marked READY is not the same as a public release. The development Supabase project is not approved for real school data. There is no separate production Supabase project or production environment configuration yet.

Do not treat this demonstration as production-ready or use it to manage a real school. See the [QA checkpoint](./docs/QA-CHECKPOINT-2026-12-31.md), [security review](./docs/AUTH-ROLE-SECURITY-REVIEW.md), [staging execution plan](./docs/STAGING-AUTH-EXECUTION-PLAN.md) and [production readiness gates](./docs/PRODUCTION-READINESS.md).
