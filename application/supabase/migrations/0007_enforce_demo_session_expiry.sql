-- Migration 0007: ensure telemetry stops immediately when a demo package expires or is revoked.

create or replace function public.record_demo_heartbeat(
  p_session_id uuid,
  p_feature_key text default null
)
returns integer
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  current_user_id uuid := (select auth.uid());
  session_row public.demo_sessions%rowtype;
  participant_auth_id uuid;
  added_seconds integer;
  package_valid boolean;
begin
  select ds.* into session_row
  from public.demo_sessions ds
  where ds.id = p_session_id and ds.status = 'active' and ds.ended_at is null
  for update;
  if not found then raise exception 'session_unavailable' using errcode = '42501'; end if;

  select dp.auth_user_id into participant_auth_id
  from public.demo_participants dp
  where dp.id = session_row.participant_id
    and dp.demo_workspace_id = session_row.demo_workspace_id
    and dp.status = 'active';
  if participant_auth_id is distinct from current_user_id then
    raise exception 'session_not_authorized' using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.demo_workspaces dw
    where dw.id = session_row.demo_workspace_id
      and dw.status = 'active' and dw.starts_at <= now() and dw.expires_at > now()
  ) then
    raise exception 'demo_workspace_unavailable' using errcode = '42501';
  end if;

  select exists (
    select 1
    from public.demo_account_links dal
    join public.demo_access_packages dap on dap.id = dal.package_id
    where dal.participant_id = session_row.participant_id
      and dap.revoked_at is null
      and dap.starts_at <= now()
      and dap.expires_at > now()
  ) into package_valid;
  if not package_valid then
    raise exception 'access_package_unavailable' using errcode = '42501';
  end if;

  added_seconds := greatest(0, least(90, floor(extract(epoch from (now() - session_row.last_activity_at)))::integer));

  update public.demo_sessions
  set last_activity_at = now(), active_seconds = active_seconds + added_seconds
  where id = p_session_id;

  insert into public.demo_usage_events (
    demo_workspace_id, session_id, participant_id, demo_application_id, event_type, feature_key
  ) values (
    session_row.demo_workspace_id, session_row.id, session_row.participant_id,
    session_row.demo_application_id, 'heartbeat', left(p_feature_key, 120)
  );

  return added_seconds;
end;
$$;

revoke all on function public.record_demo_heartbeat(uuid, text) from public, anon;
grant execute on function public.record_demo_heartbeat(uuid, text) to authenticated;

create or replace function public.record_demo_page_view(
  p_session_id uuid,
  p_feature_key text
)
returns void
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  current_user_id uuid := (select auth.uid());
  session_row public.demo_sessions%rowtype;
  participant_auth_id uuid;
begin
  select ds.* into session_row from public.demo_sessions ds
  where ds.id = p_session_id and ds.status = 'active' and ds.ended_at is null
  for update;
  if not found then raise exception 'session_unavailable' using errcode = '42501'; end if;

  select dp.auth_user_id into participant_auth_id
  from public.demo_participants dp
  where dp.id = session_row.participant_id
    and dp.demo_workspace_id = session_row.demo_workspace_id
    and dp.status = 'active';
  if participant_auth_id is distinct from current_user_id then
    raise exception 'session_not_authorized' using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.demo_workspaces dw
    where dw.id = session_row.demo_workspace_id and dw.status = 'active'
      and dw.starts_at <= now() and dw.expires_at > now()
  ) or not exists (
    select 1 from public.demo_account_links dal
    join public.demo_access_packages dap on dap.id = dal.package_id
    where dal.participant_id = session_row.participant_id
      and dap.revoked_at is null and dap.starts_at <= now() and dap.expires_at > now()
  ) then
    raise exception 'demo_access_unavailable' using errcode = '42501';
  end if;

  insert into public.demo_usage_events (
    demo_workspace_id, session_id, participant_id, demo_application_id, event_type, feature_key
  ) values (
    session_row.demo_workspace_id, session_row.id, session_row.participant_id,
    session_row.demo_application_id, 'page_viewed', left(p_feature_key, 120)
  );
end;
$$;

revoke all on function public.record_demo_page_view(uuid, text) from public, anon;
grant execute on function public.record_demo_page_view(uuid, text) to authenticated;
