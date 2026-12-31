-- Migration 0022: preserve self-service portal lookup without exposing account identifiers.
-- The authenticated browser client receives only the caller's own active profile rows.
create or replace function public.get_my_institution_profiles()
returns table (
  id uuid,
  institution_id uuid,
  display_name text,
  status text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select up.id, up.institution_id, up.display_name, up.status, up.created_at
  from public.user_profiles up
  where up.auth_user_id = (select auth.uid())
    and up.status = 'active';
$$;

revoke all on function public.get_my_institution_profiles() from public, anon;
grant execute on function public.get_my_institution_profiles() to authenticated;

comment on function public.get_my_institution_profiles() is
  'Returns only the authenticated caller''s active institution profiles, without exposing auth_user_id or private contact columns.';
