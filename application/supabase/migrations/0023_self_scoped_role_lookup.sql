-- Migration 0023: expose only the caller's active role assignments.
-- Direct role-assignment reads are unnecessary for the portal and expose
-- other members' role/scope metadata under the institution-wide member policy.
create or replace function public.get_my_institution_roles()
returns table (
  institution_id uuid,
  role text,
  status text,
  campus_id uuid,
  division_id uuid
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select ra.institution_id, ra.role, ra.status, ra.campus_id, ra.division_id
  from public.role_assignments ra
  join public.user_profiles up
    on up.institution_id = ra.institution_id
   and up.id = ra.user_profile_id
  where up.auth_user_id = (select auth.uid())
    and up.status = 'active'
    and ra.status = 'active';
$$;

revoke select on public.role_assignments from authenticated;
revoke select (
  id, institution_id, user_profile_id, role, campus_id, division_id, status, created_at
) on public.role_assignments from authenticated;

revoke all on function public.get_my_institution_roles() from public, anon;
grant execute on function public.get_my_institution_roles() to authenticated;

comment on function public.get_my_institution_roles() is
  'Returns only the authenticated caller''s active institution role assignments; direct role_assignments table reads are not required by the portal.';
