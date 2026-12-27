# CleverBright International School — Website & School Portal Product Requirements

**Document status:** Working requirements baseline  
**Prepared for:** CleverBright StoryWorks  
**Repository:** CleverBright International School  
**Product naming:** Final product/portal name to be confirmed  
**Implementation status:** Requirements only; this document does not claim that the portal or its backend has been implemented.

## 1. Product purpose and positioning

CleverBright StoryWorks develops school websites with an integrated school management portal. The deliverable is a website and its associated portal, configured for each client school. It is not being positioned as an independently self-registering SaaS product.

The public-facing product/service information must describe capabilities accurately. It must not invent client schools, deployments, testimonials, endorsements, or operational history.

CleverBright International School is the reference school identity used while designing and testing the school website and portal experience. Any sample institution or sample records shown to prospects must be clearly identified as demonstration content.

## 2. Website and portal structure

### 2.1 Public website
The public website may include:
- Home
- About
- Divisions
- School Life
- Admissions
- News/Announcements
- Parent Portal / Portal Login
- Contact

The public website must be mobile-responsive, accessible, and editable/configurable for each commissioned school.

### 2.2 Private portal
The portal provides authenticated, role-specific experiences for:
- Platform Owner (CleverBright)
- School Proprietor
- School Administrator
- Principal
- Teacher
- Parent/Guardian
- Student
- Accountant
- Admissions Officer
- Librarian

A user's role and permitted scope must be assigned by an authorised process. Users must not be able to grant themselves privileged roles.

## 3. Owner-only CleverBright control dashboard

A central owner dashboard is required for the CleverBright owner. It is a private platform-management interface and must not be visible or accessible to school users or demonstration prospects.

### 3.1 Owner capabilities
The owner dashboard should allow the owner to:
- Create and manage prospect demonstration workspaces.
- Generate separate demonstration credentials for each supported role.
- Produce a prospect access package with the relevant login URLs/usernames and safe credential-delivery instructions.
- Set access start and expiry dates.
- Extend, suspend, revoke, and renew demonstration access.
- Reset a demonstration workspace to its approved fictional seed data.
- View demonstration workspace status and account activity summaries.
- Review portal-access requests submitted through the public contact page.
- Create/configure real school workspaces after authorisation and agreement.
- Manage institution-level configuration and support operations.

### 3.2 Owner security
- Owner access must use a dedicated, verified owner identity.
- Enforce authorisation on the server/API for every owner operation. Hiding dashboard links or routes in the frontend is not security.
- Deny access by default to every non-owner identity, including school proprietors and school administrators.
- Do not allow school-level administrators to promote themselves or others to platform owner.
- Require strong authentication; support or require multi-factor authentication before production launch.
- Apply secure session handling, rate limiting, and account recovery controls.
- Record sensitive owner actions in tamper-resistant or append-only audit records where practicable.
- Do not expose owner credentials, password hashes, private keys, API secrets, or recovery secrets to the browser.
- Provide a secure owner recovery procedure.

The dashboard URL may be difficult to guess, but secrecy of the URL must never be relied on as an access control.

## 4. Prospect demonstration access

### 4.1 Controlled access model
Public self-registration for portal accounts is disabled. A prospect receives access only after CleverBright creates or approves a demonstration workspace and issues credentials.

Each prospect demonstration workspace must be isolated from:
- Other prospects' workspaces.
- Real client school workspaces.
- The CleverBright owner control plane, except through authorised owner operations.

### 4.2 Separate role credentials
A prospect should be able to test the portal using separate logins for the different roles, rather than switching roles inside one account. Demonstration packages may include:
- Proprietor
- Administrator
- Principal
- Teacher
- Accountant
- Admissions Officer
- Parent/Guardian
- Student
- Librarian

Each account must have only the permissions and data appropriate to its role. All accounts in one prospect package may belong to the same isolated demo school.

