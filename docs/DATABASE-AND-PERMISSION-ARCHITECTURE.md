# Database & Permission Architecture

**Project:** CleverBright International School website and integrated school portal  
**Owner:** CleverBright StoryWorks  
**Status:** Proposed architecture baseline — implementation pending  
**Related specification:** [PRODUCT-REQUIREMENTS.md](./PRODUCT-REQUIREMENTS.md)

## 1. Architecture principles

1. Separate the CleverBright platform control plane from school operations.
2. Every school and every prospect demo workspace has an explicit tenant boundary.
3. Enforce authorisation in backend services and database access paths; frontend visibility is not security.
4. Use least privilege and explicit scope assignments.
5. Treat demo data as isolated, fictional, disposable data.
6. Never allow a school user to grant themselves platform-owner privileges.
7. Keep the architecture deployable for a single school website initially, while allowing CleverBright to manage multiple commissioned school portals over time.

## 2. Logical architecture

```text
CleverBright StoryWorks
|
+-- Owner Control Plane (CleverBright-only)
|   +-- Owner identity and MFA
|   +-- Prospect records and access requests
|   +-- Demo workspace provisioning
|   +-- Demo account and expiry management
|   +-- Client institution setup registry
|   +-- Audit and support operations
|
+-- School Portal Data Plane
    |
    +-- Demo Tenant A (fictional data)
    |   +-- Proprietor / Administrator / Principal
    |   +-- Teacher / Accountant / Admissions / Librarian
    |   +-- Parent / Student
    |
    +-- Demo Tenant B (fictional data)
    |
    +-- Client School Tenant 1 (real data)
    |
    +-- Client School Tenant 2 (real data)
```

The owner control plane must not be implemented as an ordinary school role. School tenants must not query owner-control tables directly.

## 3. Tenant model

Use a tenant/institution boundary for every school environment. A tenant can have an environment type:

- `demo`: prospect workspace with fictional, resettable data and an expiry.
- `production`: commissioned school environment containing real school data.
- `staging`: optional controlled pre-production environment.

Suggested core table: `institutions`

| Field | Type / purpose |
|---|---|
| id | UUID primary key |
| name | School/institution display name |
| slug | Unique tenant identifier |
| environment | demo / production / staging |
| status | pending / active / suspended / archived |
| timezone | Institution timezone |
| locale | Language/locale |
| created_at | Creation timestamp |
| updated_at | Last update timestamp |

A demo institution must be a real isolated tenant record, not merely a role switch within a shared live school.

## 4. Proposed data model

All primary keys should use UUIDs or another non-guessable identifier. Store timestamps in UTC and render them in the institution's configured timezone.

### 4.1 CleverBright control-plane tables

These tables are accessible only to authorised platform-owner services.

| Table | Important fields | Purpose |
|---|---|---|
| `platform_owners` | id, auth_user_id, status, created_at | Identifies the small, explicitly authorised set of platform owners |
| `prospects` | id, school_name, contact_name, email, status, notes, created_at | Tracks organisations considering a school website/portal |
| `access_requests` | id, prospect_id, requester_name, email, requested_purpose, status, received_at, reviewed_by | Stores portal access requests from the public contact route |
| `demo_workspaces` | id, institution_id, prospect_id, status, starts_at, expires_at, reset_policy, created_by | Controls each prospect demo tenant |
| `demo_access_packages` | id, demo_workspace_id, label, issued_at, expires_at, revoked_at, created_by | Tracks an issued package of role credentials |
| `demo_account_links` | id, package_id, user_id, role_assignment_id | Links a demo package to its individual role accounts |
| `platform_audit_events` | id, actor_owner_id, action, target_type, target_id, metadata, occurred_at | Audits owner actions without storing passwords or secrets |

Do not store plaintext passwords in these tables. Use the selected authentication provider's secure identity records and password-reset/invitation mechanisms.

### 4.2 School tenant tables

Every school-owned record must include `institution_id`. For records tied to a physical location or division, also include the relevant `campus_id` and/or `division_id`.

