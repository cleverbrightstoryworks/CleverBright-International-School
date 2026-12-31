-- Migration 0025: distinguish institution-wide roles from campus/division-scoped roles.
-- Subjects have no campus_id. Division-only roles may read the shared (NULL division)
-- catalogue and their own division's entries; campus-bound roles cannot escape scope.
-- Shared catalogue rows remain writable only by institution-global roles.

create or replace function public.has_demo_workspace_division_scope(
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
  select exists (
    select 1
    from public.demo_participants dp
    join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
    join public.institutions i on i.id = dw.institution_id
    join public.demo_account_links dal on dal.participant_id = dp.id
    join public.demo_access_packages dap
      on dap.id = dal.package_id
     and dap.demo_workspace_id = dw.id
     and dap.demo_role = dp.demo_role
     and dap.revoked_at is null
     and dap.starts_at <= now()
     and dap.expires_at > now()
    where dp.auth_user_id = (select auth.uid())
      and dp.status = 'active'
      and dw.institution_id = requested_institution_id
      and dw.status = 'active'
      and dw.starts_at <= now()
      and dw.expires_at > now()
      and i.status = 'active'
      and (allowed_roles is null or dp.demo_role = any(allowed_roles))
      and dap.campus_id is null
      and (
        requested_division_id is null
        or dap.division_id is null
        or dap.division_id = requested_division_id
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
      and (
        dap.division_id is null
        or exists (
          select 1 from public.divisions d
          where d.id = dap.division_id
            and d.institution_id = dw.institution_id
            and d.status = 'active'
        )
      )
  );
$$;

revoke all on function public.has_demo_workspace_division_scope(uuid, uuid, text[]) from public;
grant execute on function public.has_demo_workspace_division_scope(uuid, uuid, text[]) to authenticated;

create or replace function public.has_institution_global_role(
  requested_institution_id uuid,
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
      and ra.campus_id is null
      and ra.division_id is null
      and i.status = 'active'
      and (allowed_roles is null or ra.role = any(allowed_roles))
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
        and ra.campus_id is null
        and i.status = 'active'
        and (allowed_roles is null or ra.role = any(allowed_roles))
        and (ra.division_id is null or ra.division_id = requested_division_id)
    );
$$;

revoke all on function public.has_institution_global_role(uuid, text[]) from public;
grant execute on function public.has_institution_global_role(uuid, text[]) to authenticated;

drop policy if exists subjects_delete on public.subjects;
create policy subjects_delete on public.subjects
for delete to authenticated
using (
  public.has_institution_global_role(institution_id, array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(
    institution_id, division_id, array['proprietor','school_administrator']::text[]
  ))
  or (division_id is not null and public.has_demo_workspace_division_scope(
    institution_id, division_id, array['proprietor','school_administrator']::text[]
  ))
);

drop policy if exists subjects_insert on public.subjects;
create policy subjects_insert on public.subjects
for insert to authenticated
with check (
  public.has_institution_global_role(institution_id, array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(
    institution_id, division_id, array['principal']::text[]
  ))
  or (division_id is not null and public.has_demo_workspace_division_scope(
    institution_id, division_id, array['proprietor','school_administrator','principal']::text[]
  ))
);

drop policy if exists subjects_read on public.subjects;
create policy subjects_read on public.subjects
for select to authenticated
using (
  public.has_institution_global_role(
    institution_id, array['proprietor','school_administrator','principal','teacher']::text[]
  )
  or (division_id is not null and public.has_institution_division_role(
    institution_id, division_id, array['principal','teacher']::text[]
  ))
  or public.has_demo_workspace_division_scope(
    institution_id, division_id, array['proprietor','school_administrator','principal','teacher']::text[]
  )
);

drop policy if exists subjects_update on public.subjects;
create policy subjects_update on public.subjects
for update to authenticated
using (
  public.has_institution_global_role(institution_id, array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(
    institution_id, division_id, array['principal']::text[]
  ))
  or (division_id is not null and public.has_demo_workspace_division_scope(
    institution_id, division_id, array['proprietor','school_administrator','principal']::text[]
  ))
)
with check (
  public.has_institution_global_role(institution_id, array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(
    institution_id, division_id, array['principal']::text[]
  ))
  or (division_id is not null and public.has_demo_workspace_division_scope(
    institution_id, division_id, array['proprietor','school_administrator','principal']::text[]
  ))
);