### 4.3 Demonstration data and behaviour
- Use fictional people, student records, classes, financial records, and contact details.
- Clearly label the environment as a demonstration.
- Payments, SMS, email notifications, admissions decisions, and other external effects must be simulated or safely sandboxed.
- Never process real tuition payments or collect real children's sensitive information in a prospect demo.
- Provide an owner-controlled reset function.
- Expired or revoked credentials must stop working promptly.
- Do not let demo users access production records or owner controls.

## 5. Independent login and access requests

A visitor who reaches the portal login without credentials must not be able to create an account or choose a privileged role.

The login experience provides no public self-registration or role self-selection. Invited participants authenticate with Supabase Auth and redeem a role-specific access code. The Control Centre binds the invitation to the exact Auth account and verifies the role and isolated workspace server-side. Visitors without an invitation should use the **Request Portal Access** link leading to the CleverBright StoryWorks contact page.

The request form should collect only the information needed to respond:
- Name
- Work email or contact email
- School/institution name
- Intended portal role or access purpose
- Short message

Submissions should be delivered to the designated CleverBright business email. The owner reviews each request and decides whether to issue access.

## 6. Contact form and Web3Forms integration

The contact form may use Web3Forms if that is the service selected by the owner.

Security requirements:
- Confirm whether the supplied value is a Web3Forms access key or a private PIN/secret before integration.
- Never request, store, or publish a wallet PIN, seed phrase, private key, password, or other private credential in website code.
- A Web3Forms access key intended for browser-side form submission is not the same as a wallet PIN or private secret; use only the provider's documented integration method.
- Add server-side validation or provider-side spam protection where available, plus rate limiting and input validation.
- Do not include sensitive student or financial information in contact-form submissions.
- Test delivery to the owner's designated business email before launch.
- Do not commit secrets to the public repository. Use server-side environment variables for any secret that must remain confidential.

The actual access key and destination email must be supplied/configured securely by the owner; they are not included in this requirements document.

## 7. Multi-school data architecture

The portal is expected to support multiple independent school institutions when CleverBright commissions additional school websites and portals.

At minimum, data access must be scoped by institution. Where relevant, records must also be scoped by physical campus and academic division.

Important distinction:
- **Division** describes the educational level, such as Nursery, Primary, or Secondary.
- **Campus** describes a physical school location.

The system must support one school administration managing multiple divisions and, where required, multiple physical campuses. A user may be assigned to one or more permitted divisions/campuses according to their duties.

Cross-institution data access must be denied by default and enforced in backend queries and APIs, not merely by frontend filtering.

## 8. Role permissions and data boundaries

- **Platform Owner:** manages platform-level configuration, demo workspaces, and authorised institution setup. This is not a school role.
- **Proprietor:** sees institution-wide oversight and approved reports, but does not automatically receive platform-owner privileges.
- **School Administrator:** manages authorised school operations and users within the institution.
- **Principal:** receives academic/operational oversight within assigned division(s) or campus scope.
- **Teacher:** accesses assigned classes, subjects, attendance, assignments, and permitted results.
- **Parent/Guardian:** accesses only children explicitly linked to that verified parent account.
- **Student:** accesses only their own permitted profile, timetable, assignments, and results.
- **Accountant:** accesses authorised finance functions and records, not unrelated private student/staff information.
- **Admissions Officer:** accesses admissions applications and decisions within their assigned scope.
- **Librarian:** accesses library catalogue, circulation, and related records.

Enforce least privilege, institution scoping, and audit trails for sensitive actions. Test direct URL/API access attempts, not only visible navigation.

## 9. Core portal modules

The planned modules are:
1. Administration and school configuration
2. User identity, authentication, and permissions
3. Admissions and entrance assessments
4. Student records and enrolment
5. Academic structure, classes, subjects, timetables, attendance, and results
6. Finance, invoices, receipts, fee balances, and approved discounts
7. Parent/guardian portal
8. Student portal
9. Staff management and assignments
10. Library management
11. Announcements and notifications
12. Reporting and audit logs

These modules should be delivered in phases. A module must not be presented as operational until its backend behaviour, permissions, and tests are complete.