| Table | Important fields | Purpose |
|---|---|---|
| `campuses` | id, institution_id, name, code, address, status | Physical school locations |
| `divisions` | id, institution_id, name, code, status | Nursery, Primary, Secondary, or school-defined levels |
| `academic_years` | id, institution_id, name, starts_on, ends_on, status | School academic years |
| `terms` | id, institution_id, academic_year_id, name, starts_on, ends_on | Terms/semesters |
| `user_profiles` | id, auth_user_id, institution_id, display_name, phone, status | Tenant-specific profile for an authenticated user |
| `role_assignments` | id, institution_id, user_profile_id, role, campus_id, division_id, status | Role plus explicit scope |
| `parent_student_links` | id, institution_id, parent_profile_id, student_id, relationship, verified_at | Verified parent/guardian-to-student relationship |
| `students` | id, institution_id, admission_number, profile fields, status | Student record |
| `staff_profiles` | id, institution_id, staff_number, profile fields, status | Staff record |
| `classes` | id, institution_id, campus_id, division_id, academic_year_id, name, class_teacher_id | Class groups |
| `subjects` | id, institution_id, division_id, name, code | Subjects |
| `class_subject_assignments` | id, institution_id, class_id, subject_id, teacher_profile_id | Teaching assignments |
| `enrolments` | id, institution_id, student_id, class_id, academic_year_id, status | Student placement and progression |
| `admission_applications` | id, institution_id, applicant_profile_id, division_id, status, submitted_at | Admission workflow |
| `fee_items` | id, institution_id, name, category, amount, applies_to | Configurable school fee components |
| `invoices` | id, institution_id, student_id, term_id, status, total_amount | Student fee invoice |
| `payments` | id, institution_id, invoice_id, provider_reference, amount, currency, status, verified_at | Payment ledger |
| `attendance_records` | id, institution_id, student_id, class_id, date, status, recorded_by | Attendance |
| `assessments` | id, institution_id, class_id, subject_id, term_id, title, max_score | Assessment definitions |
| `results` | id, institution_id, assessment_id, student_id, score, entered_by, published_at | Assessment results |
| `announcements` | id, institution_id, title, body, audience_scope, published_at | School communications |
| `library_items` | id, institution_id, campus_id, title, accession_number, status | Library catalogue |
| `library_loans` | id, institution_id, library_item_id, borrower_student_id, issued_at, due_at, returned_at | Circulation |
| `activation_codes` | id, institution_id, intended_profile_id, intended_role, code_hash, expires_at, redeemed_at, revoked_at | School-assisted account activation |
| `tenant_audit_events` | id, institution_id, actor_profile_id, action, target_type, target_id, occurred_at | School-level audit trail |

This is a logical starting schema, not a final migration script. Exact columns, constraints and normalisation will be confirmed against the selected database and application framework.

## 5. Relationship overview

- One institution has many campuses, divisions, academic years, users, students, staff and tenant records.
- One institution can have several divisions and several physical campuses. A division is not a campus.
- A user may have multiple role assignments within one institution, each with an explicit scope.
- A parent profile may link to multiple students through verified parent-student links.
- A student may have historical enrolments across years and classes; transfers must not erase prior records.
- A teacher may be assigned to multiple classes and subjects through assignment records.
- An admission application becomes an enrolment only after the school's configured approval and enrolment conditions are met.
- An invoice may have multiple payment attempts/transactions; payment verification must be idempotent.
- A demo workspace belongs to one prospect and one demo institution. It must not share student, staff, finance or authentication data with another demo workspace.

## 6. Role and scope model

Roles are not free-form strings supplied by the browser. They must be assigned by authorised backend operations.

| Role | Allowed scope | Main permissions |
|---|---|---|
| Platform Owner | CleverBright control plane | Manage prospects, demo tenants, packages, expiry and authorised school setup |
| Proprietor | Institution-wide or explicitly assigned campuses | View approved institution reports and oversight |
| School Administrator | Institution or assigned campuses/divisions | Manage permitted school operations and accounts |
| Principal | Assigned campus/division | Academic and operational oversight within scope |
| Teacher | Assigned classes/subjects | Attendance, assignments and permitted class results |
| Accountant | Institution or assigned finance scope | Fees, invoices, receipts and financial reports |
| Admissions Officer | Assigned institution/division | Review applications and record decisions |
| Parent/Guardian | Explicitly linked children | View permitted records for linked children |
| Student | Own student record | View own permitted timetable, assignments and published results |
| Librarian | Assigned campus or institution | Catalogue and circulation operations |

The Platform Owner is not a tenant role and must never be selectable in school account registration or school admin screens.

## 7. Authorisation evaluation

For every protected request, the backend should establish:

1. Who is authenticated?
2. Is the identity active and verified as required?
3. Is this identity a platform owner or a tenant user?
4. Which institution does the requested record belong to?
5. Does the user's active role assignment belong to that same institution?
6. Does the role permit the requested action?
7. Does the role's campus/division/class/child scope include the requested record?
8. Is the environment active and, for demos, not expired or revoked?

If any check fails, deny the request. Never rely on a client-supplied `institution_id`, role, parent link, or scope without validating it against trusted server-side records.

### Parent boundary
A parent may access a student only through a verified `parent_student_links` record. Knowing or guessing a student ID must not grant access.

