-- Migration 0021: minimise institution-member profile and role column exposure.
-- Keep existing institution-member row visibility, but remove direct access to
-- account identifiers and private contact data. No application workflow currently
-- requires these columns from the authenticated browser client.

revoke select on public.user_profiles from authenticated;
revoke select on public.role_assignments from authenticated;

-- Approved directory/profile projection. Private account linkage and contact
-- information remain unavailable through direct PostgREST table queries.
grant select (id, institution_id, display_name, status, created_at)
  on public.user_profiles to authenticated;

-- Role and scope metadata are needed for institution-level administration and
-- directory display. This does not expose auth user IDs or private contact data.
grant select (
  id, institution_id, user_profile_id, role, campus_id, division_id, status, created_at
) on public.role_assignments to authenticated;

comment on table public.user_profiles is
  'Authenticated members may read approved directory columns only; auth_user_id and phone are not directly selectable.';
comment on table public.role_assignments is
  'Authenticated members may read role/scope metadata only; full table SELECT is not granted.';
