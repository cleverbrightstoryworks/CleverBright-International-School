-- Migration 0016: bind all demo scope and context helpers to a package
-- that belongs to the participant's own workspace and carries the assigned role.

create or replace function public.has_demo_workspace_division_scope(
  requested_institution_id uuid,
  requested_division_id uuid,
  allowed_roles text[] default null
)
returns boolean
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $function$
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
      and dw.starts_at <= now() and dw.expires_at > now()
      and i.status = 'active'
      and (allowed_roles is null or dp.demo_role = any(allowed_roles))
      and (requested_division_id is null or dap.division_id is null or dap.division_id = requested_division_id)
      and (dap.division_id is null or exists (
        select 1 from public.divisions d
        where d.id = dap.division_id
          and d.institution_id = dw.institution_id
          and d.status = 'active'
      ))
  );
$function$;

create or replace function public.has_demo_workspace_global_role(
  requested_institution_id uuid,
  allowed_roles text[] default null
)
returns boolean
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $function$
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
      and dw.starts_at <= now() and dw.expires_at > now()
      and i.status = 'active'
      and (allowed_roles is null or dp.demo_role = any(allowed_roles))
      and dap.campus_id is null and dap.division_id is null
  );
$function$;

create or replace function public.has_demo_workspace_scope(
  requested_institution_id uuid,
  requested_campus_id uuid,
  requested_division_id uuid,
  allowed_roles text[] default null
)
returns boolean
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $function$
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
      and dw.starts_at <= now() and dw.expires_at > now()
      and i.status = 'active'
      and (allowed_roles is null or dp.demo_role = any(allowed_roles))
      and (dap.campus_id is null or dap.campus_id = requested_campus_id)
      and (dap.division_id is null or dap.division_id = requested_division_id)
      and (dap.campus_id is null or exists (
        select 1 from public.campuses c
        where c.id = dap.campus_id
          and c.institution_id = dw.institution_id
          and c.status = 'active'
      ))
      and (dap.division_id is null or exists (
        select 1 from public.divisions d
        where d.id = dap.division_id
          and d.institution_id = dw.institution_id
          and d.status = 'active'
      ))
  );
$function$;

create or replace function public.get_my_demo_workspace_context(p_workspace_id uuid)
returns table(institution_id uuid, participant_role text, campuses jsonb, divisions jsonb)
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $function$
  select i.id, dp.demo_role,
    coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name)
      from public.campuses c where c.institution_id = i.id and c.status = 'active'
        and (dap.campus_id is null or c.id = dap.campus_id)), '[]'::jsonb),
    coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name) order by d.name)
      from public.divisions d where d.institution_id = i.id and d.status = 'active'
        and (dap.division_id is null or d.id = dap.division_id)), '[]'::jsonb)
  from public.demo_participants dp
  join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
  join public.institutions i on i.id = dw.institution_id
  join lateral (
    select package_row.* from public.demo_account_links dal
    join public.demo_access_packages package_row
      on package_row.id = dal.package_id
     and package_row.demo_workspace_id = dw.id
     and package_row.demo_role = dp.demo_role
     and package_row.revoked_at is null
     and package_row.starts_at <= now()
     and package_row.expires_at > now()
    where dal.participant_id = dp.id
    order by package_row.created_at desc limit 1
  ) dap on true
  where dp.demo_workspace_id = p_workspace_id
    and dp.auth_user_id = (select auth.uid())
    and dp.status = 'active'
    and dw.status = 'active'
    and dw.starts_at <= now() and dw.expires_at > now()
    and i.status = 'active';
$function$;

create or replace function public.get_my_demo_workspaces()
returns table(
  workspace_id uuid,
  institution_name text,
  display_label text,
  demo_role text,
  expires_at timestamptz,
  divisions text[],
  campuses text[]
)
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $function$
  select dw.id, i.name, dp.display_label, dp.demo_role, dw.expires_at,
    coalesce((select array_agg(d.name order by d.name) from public.divisions d
      where d.institution_id = i.id and d.status = 'active'
        and (dap.division_id is null or d.id = dap.division_id)), '{}'::text[]),
    coalesce((select array_agg(c.name order by c.name) from public.campuses c
      where c.institution_id = i.id and c.status = 'active'
        and (dap.campus_id is null or c.id = dap.campus_id)), '{}'::text[])
  from public.demo_participants dp
  join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
  join public.institutions i on i.id = dw.institution_id
  join lateral (
    select package_row.* from public.demo_account_links dal
    join public.demo_access_packages package_row
      on package_row.id = dal.package_id
     and package_row.demo_workspace_id = dw.id
     and package_row.demo_role = dp.demo_role
     and package_row.revoked_at is null
     and package_row.starts_at <= now()
     and package_row.expires_at > now()
    where dal.participant_id = dp.id
    order by package_row.created_at desc limit 1
  ) dap on true
  where dp.auth_user_id = (select auth.uid())
    and dp.status = 'active'
    and dw.status = 'active'
    and dw.starts_at <= now() and dw.expires_at > now()
    and i.status = 'active';
$function$;

revoke all on function public.has_demo_workspace_division_scope(uuid, uuid, text[]) from public, anon;
grant execute on function public.has_demo_workspace_division_scope(uuid, uuid, text[]) to authenticated;
revoke all on function public.has_demo_workspace_global_role(uuid, text[]) from public, anon;
grant execute on function public.has_demo_workspace_global_role(uuid, text[]) to authenticated;
revoke all on function public.has_demo_workspace_scope(uuid, uuid, uuid, text[]) from public, anon;
grant execute on function public.has_demo_workspace_scope(uuid, uuid, uuid, text[]) to authenticated;
revoke all on function public.get_my_demo_workspace_context(uuid) from public, anon;
grant execute on function public.get_my_demo_workspace_context(uuid) to authenticated;
revoke all on function public.get_my_demo_workspaces() from public, anon;
grant execute on function public.get_my_demo_workspaces() to authenticated;