## 10. Admissions and payments

The proposed online admission sequence is:
1. Parent creates an account and verifies the contact method.
2. Parent submits an application and required documents.
3. Admissions staff review the application and may request more information, approve, or reject it.
4. Payment instructions are made available only after approval, according to school policy.
5. Payment is verified by a trusted provider webhook or a documented manual verification process.
6. Successful payment is recorded and receipted.
7. The student is enrolled, linked to the verified parent, and assigned to the appropriate division/class.

Application status, admission decision, payment status, and final enrolment status must remain separate. Payment confirmation must be idempotent and validated server-side. No payment provider has been selected yet.

Any fee schedules and discount values remain configurable proposals until confirmed by the actual school. Do not publish tentative amounts as established school fees.

## 11. Sibling discount rule currently proposed

The current planning rule is:
- One child: no sibling discount.
- Two children: 10% tuition discount.
- Three children: 15% tuition discount.
- Four or more children: 20% tuition discount.

The discount applies to tuition only, not books, uniforms, activities, or other levies. The family relationship must be verified. This rule remains subject to confirmation by the school before it is enabled in a live institution.

## 12. Physical registration and activation codes

The system may support school-assisted registration. An authorised staff member can create a user record and issue a one-time activation code tied to the intended person and role.

Codes must be:
- Single-use, time-limited, and revocable.
- Bound to the intended account/person and permitted role.
- Stored securely (for example, as a hash where appropriate).
- Audited when created, redeemed, expired, or revoked.

A code must not allow a user to choose or escalate their own role.

## 13. Privacy, security, and operational readiness

Before production use with real school data:
- Complete a privacy and data-protection review under applicable Nigerian requirements.
- Use HTTPS throughout.
- Apply secure password hashing and account recovery.
- Encrypt sensitive data in transit and protect sensitive data at rest.
- Enforce server-side role and institution checks on every protected operation.
- Maintain audit logs for access and sensitive changes.
- Establish backups and test restoration.
- Define data retention, export, correction, and deletion procedures.
- Define incident response and support responsibilities.
- Separate development, demonstration, staging, and production environments.
- Review third-party processors and payment/notification integrations.
- Conduct security testing, including tenant-isolation and privilege-escalation tests.

## 14. Delivery sequence

1. Confirm product/service naming and public positioning.
2. Finalise the website information architecture and visual system.
3. Design portal workflows, role-permission matrix, and data model.
4. Implement authentication, institution isolation, and the owner control plane.
5. Implement prospect demo workspace provisioning and separate role credentials.
6. Implement core school modules in priority order.
7. Integrate contact requests and securely configure email delivery.
8. Add approved payment and notification integrations.
9. Complete privacy, security, backup, and recovery work.
10. Pilot with authorised users and fix issues before production launch.

## 15. Decisions still requiring owner/school confirmation

- Final product/portal name and logo.
- Hosting, backend, database, and authentication provider.
- Whether demo access is time-limited by a standard duration or set individually.
- Which roles are included in every prospect access package by default.
- Contact form destination email and confirmation of the Web3Forms credential type.
- Payment gateway and notification provider.
- Final school-specific fees, entrance cutoffs, calendars, policies, and discount approval.
- Support hours, maintenance terms, and client data ownership/exit process.

## 16. Acceptance criteria for the owner dashboard and demo system

The owner dashboard/demo system is not complete until:
- A non-owner cannot access any owner dashboard page or owner API, even with a guessed URL.
- A school administrator cannot create or promote a platform owner.
- The owner can create a prospect workspace and separate role accounts.
- Each role sees only its permitted demo functions and records.
- One prospect cannot access another prospect's workspace.
- Demo access can be expired, suspended, revoked, and renewed.
- Reset restores the approved fictional dataset without touching other workspaces.
- No demo operation can trigger a real payment or expose real school data.
- Owner actions are auditable.
- Access requests reach the designated CleverBright inbox and can be reviewed by the owner.
