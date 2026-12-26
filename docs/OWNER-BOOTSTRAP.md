# First Platform Owner Bootstrap

The platform owner registry is intentionally not self-service. A school account cannot promote itself to platform-owner status.

## Prerequisites

1. Provision the Supabase project for this repository.
2. Apply migrations 0001–0007 in order from `application/supabase/migrations/`.
3. Create the intended owner login in Supabase Authentication using the dashboard's user invitation flow.
4. Verify the email address and confirm that the invited account is the correct platform owner.

## Register the first owner

In the Supabase SQL Editor, locate the newly created account's UUID in Authentication → Users, then run the statement below after replacing the placeholder with that UUID:

```sql
insert into public.platform_owners (auth_user_id)
values ('REPLACE-WITH-AUTH-USER-UUID');
```

The `status` defaults to `active`. Set `NEXT_PUBLIC_SITE_URL` to the canonical application origin and add that origin's `/auth/callback` route to Supabase Authentication's allowed redirect URLs. The owner can then sign in at `/login`; the server checks the registry before rendering `/control`.

## Important safeguards

- Never put a service-role key in browser code, source control, screenshots or public issue comments.
- Do not add school staff, parents, students or prospect users to `platform_owners`.
- Do not expose the SQL Editor or project owner credentials to school users.
- Keep at least one securely controlled recovery path for the owner account.
- If the owner account must be replaced, use a controlled database operation and preserve the audit trail.

This bootstrap procedure is a one-time administrative operation. A user interface for granting/revoking additional platform operators should only be built with explicit approval and multi-factor protection.
