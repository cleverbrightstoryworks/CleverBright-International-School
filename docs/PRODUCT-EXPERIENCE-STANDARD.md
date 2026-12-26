# School Website + Portal: Prospect-Winning Product Standard

## Product promise
CleverBright does not sell a pretty school website or a collection of disconnected screens. It builds a school's digital operating experience: a public-facing website that helps families understand and choose the school, connected to a role-based portal that helps the school run its daily work with less friction and clearer oversight.

The product must make a school prospect recognise practical value within the first few minutes.

## The outcomes a school should immediately understand

### 1. More confident enquiries and admissions
- Present the school's identity, programmes, facilities, admissions requirements, fees and contact routes clearly.
- Make the next step obvious on every relevant page.
- Support an enquiry-to-application journey with status visibility and fewer repeated visits/calls.
- Keep public information editable by authorised school staff.

### 2. One dependable operational picture
- Give authorised leadership a concise view of enrolment, attendance, fee collection, outstanding balances, admissions pipeline and key academic activity.
- Make figures traceable to the underlying records; avoid decorative metrics that do not reconcile.
- Filter by academic year, term, division and campus where appropriate.

### 3. Less repetitive work for staff
- Keep student profiles, class lists, attendance, results, fee records and communication in connected workflows.
- Reduce duplicate data entry through shared records and controlled imports.
- Make tasks role-specific so each staff member sees what they need, not a confusing wall of modules.

### 4. Parents who are better informed
- Let verified parents see only their linked children.
- Provide attendance, timetable, announcements, approved results, invoices and receipts in one place.
- Make school-to-home communication easy to find and understand.
- Never expose another family's information.

### 5. Students who know what to do next
- Present timetable, assignments, learning resources, announcements and approved results in a clear student view.
- Keep the experience usable on a phone and with low bandwidth.
- Avoid showing information before it has been approved for release.

### 6. Financial clarity and accountability
- Support fee structures by division/class/term, invoices, payment records, receipts, balances, concessions and reports.
- Treat payment confirmation as a server-verified event, not a browser success message.
- Keep finance permissions separate from unrelated private student and staff records.
- Do not enable live payment collection until a provider and reconciliation workflow have been selected and tested.

## Prospect experience standard

1. **First impression:** In seconds, a school leader should understand that this is both a professional school website and a connected management portal.
2. **Proof, not promises:** The prospect can explore realistic fictional workflows, not just static feature cards.
3. **Role clarity:** Demonstrate how the same school system changes for proprietor, administrator, principal, teacher, accountant, admissions officer, parent, student and librarian.
4. **Operational realism:** Use believable sample records, statuses, exceptions and reports. Label every record as fictional demo data.
5. **Mobile-first:** The most common tasks must work comfortably on a phone; avoid tiny tables, horizontal overflow and desktop-only controls.
6. **Trust:** Explain who owns the school's data, who controls access, how backups and support work, and what is included in the project.
7. **Honest boundaries:** Never imply a simulated preview is connected to a live school database, real payment gateway, email/SMS provider or real student record.

## Core experience to build

### Public school website
- School identity and value proposition
- Programmes/divisions and campus information
- Admissions requirements and process
- Fee information (school-approved only)
- Facilities, learning approach and school life
- Enquiry/contact and clear calls to action
- Portal sign-in entry point and portal access request path

### Connected school portal
- Role-based home dashboard
- Student information and enrolment
- Admissions pipeline
- Academic year, term, division, campus, class and subject structure
- Attendance
- Timetable and assignments
- Assessments and results with approval/release workflow
- Fees, invoices, receipts and balances
- Parent and student self-service
- Announcements and notifications
- Library catalogue and circulation
- Staff and permissions
- Reports, audit trail and school configuration

## Role outcomes
- **Proprietor:** institution-level performance and accountability.
- **Administrator:** daily operations, records, staff access and configuration.
- **Principal:** academic oversight for assigned divisions/campuses.
- **Teacher:** assigned classes, attendance, assignments and marks.
- **Accountant:** fee schedules, invoices, receipts, balances and reconciliation.
- **Admissions Officer:** enquiries, applications, assessment and admission decisions.
- **Parent/Guardian:** linked children, school updates, attendance, approved results and bills.
- **Student:** personal timetable, tasks, learning resources and approved results.
- **Librarian:** catalogue, loans, returns and overdue items.

## Multi-campus and division model
A campus is a physical location. A division is an educational level such as Nursery, Primary or Secondary. One institution may have multiple campuses and multiple divisions; access is scoped to the user's actual assignment. Do not model Nursery/Primary/Secondary as physical campuses.

## Quality gates
- No fake or hard-coded live metrics in production.
- No role can view another role's restricted data by changing a URL or API request.
- No tenant can access another school's data.
- Parents see only verified linked children.
- Students see only their own records.
- Demo payments and notifications are sandboxed.
- Real student data is prohibited in prospect demos.
- Accessibility: keyboard operation, visible focus, readable contrast, labels, useful empty/error states.
- Performance: compressed images, lazy loading below the fold, minimal blocking scripts.
- Reliability: backups, restoration tests, audit logs, documented support and data export/exit process.

## What makes the offer compelling
The sales demonstration should show a coherent journey:
1. A parent discovers the school and submits an enquiry.
2. Admissions staff review an application and record the decision.
3. An administrator enrols an approved student into a division, campus and class.
4. A teacher records attendance and assessment activity for assigned classes.
5. A parent sees the linked child's approved information.
6. An accountant records or verifies a payment and issues a receipt.
7. The proprietor sees a summary that reconciles with the underlying demo records.

A prospect should be able to test this journey using separate role credentials in an isolated demo workspace. This is the evidence that the portal is useful, not just attractive.

## Current implementation truth
The existing school website is a fictional visual demonstration. The portal and role workflows are being developed in phases. Any preview UI must state when interactions are simulated. Do not claim production readiness until authentication, server-side permissions, tenant isolation, database operations, backup/recovery and security tests are complete.
