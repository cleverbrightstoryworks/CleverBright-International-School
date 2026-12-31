-- Migration 0024: validate active campus and division scope in institution role helpers.
-- A valid membership must not authorize access to inactive or foreign scope IDs.

create or replace function public.has_institution_scope(
  requested_institution_id uuid,
  requested_campus_id uuid,
  requested_division_id uuid,
  allowed_roles text[] default null
)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select exists (
    select 1
    from public.user_profiles up
    join public.role_assignments ra
      on ra.institution_id = up.institution_id
     and ra.user_profile_id = up.id
    join public.institutions i on i.id = up.institution_id
    where up.auth_user_id = (select auth.uid())
      and up.institution_id = requested_institution_id
      and up.status = 'active'
      and ra.status = 'active'
      and i.status = 'active'
      and (allowed_roles is null or ra.role = any(allowed_roles))
      and (ra.campus_id is null or ra.campus_id = requested_campus_id)
      and (ra.division_id is null or ra.division_id = requested_division_id)
      and (
        requested_campus_id is null
        or exists (
          select 1 from public.campuses c
          where c.id = requested_campus_id
            and c.institution_id = requested_institution_id
            and c.status = 'active'
        )
      )
      and (
        requested_division_id is null
        or exists (
          select 1 from public.divisions d
          where d.id = requested_division_id
            and d.institution_id = requested_institution_id
            and d.status = 'active'
        )
      )
  );
$$;

create or replace function public.has_institution_division_role(
  requested_institution_id uuid,
  requested_division_id uuid,
  allowed_roles text[] default null
)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select requested_division_id is not null
    and exists (
      select 1
      from public.user_profiles up
      join public.role_assignments ra
        on ra.institution_id = up.institution_id
       and ra.user_profile_id = up.id
      join public.institutions i on i.id = up.institution_id
      join public.divisions d
        on d.id = requested_division_id
       and d.institution_id = requested_institution_id
       and d.status = 'active'
      where up.auth_user_id = (select auth.uid())
        and up.institution_id = requested_institution_id
        and up.status = 'active'
        and ra.status = 'active'
        and i.status = 'active'
        and (allowed_roles is null or ra.role = any(allowed_roles))
        and (ra.division_id is null or ra.division_id = requested_division_id)
    );
$$;

revoke all on function public.has_institution_scope(uuid, uuid, uuid, text[]) from public;
revoke all on function public.has_institution_division_role(uuid, uuid, text[]) from public;
grant execute on function public.has_institution_scope(uuid, uuid, uuid, text[]) to authenticated;
grant execute on function public.has_institution_division_role(uuid, uuid, text[]) to authenticated;
