# CleverBright International School — Implementation Status

**Status date:** 2026-12-30  
**Primary working branch:** `build/nextjs-foundation`  
**Main implementation pull request:** [#1](https://github.com/cleverbrightstoryworks/CleverBright-International-School/pull/1)

## Confirmed project baseline

- [x] Dedicated GitHub repository exists.
- [x] Existing root-level static school website and its assets are preserved.
- [x] Product requirements and database/permission architecture documents are present.
- [x] Separate Next.js application lives under `application/`.
- [x] Stack: Next.js 16.5.3, React 19.3.1, TypeScript and Supabase.
- [x] School divisions (Nursery, Primary and Secondary) are modelled separately from physical campuses.
- [x] Multi-campus institutional structure is supported by the tenancy model.
- [x] Prospect demo workspaces are designed to be isolated by institution.

## Implemented application capabilities

- [x] Supabase browser/server client factories and public environment validation.
- [x] Server-side sign-in/sign-out and session refresh using the Next.js proxy convention.
- [x] Authenticated school portal route with tenant-scoped workspace access.
- [x] Private CleverBright owner Control Centre with server-side owner-registry checks.
- [x] Owner prospect creation and audit logging.
- [x] Owner demo workspace provisioning, one-time access-code display, hashed code storage, expiry, activation limits, concurrency limits, renewal/rotation and revocation.
- [x] Code-gated, email-verified demo participant enrolment.
- [x] Isolated prospect workspace access and module navigation.
- [x] Demo session start, heartbeat, page-view and end telemetry.
- [x] Admissions enquiry capture and status pipeline.
- [x] Student register, generated student numbers and optional linkage to admissions enquiries.
- [x] Campus and division assignment foundations.
- [x] Public application homepage content explaining institutional value and the connected platform.

## Database and verification

- [x] Migrations 0001–0009 are present in source control.
- [x] The user applied migrations 0001–0009 to the configured Supabase development project.
- [x] Supabase email authentication and confirmation were enabled during setup.
- [x] `application/.env.local` was configured locally in Codespaces and confirmed git-ignored. Never copy its contents into Git or chat.
- [x] GitHub Actions previously passed TypeScript, lint, production build, migration application and the PostgreSQL integration test suite for the main implementation branch.
- [x] The user ran `npm run build` successfully in Codespaces after pulling the previous homepage update.
- [ ] Re-run build and visual checks after the latest homepage identity correction.
- [ ] Complete hosted Supabase end-to-end tests using real Auth users and JWT claims.
- [ ] Expand RLS tests for all tenant roles, campus/division scopes and direct API access.
- [ ] Complete security review, backup/restore validation and operational monitoring.

## Public homepage correction

The previous homepage update unintentionally replaced the established school header and hero treatment with a newly authored text hero and a green visual system. That conflicted with the product owner's direction.

The current correction on this branch restores:
- The existing supplied `assets/school-hero.webp` hero artwork and its two navigation hotspots.
- The school identity's navy, coral, yellow and warm-paper palette.
- A school-branded navigation treatment, while retaining the newly added institutional content sections below the hero.
- The existing campus, hallway and hero assets for the image-led sections.

This correction has been committed to the working branch but still needs a fresh local build and browser review. The root-level static website has not been replaced.

## Pull requests and branch position

- [PR #1 — Build Next.js application foundation and initial Supabase tenancy schema](https://github.com/cleverbrightstoryworks/CleverBright-International-School/pull/1): open draft; primary implementation branch. Do not merge without product-owner approval.
- [PR #2 — Clarify limits on admissions and student dashboard counts](https://github.com/cleverbrightstoryworks/CleverBright-International-School/pull/2): separate open draft based on the PR #1 branch; changes two dashboard labels. Its CI status must be checked before merging or integrating it.
- The PR #2 branch is not the user's Codespaces working branch. Do not assume its changes are present locally.
- The latest homepage correction requires fresh CI verification.

## Remaining implementation work

1. Review and complete the public homepage visual system without replacing its established header, hero or palette.
2. Audit the portal shell, role-based navigation and all implemented workflows.
3. Implement academic structure, classes, subjects, timetables, attendance, assessments and results.
4. Implement finance foundations: configurable fee items, invoices, receipts and verified payment workflows. Keep payments simulated in prospect demos until a provider and safeguards are selected.
5. Implement staff profiles, assignments and permissions.
6. Implement parent/guardian and student experiences with verified relationship and self-record boundaries.
7. Implement announcements, notifications, library operations and institutional reporting.
8. Build robust fictional seed data and owner-controlled demo reset and role-specific access packages.
9. Complete RLS/JWT tests, hosted Supabase verification, security review and production readiness work.
10. Configure hosting, production environment, domain, email delivery and any payment provider only after the relevant owner decisions and approvals.

## Product and security rules

- The CleverBright owner Control Centre must remain inaccessible to every school user and prospect, with server-side enforcement on every privileged operation.
- A prospect must never access another prospect's data or a real school's data.
- Roles and scopes must be assigned by authorised backend operations, not trusted from browser input.
- A division (Nursery, Primary, Secondary) is not a physical campus.
- Demo users and demo records must remain fictional. Never import real children's, family, staff or financial data into prospect demonstrations.
- External payments, SMS and email effects must remain simulated or sandboxed in prospect demonstrations.
- Never commit `.env.local`, service-role keys, passwords or other secrets.
- Do not describe an unfinished module as operational or production-ready.
- Do not merge pull requests, deploy publicly, or perform other consequential releases without the product owner's approval.

## Working protocol

The assistant owns approximately 85% of the technical execution: repository audit, planning, coding, testing, documentation and progress tracking. The product owner handles approximately 15%: essential local-device actions, private account/credential steps, product decisions and explicit approvals.

At each milestone, update this checkpoint with the verified branch/commit, completed work, test results, outstanding risks and the single next action.


## Verification checkpoint — 2026-12-30

- [x] GitHub Actions Application CI run #122 passed on commit `1b8bcc27e6a8db2deb36df5822bd8ea56f0875c5`; both `verify` (typecheck, lint and production build) and `database` (migration application and integration test) jobs succeeded.
- [x] Converted all nine homepage image elements to `next/image`, added explicit dimensions and responsive size hints, and configured the approved remote image hosts plus AVIF/WebP output.
- [x] Corrected admissions and student summary labels to disclose that the visible lists are capped at 100 and 150 recent records respectively. These corrections are now directly on `build/nextjs-foundation`.
- [ ] Re-run CI after the two count-label commits and confirm a local Codespaces pull/build.
- [ ] Complete desktop/mobile visual QA, including actual viewport fit and image crops.
- [ ] Continue the academic administration vertical slice; academic years and terms exist, while class, subject, timetable, attendance and assessment workflows are not yet implemented.
- PR #2 remains an open draft on a branch that was 29 commits behind the current implementation branch during this audit. Its two label changes have been applied directly to PR #1's branch; do not merge the stale PR #2 branch as-is.
- Latest verified CI commit: `1b8bcc27e6a8db2deb36df5822bd8ea56f0875c5` (run #122). Later label commits are not yet covered by that run.


## Academic structure milestone — 2026-12-30

- [x] Migration 0010 introduces tenant-scoped class records tied to a physical campus (optional), school division and academic year.
- [x] Subject catalogue supports division-specific or institution-wide subjects.
- [x] Class-subject assignments are term-specific and validated against the class academic year and subject division.
- [x] RLS distinguishes school management, principal and teacher access; production class/subject access honours campus/division scope and demo access is workspace-role gated.
- [x] Demo academic module supports academic-year and term setup, class creation, subject creation, curriculum assignment and assignment review/removal.
- [x] SQL integration test now exercises the academic structure data path.
- [ ] Migration 0010 has not yet been applied to the hosted Supabase development project.
- [ ] Fresh CI and local lint/build verification are pending.
- [ ] Timetables, teacher assignments, attendance and assessments/results remain unimplemented.


## Teacher assignment and timetable milestone — 2026-12-30

- [x] Migration 0011 adds a school-scoped staff register for teacher records and weekly timetable entries.
- [x] Timetable rows link a term-specific class-subject assignment to a teacher, weekday, time range and optional room.
- [x] Database trigger validates teacher status and campus/division scope and rejects overlapping class or teacher periods.
- [x] Per-institution/day transaction advisory locking serializes timetable writes around overlap checks.
- [x] Demo UI supports teacher registration, timetable creation, schedule review and cancellation.
- [x] Integration test covers valid teacher assignment and rejected teacher/class overlaps.
- [ ] Migration 0011 has not yet been applied to hosted Supabase; apply after 0010.
- [ ] Latest branch head requires fresh CI and local build verification.
- [ ] Attendance and assessment/result modules are not yet implemented.

## Finance foundation and current CI checkpoint — 2026-12-30 (late)

- [x] Added migration 0014 for campus/division-aware fee schedules, student fee invoices and a manually recorded payment ledger.
- [x] Added currency matching between invoices and recorded payments.
- [x] Added a database-side invoice balance lock and overpayment guard to protect against concurrent overpayment attempts.
- [x] Added a role-restricted fees module and server actions for fee schedule creation/status changes, invoice creation and manual payment recording in the prospect workspace.
- [x] Added integration coverage for fee schedule creation, invoice creation, a valid partial payment and rejection of an overpayment.
- [x] Latest commit 9417c462b04acd0ef65836436f42a6c2ab0df5e0 initially passed TypeScript, ESLint and the Next.js production build in CI run #189, but the database job failed while applying migration 0014: the composite invoice-to-student foreign key required a unique constraint on students(institution_id, id).
- [x] Corrected the migration by adding the required composite unique constraint before creating the invoice table. Fix commit: 6013373407d7eda59af6e012e8e2edc1d13c3f70.
- [ ] CI run #190 for the fix was queued at the time of this checkpoint; do not mark the database migration or integration test as passing until the run completes successfully.
- [ ] Update the local Codespaces checkout, rerun the local production build and inspect the fee workflow in the browser after the latest changes.
- [ ] Migrations 0010–0014 have not been confirmed applied to hosted Supabase. Do not apply them to the hosted project without the product owner's explicit approval and a reviewed backup/recovery position.
- [ ] Fee collection remains a manual demo ledger. No payment gateway, live payment processing, settlement or reconciliation is connected.
- [ ] The finance summary currently displays one currency at a time; multi-currency reporting and historical exchange-rate conversion are not implemented.
- The working branch remains build/nextjs-foundation; PR #1 remains an open draft. Do not merge or deploy without explicit approval.

## Verified finance and CI checkpoint — 2026-12-30 (22:55 WAT)

This section supersedes the earlier pending-CI statements in the late finance checkpoint above.

- [x] Migration 0014's composite student foreign-key prerequisite is present: `students(institution_id, id)` receives a unique constraint before `student_fee_invoices` is created with its composite tenant/student foreign key.
- [x] GitHub Actions Application CI run #192 (`52847524814`) completed successfully against branch head `6c50d0b465cf79e554d11d6c562225b1f302f1c9`.
- [x] The `verify` job passed dependency installation, TypeScript type-check, ESLint and Next.js production build.
- [x] The `database` job passed PostgreSQL service initialisation, application of every migration in order, and the isolated demo access integration test, including fee schedule, invoice, partial payment and overpayment rejection coverage.
- [x] Latest remote branch head at this checkpoint: `6c50d0b465cf79e554d11d6c562225b1f302f1c9` (documentation/CI remediation commit). PR #1 remains open and unmerged.
- [ ] Local Codespaces checkout has not been inspected in this checkpoint. A local pull and local fee-module browser smoke test remain outstanding.
- [ ] Hosted Supabase migrations 0010–0014 remain unapplied/unverified. Do not apply them without explicit product-owner approval and a reviewed recovery position.
- [ ] Hosted Auth/RLS verification, full browser QA, backup/restore validation and production readiness remain outstanding.
- [ ] Fee collection remains a manually recorded demonstration ledger; no live payment gateway or settlement integration exists.
- No merge, deployment, hosted migration application, or modification to the existing Christian Fellowship demo package was performed as part of this checkpoint.

## Next execution hand-off

The next local action is to update the existing Codespaces checkout to the verified branch head, then run local type-check, lint and production build and smoke-test the Fees route using fictional records only. The next major functional QA session should cover the public homepage, owner Control Centre, existing Christian Fellowship demo access, admissions, students, academic structure, timetable, staff and fees. Attendance, assessments/results, parent/student experiences and external communications are not yet confirmed as complete operational modules.

## CI and hand-off checkpoint — 2026-12-30 (latest)

- [x] Updated GitHub Actions workflow actions from `actions/checkout@v4` and `actions/setup-node@v4` to their v7 major releases; Node.js 24 remains the configured runtime.
- [x] Commit `dea28130055513baafcd209105a2a44d2facad16` (`dea2813`) is verified by GitHub Actions Application CI run #195 (run ID `52851167315`).
- [x] CI `verify` job passed dependency installation, TypeScript type-check, ESLint and production build.
- [x] CI `database` job passed PostgreSQL initialisation, application of all fourteen migrations in the isolated CI database, and the demo-access lifecycle integration test.
- [x] PR #1 remains open and in draft state. No merge, deployment or hosted Supabase migration was performed.
- [ ] Full interactive browser QA remains outstanding. The connected browser read session was unavailable during this checkpoint, so no new visual or workflow behaviour is claimed as tested.
- [ ] The next QA pass must use fictional records and cover owner-only access, demo enrolment and workspace isolation, admissions, students, academics/timetables, staff and fees, plus desktop/mobile homepage rendering.
- [ ] Migrations 0010–0014 remain unapplied to hosted Supabase. Do not apply them without explicit product-owner approval and a reviewed backup/recovery position.
- [ ] Hosted Auth/JWT/RLS verification, broader role/scope isolation tests, backup/restore validation and production readiness remain outstanding.
- The existing Christian Fellowship demo package remains untouched. Preserve its access code and participant state.
- The working branch remains `build/nextjs-foundation`; do not merge or deploy without explicit approval.
