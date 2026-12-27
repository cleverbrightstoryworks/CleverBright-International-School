# Demo Access, Isolation & Usage Analytics

**Project:** CleverBright International School and future CleverBright demonstration applications  
**Owner:** CleverBright StoryWorks  
**Status:** Approved product direction — initial invitation and redemption foundation implemented; end-to-end deployment and analytics pending  
**Related documents:** [PRODUCT-REQUIREMENTS.md](./PRODUCT-REQUIREMENTS.md), [DATABASE-AND-PERMISSION-ARCHITECTURE.md](./DATABASE-AND-PERMISSION-ARCHITECTURE.md)

## 1. Purpose

CleverBright needs one owner-controlled system for issuing prospect access to interactive demonstrations and reviewing how prospects use those demonstrations. It should be reusable across multiple CleverBright demo applications and repositories.

This monitoring is for legitimate product-demo engagement and usability analysis. Prospects must be told that demo usage is recorded, what categories of activity are collected, and how long records are retained.

## 2. Central architecture

Use one central CleverBright control plane and telemetry service, backed by the selected Supabase/PostgreSQL platform.

- Individual demo repositories contain their own application interface and feature code.
- Each demo application sends approved usage events to a central, authenticated telemetry endpoint.
- The central service validates the access session, prospect workspace, application identity and event schema before accepting an event.
- Usage records are stored centrally in the secured database, not committed to Git repositories.
- The private CleverBright owner dashboard reads these records through owner-authorised server-side operations.
- A prospect can see only their own demo workspace and permitted demo data. A prospect must never see the owner dashboard or another prospect's activity.

A separate GitHub repository may hold the source code for the central control-plane application, shared telemetry client and owner dashboard. It is not the live event database and must not contain prospect activity logs, access codes, credentials or private analytics exports.

## 3. Prospect access packages

An owner creates a prospect record and a dedicated demo workspace. The owner then issues an access package containing:

- A unique prospect/workspace invitation code or secure invitation link.
- One or more role-specific accounts, as appropriate for the demonstration.
- An expiry date and optional maximum number of activations or concurrent sessions.
- A list of enabled demo applications and permitted features.
- A usage policy and visible demo tracking notice.

The owner sends an email invitation through Supabase Auth for a specific role package. The invitation is bound to the resulting Auth user ID and normalized email. After signing in, the participant redeems the role-specific code through the server-side Control Centre endpoint. The database verifies the invited account, role, workspace status, expiry, and activation limits before creating tenant membership. The school website never receives a privileged database key. Codes must be high-entropy, stored as hashes, revocable, and never embedded in public source code.

A prospect access code identifies the prospect workspace; it does not grant unrestricted access to every role or feature. Individual accounts and role assignments remain subject to server-side authorisation.

Where several people from one prospect organisation receive access, they may collaborate inside that prospect's own demo tenant according to their assigned roles. They must not see users or data from any other prospect tenant.

## 4. Limits and owner controls

The owner dashboard should support:

- Set and change package expiry.
- Set maximum activations, named users or concurrent sessions.
- Enable or disable specific demo applications and feature groups.
- Suspend, revoke, renew or extend a package.
- End active sessions when access is revoked, within the application's session invalidation design.
- Reset fictional demo data without affecting any other workspace.
- View package status and recent activity.
- Export a limited activity report where appropriate.

All changes to packages and access permissions must be authorised server-side and recorded in the platform audit log.

## 5. Usage events and session measurement

The system may collect the minimum events needed to understand demo engagement:

- session_started
- application_opened
- page_viewed or module_opened
- feature_used
- heartbeat or equivalent active-session signal
- session_paused / session_resumed
- session_ended
- access_denied

Each event should include, where applicable:

- Event ID and timestamp.
- Prospect workspace ID.
- Demo application ID and version.
- Pseudonymous participant/account ID and assigned demo role.
- Session ID.
- Page/module/feature identifier.
- Event type and limited metadata needed to interpret the event.

Do not collect passwords, authentication tokens, form contents, student personal records, private messages, payment credentials, keystrokes, or unrelated browsing history in analytics events.