### Teacher boundary
A teacher may access class records only when an active teaching assignment grants that class/subject scope.

### Student boundary
A student can access only their own permitted records and published academic information.

### Accountant boundary
Finance permissions do not automatically grant access to unrelated counselling, medical, disciplinary or private academic notes.

### School administrator boundary
A school administrator is restricted to their institution and assigned operational scope. They cannot access CleverBright owner tables or other institutions.

## 8. Demo account lifecycle

1. Owner creates a prospect record or reviews an access request.
2. Owner provisions a demo institution and its demo workspace.
3. Backend seeds fictional sample data.
4. Owner creates separate role assignments and accounts through the trusted authentication service.
5. System creates an access package with usernames/login identifiers and safe credential setup instructions.
6. Owner shares credentials with the prospect through an appropriate private channel.
7. Demo access is active only during the configured access window.
8. Owner may extend, suspend, revoke or reset the workspace.
9. Expiry/revocation is checked server-side on every login/session or protected request as appropriate.
10. At the end of the retention period, demo data is securely purged or reset according to the documented policy.

Do not generate predictable passwords or display existing passwords after creation. Prefer one-time invitation links or forced password setup. If temporary passwords are supported, generate them securely, show them only once, require a change at first login, and never log them.

## 9. Authentication and account model

Use a managed authentication provider or a carefully implemented authentication service. The final choice is pending.

- Authentication identity is separate from the tenant-specific profile.
- One person may have profiles/role assignments in more than one institution only when explicitly invited and authorised.
- A single login may have several tenant memberships, but the user must actively enter the correct institution context.
- Parent access requires verified identity and verified child linkage.
- Staff/proprietor access requires school-authorised invitation or activation.
- School-assisted activation codes are single-use, expiring, revocable, bound to the intended person and role, and stored as hashes.
- The platform-owner identity uses a separate, strongly protected path and MFA.
- Passwords are never stored in application tables in plaintext.

## 10. Database enforcement and security controls

Preferred controls, subject to database choice:

- Enable row-level security (RLS) or equivalent database-level tenant isolation for tenant data.
- Use backend service functions for privileged provisioning and owner operations.
- Never expose service-role credentials or database admin credentials in browser code.
- Make tenant context derive from verified session membership, not arbitrary request parameters.
- Add foreign-key constraints that include tenant ownership where appropriate, preventing cross-tenant references.
- Add indexes for institution_id, campus_id, division_id and common relationship keys.
- Use transactions for admission approval, enrolment, invoicing and payment ledger changes.
- Make payment webhook processing idempotent and verify provider signatures server-side.
- Log sensitive reads and writes where proportionate, without logging secrets or unnecessary sensitive data.
- Use rate limiting, secure cookies/session settings, CSRF protections where relevant, and safe error messages.
- Back up production data and test restoration.
- Keep development, demo, staging and production credentials/environments separate.

## 11. Owner dashboard API boundary

Owner-only operations should be exposed through a dedicated backend route/service boundary, for example:

- Create prospect
- Create demo workspace
- Seed/reset demo workspace
- Create role accounts
- Generate access package
- Extend demo expiry
- Suspend/revoke package
- Review access request
- Provision production institution
- View owner audit history

Every operation must verify the authenticated owner identity server-side and write an audit event. Tenant users must not be able to call these operations successfully even if they discover the endpoint.

## 12. Important indexes and constraints

At minimum:
- Unique institution slug.
- Unique (institution_id, admission_number).
- Unique (institution_id, staff_number) where staff numbers are used.
- Unique (institution_id, academic_year_id, class name) as appropriate.
- Unique provider reference for verified payment transactions.
- Unique one-time activation code hash; reject redeemed, expired or revoked codes.
- Foreign keys must prevent linking a parent/student, teacher/class or payment/invoice across different institutions.
- Use status enums/check constraints or controlled lookup tables for lifecycle states.
- Use soft deletion only where there is a defined retention and restoration policy; do not use it as a substitute for access control.

## 13. Acceptance and security test cases

The architecture is not accepted until tests demonstrate:

1. A school administrator cannot read or modify another institution's records by changing IDs.
2. A prospect cannot access another prospect's demo workspace.
3. An expired or revoked demo account cannot continue using protected endpoints.
4. A teacher cannot view classes without an active assignment.
5. A parent cannot view a child unless a verified relationship exists.
6. A parent cannot view another parent's children.
7. A student cannot view another student's profile, attendance or results.
8. An accountant cannot access restricted non-financial records without an additional permission.
9. A school proprietor cannot open the CleverBright owner dashboard or call owner APIs.
10. A school administrator cannot create or promote a platform owner.
11. A demo reset cannot modify production data or another demo tenant.
12. Demo payments and notifications cannot trigger real-world transactions or messages.
13. A payment webhook replay cannot create duplicate payment entries or receipts.
14. Every sensitive owner action is recorded in the platform audit trail.

