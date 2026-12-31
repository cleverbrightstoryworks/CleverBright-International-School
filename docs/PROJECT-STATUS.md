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
- [x] Latest homepage correction passed GitHub Actions Application CI (run #107, commit `fc5874459ecc33b94ab9149e11fc2a5e4d2a6bbe`).
- [x] User confirmed all three replacement division images load and display correctly.
- [ ] Complete desktop/mobile layout and crop review after the latest homepage identity correction.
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

## Premium responsive homepage refinement

- [x] Added the missing Cormorant Garamond and Manrope font imports used by the school identity.
- [x] Refined the mobile navigation into a compact two-column structure with a clear portal sign-in action.
- [x] Improved responsive spacing, typography, image sizing and section layout for narrow screens.
- [x] Added overflow safeguards while preserving the supplied hero artwork, navy/coral/yellow identity and existing desktop structure.
- [ ] Verify the new CSS in the live Codespaces preview at desktop and phone widths; visual QA is not yet confirmed.
- [ ] Check GitHub Actions for this CSS commit after workflow dispatch/PR CI becomes available.

## Division photography update

- [x] Integrated the three owner-uploaded images from the repository's `main` branch into the public homepage: Nursery classroom, Primary classroom and Secondary science laboratory.
- [x] Removed the repeated use of the hero artwork as the Secondary division image.
- [x] Kept the original school hero artwork unchanged.
- [x] Updated the institutional visual to use the new Primary classroom photograph.
- [x] User confirmed all three division images load and display correctly.
- [ ] Verify responsive layout and crop quality at desktop and mobile widths.
- [ ] After PR #1 is merged into `main`, consider relocating these image files into the app's managed `assets/` directory and updating the asset helper to remove the cross-branch URL dependency.


## Follow-up viewport-fit correction — 2026-12-30

- [x] Consolidated the public homepage's final responsive overrides so the page container, navigation, hero, image cards and content grids use the available viewport width.
- [x] Added explicit device-width viewport metadata in the Next.js root layout.
- [x] Removed the homepage-level overflow clipping that could cut off overhanging visual elements.
- [x] Added dedicated tablet, phone and narrow-phone layout rules; division cards and capability cards become single-column on phones.
- [ ] User must pull the latest branch commits and verify the result in the actual Codespaces preview at phone and desktop widths.
- [ ] No GitHub Actions run was returned for the latest layout metadata commit at checkpoint time; local production build remains to be rerun.
- CSS commit: `b1c29e236f51e6470b6cfea3b9f5b4ac53aae89c`
- Viewport metadata commit: `84d94a02efb134fe6480bb6d4554eff34a3da76d`


## Parent-facing website experience — 2026-12-30

- [x] Added a school-life gallery section with six illustrative school/learning-space photographs and responsive grid styling.
- [x] Clearly labelled gallery photography as illustrative, not verified photographs of the actual school; replace with approved school images when available.
- [x] Added eight parent-focused FAQ entries covering age/division placement, admissions, visits, fees, required documents, parent updates, additional learning support and campus/division selection. Wording avoids inventing school-specific policies.
- [x] Added a persistent light/dark mode toggle, respecting the visitor's system preference on first visit and saving their choice locally.
- [x] Added dark theme styling for the public homepage.
- [x] Disabled the Next.js development indicator ("N") in the application config; this affects the development overlay, not the public production website.
- [ ] Verify external gallery image URLs load and review the visual result on phone and desktop.
- [ ] Run the production build and inspect latest CI.
- Component commit: `b33a1a755712bf96589c96a726462be3da62ffdf`
- Homepage commit: `efe2fc8b476a4be30da1c1af310ad89533321236`
- Development indicator commit: `37d6ad991ab80b0f56fe5f33e38a422afd25eb8d`
- Styling commit: `99a514d9844903010571e471e2d25cf4301d11fa`


### Unified public navigation menu — 2026-12-30
- Replaced the expanded public-header navigation links with a single accessible Menu control.
- The menu groups section links, appearance toggle, platform exploration and portal sign-in in one dropdown.
- Added a complementary warm-champagne surface in light mode and muted slate-blue surface with restrained gold accents in dark mode; the coral sign-in action remains the primary accent.
- Includes keyboard-operable native button semantics, expanded state and labelled navigation; links close the menu after selection.
- Visual verification across desktop and mobile viewports remains pending after the user pulls the latest branch.


### Latest verification and lint correction — 2026-12-30
- GitHub Actions run #118 for the prior homepage/menu state completed with database migration/integration tests and TypeScript passing; the lint step failed on a synchronous theme-state update and unescaped apostrophes in parent FAQ copy.
- Corrected the theme preference state synchronization and escaped the affected FAQ text in commits `8767e4670e368073392ea7c1b31d0e1c6242efa2` and `ce1302cadbd65261da567448baf8a996aa1f5c81`.
- A new CI run for the corrected commits has not yet been returned. Do not mark lint/build as passing until a fresh run confirms them.
- The connected Codespaces browser currently shows the new navigation menu and public homepage content. Desktop/mobile visual review and image loading verification remain outstanding; the browser text view does not establish viewport fit or image rendering.


### Homepage image optimisation — 2026-12-30
- Replaced all nine homepage native image elements (hero, division cards, institutional feature and six gallery images) with Next.js Image.
- Added explicit image dimensions and responsive `sizes` hints to reduce layout shift and serve appropriately sized assets.
- Configured the approved GitHub raw asset host and Unsplash image host in Next.js remote image patterns, with AVIF/WebP output formats.
- Local production build and lint verification are pending after these changes; the previous successful build predates image optimisation.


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

- [x] Added migration 0010 for institution-scoped classes, subjects and class/term subject assignments.
- [x] Kept Nursery, Primary and Secondary as divisions and physical campuses as a separate scope dimension.
- [x] Enforced class-to-academic-year and class-to-term consistency, division-compatible subject assignments, tenant foreign keys, uniqueness and indexes.
- [x] Added RLS for class, subject and curriculum assignment access, including role-gated demo workspace access and production campus/division scope checks.
- [x] Added a functional demo academic workspace for creating academic years, terms, classes and subjects, assigning subjects to terms, and reviewing/removing assignments.
- [x] Extended the SQL integration test with an academic-year, term, class, subject and assignment flow.
- [ ] Apply migration 0010 to the Supabase development project before opening the academic module; migrations 0001–0009 remain the only confirmed applied migrations.
- [ ] Run fresh lint, production build and database integration CI against the current branch head.
- [ ] Scheduling, teacher assignment, attendance and assessment/result workflows remain future academic slices; they are not represented as complete.


## Teacher assignment and timetable milestone — 2026-12-30

- [x] Added migration 0011 for institution-scoped teacher records and weekly timetable entries.
- [x] Teacher records support optional campus/division scope and can exist before a staff portal account is linked.
- [x] Timetable entries link a class-subject-term assignment to a teacher, weekday, time range and optional room.
- [x] Database validation rejects inactive or scope-incompatible teachers, class-period overlaps and teacher-period overlaps.
- [x] Schedule writes are serialized per institution/day to reduce concurrent overlap races.
- [x] Added demo workflows to register teachers, assign teachers to teaching periods, review the weekly schedule and cancel periods.
- [x] Extended SQL integration coverage for teacher assignment and both class/teacher overlap rejection.
- [ ] Apply migration 0011 after migration 0010 to the Supabase development project.
- [ ] Run fresh lint, production build and database CI against the latest branch head.
- [ ] Attendance and assessment/result workflows remain the next academic slices.


## Verification checkpoint — 2026-12-30 (latest)

- [x] GitHub Actions Application CI run #145 passed on current branch head `d933e3410b5ce61c856f88d90ccb5ddc4c8de090`.
- [x] CI `verify` job passed TypeScript, ESLint and the optimized Next.js production build.
- [x] CI `database` job successfully applied all eleven migrations to an isolated PostgreSQL 15 test database and passed `supabase/tests/demo_access_integration.sql`.
- [x] User confirmed the public homepage opens in the Codespaces preview and that navigation, images and light/dark theme toggle display correctly.
- [x] Preview access issue was traced to the development server not remaining active; after starting `npm run dev -- --hostname 0.0.0.0` and leaving it running, the preview opened.
- [ ] Migrations 0010 and 0011 are still not applied to the hosted Supabase development project. Apply them in numeric order only after reviewing the migration changes and confirming the project backup/recovery position.
- [ ] Complete functional browser testing of demo enrolment, workspace isolation, academic setup, teacher register and timetable flows.
- [ ] Complete hosted Supabase Auth/JWT/RLS verification and security review before any real school data or production use.
- [ ] Continue desktop/mobile visual QA; homepage confirmation so far is not a substitute for testing every viewport and workflow.
- Current implementation branch remains `build/nextjs-foundation`; PR #1 remains an open draft. No merge or public deployment has been performed.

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