### Active time

Do not count an open browser tab as proof that a person is actively using the demonstration. Use a documented inactivity threshold and periodic activity signals. Pause active-time accumulation when the page is hidden or the session is idle, subject to a reasonable and disclosed implementation. Report active time as an estimate, not as perfect proof of attention.

## 6. Owner dashboard reporting

The owner-only dashboard should provide:

- Prospect and access-package overview.
- Total sessions and unique demo participants.
- First and most recent visit.
- Total estimated active time and average active time.
- Most-visited applications, pages, modules and features.
- Feature usage counts.
- Recent session timeline.
- Access expiry, activation and revocation status.
- Filters by prospect, demo application, role and date range.

The dashboard must not expose one prospect's activity to another prospect. The owner dashboard must be protected by server-side owner verification and strong authentication, preferably MFA.

## 7. Cross-application identity and repository model

Every participating demo application registers an application identifier with the central control plane. Each application uses a restricted public client identifier only to identify itself; it must never receive a privileged database key.

The central endpoint verifies a signed or otherwise server-verifiable session credential and derives the workspace and participant identity from trusted claims. It must not trust a workspace ID, role, prospect name or participant ID supplied freely by browser code.

A central repository can contain:
- Owner dashboard application source.
- Telemetry API source.
- Shared, privacy-conscious analytics client.
- Database migration files and RLS policies.
- Tests and integration documentation.

The central Supabase database remains the system of record for prospects, workspaces, packages, sessions and usage events. Each demo repository integrates with the central endpoint using its registered application ID and safe client configuration.

## 8. Privacy, retention and security

- Show a clear notice before a prospect begins using a monitored demo.
- Explain the purpose and categories of activity data collected.
- Collect only feature/page engagement and session-duration signals needed for demo evaluation.
- Do not use covert screen recording, keylogging, microphone, camera or unrelated device surveillance.
- Restrict raw event access to authorised CleverBright owner operations.
- Apply RLS and server-side checks to all prospect and owner data.
- Set a documented retention period and automated deletion or aggregation policy.
- Provide a contact route for privacy questions and applicable data requests.
- Keep secrets in server-side environment variables or a managed secrets store, never in Git.
- Apply rate limits, schema validation, event-size limits and abuse controls to the telemetry endpoint.

The final privacy notice, retention duration and operational policy must be reviewed before external prospects use the monitoring system.

## 9. Acceptance tests

The system is not ready until tests demonstrate:

1. Prospect A cannot open Prospect B's workspace by changing a URL, code, ID or API request.
2. A prospect code cannot be used after expiry or revocation.
3. A prospect cannot access the CleverBright owner dashboard or owner APIs.
4. One demo application's public client identifier cannot impersonate another prospect or forge a trusted session.
5. Events are attributed to the authenticated workspace and participant, not browser-supplied identity fields.
6. A prospect cannot read, edit or delete another prospect's analytics events.
7. The owner dashboard can filter and report activity across all registered demo applications.
8. An inactive tab does not accumulate unlimited active time.
9. Analytics payloads reject secrets and disallowed personal data.
10. Deleting or resetting one demo workspace does not affect another workspace or production data.
11. Revoking a package invalidates its active sessions according to the documented session policy.
12. Access and owner actions are audited without logging secrets.

## 10. Implementation sequence

1. Build the central control-plane schema: prospects, applications, demo workspaces, access packages, participants, sessions and usage events.
2. Implement secure code redemption and authenticated session issuance.
3. Implement workspace isolation and owner-only server operations.
4. Build the telemetry endpoint and shared client integration.
5. Add event collection and active-time measurement to the school portal.
6. Build owner dashboard reports and filters.
7. Add other CleverBright demo applications by registering their application IDs and integrating the shared client.
8. Complete isolation, privacy, expiry and analytics tests before inviting external prospects.

The selected shared Supabase/PostgreSQL and Next.js baseline applies. A separate repository for central application source may be created, but activity records remain in the secured central database.
