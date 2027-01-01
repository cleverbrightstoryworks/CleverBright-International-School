# Workspace Workflow Authorization Matrix

## Purpose

Record the server-side role gates currently implemented for the admissions, student and academic demonstration workflows. This is a source-code review aid, not a substitute for database RLS enforcement or hosted authenticated-user testing.

## Verified server-action gates

| Workflow | Action | Allowed demonstration roles | Additional checks |
|---|---|---|---|
| Admissions | Create enquiry | proprietor, school_administrator, principal, admissions_officer | Authenticated user; active workspace context; campus/division must belong to the workspace; field validation |
| Admissions | Update enquiry status | proprietor, school_administrator, principal, admissions_officer | Authenticated user; active workspace context; status allowlist; update constrained by enquiry ID and institution ID |
| Students | Create student | proprietor, school_administrator, principal, admissions_officer | Authenticated user; active workspace context; campus/division scope checked; optional linked enquiry must belong to same institution; field validation |
| Students | Update student status | proprietor, school_administrator, principal | Authenticated user; active workspace context; status allowlist; update constrained by student ID and institution ID |
| Academics | Create academic year, term, class, subject, subject assignment, staff, timetable entry | proprietor, school_administrator, principal | Authenticated user; active workspace context; action-specific input and scope checks |
| Academics | Delete class-subject assignment; cancel timetable entry | proprietor, school_administrator | Authenticated user; active workspace context; update/delete constrained by record ID and institution ID |
| Fees | Create/update fee schedules, create invoices, record payments | proprietor, school_administrator, accountant | Authenticated user; active workspace context; money/date/method validation; institution and schedule/student scope checks |

## Student directory visibility

The student module currently allows these roles to view the directory:
- proprietor
- school_administrator
- principal
- teacher
- accountant
- admissions_officer

Student creation is narrower than read access. Student status updates are narrower still. The server actions repeat the role checks and do not rely solely on whether a form is rendered.

## Admissions visibility

The admissions module and both admissions server actions allow:
- proprietor
- school_administrator
- principal
- admissions_officer

Other roles receive a restricted-area response from the module and are redirected by the server action.

## Security boundaries

- Each action resolves the authenticated user and obtains workspace membership through `get_my_demo_workspace_context`.
- The action derives the institution from the verified workspace context rather than trusting a submitted institution ID.
- Campus and division identifiers are checked against the workspace context before inserts.
- Update queries include both the record ID and the context institution ID.
- Database RLS remains the final data-access boundary; application role checks do not replace RLS.
- The SQL regression suite covers tenant and campus/division RLS boundaries separately.

## Known validation and evidence limits

- This matrix is based on source review of the current `main` branch and must be revisited when action role arrays or route visibility rules change.
- Hosted Supabase Auth/JWT staging cases have not been executed; the documented 36-case staging matrix remains pending.
- This review does not establish production readiness.
- Student enrolment dates now use strict calendar-date validation through `isValidEnrollmentDate`, with automated regression coverage for valid dates, leap years, impossible dates and malformed input. Hosted Auth/JWT staging and browser-driven multi-role tests remain separate release gates.
- No browser-driven multi-role workflow test was run as part of this documentation change.

## Review maintenance

When changing workflow permissions:
1. Update the route/module visibility and server-action role gates together.
2. Add or adjust database RLS regression tests where data boundaries change.
3. Update this matrix.
4. Run application and database CI.
5. Execute the relevant hosted Auth/JWT cases in a separate controlled staging project before release.