## 14.1 Confirmed database arrangement

**Decision: Option A — shared database with institution-level isolation.**

The initial implementation will use one managed database/project for the application, with every school and demo workspace isolated by tenant-aware data design and database-enforced access policies.

Mandatory safeguards for this choice:

- Every tenant-owned record carries and is checked against its institution boundary.
- Row-level security (RLS), or an equivalent database-enforced policy layer, is enabled for tenant data.
- Authenticated tenant context is derived from verified server-side membership; the browser cannot choose or override its effective institution or role.
- Privileged provisioning and owner-control operations run only through trusted server-side functions.
- Automated tests attempt cross-institution reads, writes, relationship links and identifier substitution.
- Demo and production environments remain logically separated, with separate credentials and carefully restricted service access.
- No real school data is imported until tenant-isolation and owner-boundary tests pass.

This decision is the initial operating model, not a claim that shared tenancy is inherently risk-free. If a future client contract or compliance requirement demands physical separation, that institution can be evaluated for a separate database/project.

## 14.2 Confirmed initial technology baseline

**Decision: Supabase + PostgreSQL + Next.js.**

The initial implementation baseline is:

| Layer | Selected technology | Responsibility |
|---|---|---|
| Database | Supabase Postgres | Tenant-scoped school and control-plane data |
| Authentication | Supabase Auth | User identity, sessions, invitations and password recovery |
| Database authorisation | PostgreSQL Row-Level Security (RLS) | Enforce tenant and record access boundaries |
| Backend operations | Next.js server-side route handlers/server actions, with narrowly scoped Supabase Edge Functions where appropriate | Trusted provisioning, owner operations, workflows and integrations |
| Frontend | Next.js with TypeScript | Public school website, login and role-specific portal interfaces |
| Source control | GitHub | Versioned application source, documentation and review history |
| Deployment | A server-capable Next.js hosting platform, connected to GitHub | Host the application and server-side routes; GitHub Pages remains suitable only for static public content |

### Implementation constraints

1. Browser clients use only the public/anonymous Supabase key. The Supabase service-role key and all other privileged secrets stay in server-side environment variables and must never be committed to GitHub or shipped to the browser.
2. RLS is enabled on every exposed tenant-owned table before application features rely on it. Policies must validate authenticated membership, institution, role and assigned scope.
3. Owner-only actions use a server-verified owner identity and a separate privileged service boundary. A hidden page or client-side role flag is not an access control.
4. Database migrations, RLS policies, seed data and automated tests are version-controlled. Schema changes are reviewed and tested before production deployment.
5. Demo seed data is fictional. Demo payment flows are simulated and cannot call live payment providers.
6. The existing GitHub Pages school website can remain a static marketing/demo front end during development, but the integrated authenticated portal and owner dashboard require server-capable hosting. Do not attempt to put secrets or privileged backend logic in static HTML/JavaScript.
7. Before production, configure separate development and production environments, secrets, backups, restore testing, logging, rate limits and privacy notices.

### Build sequence

1. Create the Next.js/TypeScript application structure and connect its GitHub repository.
2. Create the Supabase project and configure authentication providers, environment variables and local development.
3. Implement database migrations for institutions, memberships, role assignments and tenant-scoped core records.
4. Implement and test RLS policies before building sensitive screens.
5. Implement the isolated CleverBright owner control plane and audit events.
6. Implement demo workspace provisioning, fictional seed data and role-specific access packages.
7. Implement tenant login and the first school roles, then add school modules incrementally.
8. Run the acceptance/security tests in Section 13 before any real school data is introduced.

This is the selected baseline for the first build. Hosting provider, region, production domain, email delivery and payment provider remain deployment/integration choices to confirm before launch.

## 14. Decisions required before implementation

The architecture is intentionally technology-neutral. Before building migrations or backend code, confirm:

- Backend/database/authentication stack.
- Whether each client school receives a separate database/project or a shared database with strict tenant isolation. A shared database is operationally efficient but requires rigorous RLS and automated tenant-isolation tests; separate projects provide stronger physical separation but increase maintenance.
- Whether the owner control plane is hosted separately from each school website/portal.
- How demo credentials are delivered (one-time setup links recommended).
- Demo default duration and retention/purge policy.
- Whether one staff member may belong to multiple schools and how institution switching should work.
- Data hosting region, backups, privacy notices, and operational responsibilities.

No live school data should be loaded until the final stack, data-protection arrangements, access controls and deployment model have been reviewed.
