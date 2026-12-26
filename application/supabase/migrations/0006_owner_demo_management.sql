-- Migration 0006: owner demo inventory, renewal and revocation controls.

create or replace function public.list_demo_access_packages()
returns table (
  package_id uuid,
  workspace_id uuid,
  prospect_id uuid,
  school_name text,
  package_label text,
  package_expires_at timestamptz,
  activation_count integer,
  max_activations integer,
  max_concurrent_sessions integer,
  revoked_at timestamptz,
  workspace_status text,
  participant_count bigint,
  active_minutes numeric,
  last_activity_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
begin
  if not public.is_platform_owner() then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  return query
  select dap.id, dw.id, p.id, p.school_name, dap.label, dap.expires_at,
    dap.activation_count, dap.max_activations, dap.max_concurrent_sessions,
    dap.revoked_at, dw.status,
    (select count(*) from public.demo_account_links dal
      join public.demo_participants dp on dp.id = dal.participant_id
      where dal.package_id = dap.id and dp.status = 'active'),
    coalesce((select round(sum(ds.active_seconds)::numeric / 60, 1)
      from public.demo_sessions ds
      where ds.demo_workspace_id = dw.id), 0),
    (select max(ds.last_activity_at) from public.demo_sessions ds where ds.demo_workspace_id = dw.id)
  from public.demo_access_packages dap
  join public.demo_workspaces dw on dw.id = dap.demo_workspace_id
  join public.prospects p on p.id = dw.prospect_id
  order by dap.created_at desc;
end;
$$;

create or replace function public.renew_demo_access_package(
  p_package_id uuid,
  p_new_code_hash text,
  p_package_label text,
  p_expires_at timestamptz,
  p_max_activations integer,
  p_max_concurrent_sessions integer
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  owner_id uuid;
  old_package public.demo_access_packages%rowtype;
  workspace_row public.demo_workspaces%rowtype;
  active_participants integer;
  new_package_id uuid;
begin
  select po.id into owner_id from public.platform_owners po
  where po.auth_user_id = (select auth.uid()) and po.status = 'active' limit 1;
  if owner_id is null then raise exception 'not_authorized' using errcode = '42501'; end if;

  if coalesce(p_new_code_hash, '') !~ '^[a-f0-9]{64}$' then
    raise exception 'invalid_code_hash' using errcode = '22023';
  end if;
  if p_package_label is null or length(trim(p_package_label)) not between 2 and 100 then
    raise exception 'invalid_package_label' using errcode = '22023';
  end if;
  if p_expires_at <= now() or p_expires_at > now() + interval '90 days' then
    raise exception 'invalid_expiry' using errcode = '22023';
  end if;
  if p_max_activations not between 1 and 100 or p_max_concurrent_sessions not between 1 and 50 then
    raise exception 'invalid_limits' using errcode = '22023';
  end if;

  select * into old_package from public.demo_access_packages
  where id = p_package_id for update;
  if not found then raise exception 'package_not_found' using errcode = 'P0002'; end if;
  if old_package.revoked_at is not null then
    raise exception 'revoked_package_cannot_be_renewed' using errcode = '42501';
  end if;

  select * into workspace_row from public.demo_workspaces
  where id = old_package.demo_workspace_id for update;
  if not found or workspace_row.status in ('revoked', 'archived') then
    raise exception 'workspace_unavailable' using errcode = '42501';
  end if;

  select count(*) into active_participants
  from public.demo_account_links dal
  join public.demo_participants dp on dp.id = dal.participant_id
  where dal.package_id = old_package.id and dp.status = 'active';

  if p_max_activations < active_participants then
    raise exception 'activation_limit_below_current_usage' using errcode = '22023';
  end if;

  update public.demo_access_packages set revoked_at = now() where id = old_package.id;

  insert into public.demo_access_packages (
    demo_workspace_id, label, code_hash, starts_at, expires_at,
    max_activations, activation_count, max_concurrent_sessions, created_by
  ) values (
    old_package.demo_workspace_id, trim(p_package_label), p_new_code_hash, now(), p_expires_at,
    p_max_activations, active_participants, p_max_concurrent_sessions, owner_id
  ) returning id into new_package_id;

  insert into public.demo_account_links (package_id, participant_id)
  select new_package_id, dal.participant_id
  from public.demo_account_links dal
  join public.demo_participants dp on dp.id = dal.participant_id
  where dal.package_id = old_package.id and dp.status = 'active'
  on conflict (package_id, participant_id) do nothing;

  update public.demo_workspaces
  set status = 'active',
      starts_at = case when starts_at > now() then now() else starts_at end,
      expires_at = p_expires_at,
      max_activations = p_max_activations,
      activation_count = active_participants
  where id = workspace_row.id;

  insert into public.platform_audit_events (
    actor_owner_id, action, target_type, target_id, metadata
  ) values (
    owner_id, 'demo.access_renewed', 'demo_access_package', new_package_id,
    jsonb_build_object('previous_package_id', old_package.id, 'workspace_id', workspace_row.id,
      'expires_at', p_expires_at, 'carried_participants', active_participants)
  );

  return new_package_id;
end;
$$;

revoke all on function public.list_demo_access_packages() from public, anon;
grant execute on function public.list_demo_access_packages() to authenticated;
revoke all on function public.renew_demo_access_package(uuid, text, text, timestamptz, integer, integer) from public, anon;
grant execute on function public.renew_demo_access_package(uuid, text, text, timestamptz, integer, integer) to authenticated;

create or replace function public.revoke_demo_access_package(p_package_id uuid)
returns void
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  owner_id uuid;
  package_row public.demo_access_packages%rowtype;
begin
  select po.id into owner_id from public.platform_owners po
  where po.auth_user_id = (select auth.uid()) and po.status = 'active' limit 1;
  if owner_id is null then raise exception 'not_authorized' using errcode = '42501'; end if;

  select * into package_row from public.demo_access_packages
  where id = p_package_id for update;
  if not found then raise exception 'package_not_found' using errcode = 'P0002'; end if;
  if package_row.revoked_at is not null then return; end if;

  update public.demo_access_packages set revoked_at = now() where id = p_package_id;

  update public.demo_participants dp set status = 'revoked'
  where exists (select 1 from public.demo_account_links dal
    where dal.package_id = p_package_id and dal.participant_id = dp.id)
    and not exists (
      select 1 from public.demo_account_links other_link
      join public.demo_access_packages other_package on other_package.id = other_link.package_id
      where other_link.participant_id = dp.id
        and other_link.package_id <> p_package_id
        and other_package.revoked_at is null
        and other_package.starts_at <= now()
        and other_package.expires_at > now()
    );

  update public.demo_sessions ds set status = 'revoked', ended_at = coalesce(ended_at, now())
  where ds.status = 'active' and ds.ended_at is null
    and exists (select 1 from public.demo_account_links dal
      where dal.package_id = p_package_id and dal.participant_id = ds.participant_id)
    and exists (select 1 from public.demo_participants dp
      where dp.id = ds.participant_id and dp.status = 'revoked');

  if not exists (
    select 1 from public.demo_access_packages dap
    where dap.demo_workspace_id = package_row.demo_workspace_id
      and dap.revoked_at is null and dap.starts_at <= now() and dap.expires_at > now()
  ) then
    update public.demo_workspaces set status = 'revoked'
    where id = package_row.demo_workspace_id;
  end if;

  insert into public.platform_audit_events (actor_owner_id, action, target_type, target_id, metadata)
  values (owner_id, 'demo.access_revoked', 'demo_access_package', p_package_id,
    jsonb_build_object('workspace_id', package_row.demo_workspace_id));
end;
$$;

revoke all on function public.revoke_demo_access_package(uuid) from public, anon;
grant execute on function public.revoke_demo_access_package(uuid) to authenticated;
