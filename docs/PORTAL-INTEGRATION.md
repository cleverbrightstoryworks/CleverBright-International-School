# Secure Portal Access Integration

## What is connected in source

The public school website links to `portal-access.html`. That page uses the Supabase browser client with the publishable key only. It supports:

1. Signing in to an account invited by CleverBright.
2. Setting or updating the participant's password after accepting the invitation link.
3. Submitting a role-specific access code to the Control Centre with the signed-in user's bearer token.
4. Displaying a confirmation after the Control Centre validates the invitation, account, role, package and isolated school tenant.\n5. Loading an authenticated role-based workspace shell from a separate session endpoint; only the signed-in user's active workspace assignments are returned.

The Control Centre database stores only a hash of the raw code. Its redemption function verifies that the authenticated Supabase user ID and email match the invitation created by the platform owner. The browser never receives the service-role key.

## Public browser configuration

Edit `assets/portal-config.js`:

- `supabaseUrl`: Supabase Project URL.
- `supabasePublishableKey`: Supabase publishable key (or legacy anon key). This is intended for browser use; database security must come from RLS and server-side authorization.
- `controlCentreUrl`: deployed base URL of the CleverBright Control Centre, without a trailing slash.

Never put a Supabase service-role key, database password, or other privileged secret in this file.

## Control Centre configuration

Set the following server-side environment variables in the Control Centre deployment:

- `NEXT_PUBLIC_SUPABASE_URL`: same Supabase project URL.
- `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`: same publishable key.
- `SUPABASE_SERVICE_ROLE_KEY`: service-role key, server-side only.
- `SCHOOL_PORTAL_URL`: `https://cleverbrightstoryworks.github.io/CleverBright-International-School`.

Apply migrations 001 through 005 in numeric order. Migration 005 adds the GitHub Pages origin to the registered portal's CORS allowlist and creates the invitation-to-account binding table.

## Supabase Auth settings

- Disable public sign-ups.
- Set the Supabase Site URL to the school website.
- Add the exact portal access page URL to the allowed redirect URLs:
  `https://cleverbrightstoryworks.github.io/CleverBright-International-School/portal-access.html`.
- Configure the email invitation template and SMTP/email delivery.
- Confirm that invitation links return to the portal access page.

## Current limitations

This is the access and identity bridge, not the completed school management portal. It confirms tenant membership but does not yet load operational dashboards or school records. Role enforcement for every future data operation must continue to be performed by database RLS and server-side APIs. Do not use real student, parent, staff or payment data in this demonstration.

## End-to-end test checklist

1. Apply all five migrations to the dedicated Supabase project.
2. Configure the Control Centre deployment and the three public values in `assets/portal-config.js`.
3. Create a prospect and an active demo workspace in the owner dashboard.
4. Create one access package containing exactly one role. Set its activation limit to cover the intended invited participant(s).
5. Invite a test email address for that same role.
6. Open the invitation email on the invited account, accept it, and set a password.
7. Sign in at `portal-access.html`, choose the invited role, and redeem the matching one-time code.
8. Confirm the response reports the assigned role and tenant reference.
9. Try the same code from a different authenticated account; it must be rejected.
10. Suspend or revoke the package/workspace and verify the school membership is no longer active.\n11. Let a package expire and verify the session endpoint and school RLS membership helpers deny further access.

Do not invite external prospects until these tests pass and the deployed endpoints are confirmed.
