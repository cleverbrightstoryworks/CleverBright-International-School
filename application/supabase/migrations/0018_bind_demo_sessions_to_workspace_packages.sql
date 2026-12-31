-- Migration 0018: bind demo sessions and telemetry to the participant's own
-- active package for the same workspace and owner-assigned role.

create or replace function public.demo_participant_has_active_workspace_package(
  p_participant_id uuid,
  p_workspace_id uuid,
  p_demo_role text
)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
set row_security = off
as $function$
  select exists (
    select 1
    from public.demo_account_links dal
    join public.demo_access_packages dap on dap.id = dal.package_id
    where dal.participant_id = p_participant_id
      and dap.demo_workspace_id = p_workspace_id
      and dap.demo_role = p_demo_role
      and dap.revoked_at is null
      and dap.starts_at <= now()
      and dap.expires_at > now()
  );
$function$;

revoke all on function public.demo_participant_has_active_workspace_package(uuid, uuid, text)
  from public, anon, authenticated;

create or replace function public.start_demo_session(
  p_workspace_id uuid,
  p_application_key text
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  current_user_id uuid := (select auth.uid());
  participant_row public.demo_participants%rowtype;
  workspace_row public.demo_workspaces%rowtype;
  application_row public.demo_applications%rowtype;
  session_id uuid;
  session_limit integer;
  active_sessions integer;
begin
  if current_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;

  select dp.* into participant_row
  from public.demo_participants dp
  where dp.demo_workspace_id = p_workspace_id
    and dp.auth_user_id = current_user_id
    and dp.status = 'active'
  for update;

  if not found then
    raise exception 'participant_not_authorized' using errcode = '42501';
  end if;

  if not public.demo_participant_has_active_workspace_package(
    participant_row.id, participant_row.demo_workspace_id, participant_row.demo_role
  ) then
    raise exception 'access_package_unavailable' using errcode = '42501';
  end if;

  select dw.* into workspace_row
  from public.demo_workspaces dw
  where dw.id = p_workspace_id
  for update;

  if not found or workspace_row.status <> 'active'
     or workspace_row.starts_at > now() or workspace_row.expires_at <= now() then
    raise exception 'demo_workspace_unavailable' using errcode = '42501';
  end if;

  select da.* into application_row
  from public.demo_applications da
  join public.demo_workspace_applications dwa
    on dwa.demo_application_id = da.id
  where dwa.demo_workspace_id = p_workspace_id
    and dwa.enabled = true
    and da.status = 'active'
    and da.application_key = p_application_key;

  if not found then
    raise exception 'application_not_enabled' using errcode = '42501';
  end if;

  select min(dap.max_concurrent_sessions) into session_limit
  from public.demo_account_links dal
  join public.demo_access_packages dap on dap.id = dal.package_id
  where dal.participant_id = participant_row.id
    and dap.demo_workspace_id = participant_row.demo_workspace_id
    and dap.demo_role = participant_row.demo_role
    and dap.revoked_at is null
    and dap.starts_at <= now()
    and dap.expires_at > now();

  select count(*) into active_sessions
  from public.demo_sessions ds
  where ds.demo_workspace_id = p_workspace_id
    and ds.status = 'active'
    and ds.ended_at is null;

  if session_limit is not null and active_sessions >= session_limit then
    raise exception 'concurrent_session_limit_reached' using errcode = '42501';
  end if;

  insert into public.demo_sessions (
    demo_workspace_id, participant_id, demo_application_id
  ) values (
    p_workspace_id, participant_row.id, application_row.id
  ) returning id into session_id;

  insert into public.demo_usage_events (
    demo_workspace_id, session_id, participant_id,
    demo_application_id, event_type, feature_key
  ) values (
    p_workspace_id, session_id, participant_row.id,
    application_row.id, 'session_started', p_application_key
  );

  return session_id;
end;
$$;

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
  participant_role text;
  added_seconds integer;
begin
  select ds.* into session_row
  from public.demo_sessions ds
  where ds.id = p_session_id
    and ds.status = 'active'
    and ds.ended_at is null
  for update;
  if not found then raise exception 'session_unavailable' using errcode = '42501'; end if;

  select dp.auth_user_id, dp.demo_role
  into participant_auth_id, participant_role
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
      and dw.status = 'active'
      and dw.starts_at <= now()
      and dw.expires_at > now()
  ) or not public.demo_participant_has_active_workspace_package(
    session_row.participant_id, session_row.demo_workspace_id, participant_role
  ) then
    raise exception 'demo_access_unavailable' using errcode = '42501';
  end if;

  added_seconds := greatest(0, least(90,
    floor(extract(epoch from (now() - session_row.last_activity_at)))::integer));

  update public.demo_sessions
  set last_activity_at = now(),
      active_seconds = active_seconds + added_seconds
  where id = p_session_id;

  insert into public.demo_usage_events (
    demo_workspace_id, session_id, participant_id,
    demo_application_id, event_type, feature_key
  ) values (
    session_row.demo_workspace_id, session_row.id, session_row.participant_id,
    session_row.demo_application_id, 'heartbeat', left(p_feature_key, 120)
  );

  return added_seconds;
end;
$$;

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
  participant_role text;
begin
  select ds.* into session_row
  from public.demo_sessions ds
  where ds.id = p_session_id
    and ds.status = 'active'
    and ds.ended_at is null
  for update;
  if not found then raise exception 'session_unavailable' using errcode = '42501'; end if;

  select dp.auth_user_id, dp.demo_role
  into participant_auth_id, participant_role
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
      and dw.status = 'active'
      and dw.starts_at <= now()
      and dw.expires_at > now()
  ) or not public.demo_participant_has_active_workspace_package(
    session_row.participant_id, session_row.demo_workspace_id, participant_role
  ) then
    raise exception 'demo_access_unavailable' using errcode = '42501';
  end if;

  insert into public.demo_usage_events (
    demo_workspace_id, session_id, participant_id,
    demo_application_id, event_type, feature_key
  ) values (
    session_row.demo_workspace_id, session_row.id, session_row.participant_id,
    session_row.demo_application_id, 'page_viewed', left(p_feature_key, 120)
  );
end;
$$;

revoke all on function public.start_demo_session(uuid, text) from public, anon;
grant execute on function public.start_demo_session(uuid, text) to authenticated;
revoke all on function public.record_demo_heartbeat(uuid, text) from public, anon;
grant execute on function public.record_demo_heartbeat(uuid, text) to authenticated;
revoke all on function public.record_demo_page_view(uuid, text) from public, anon;
grant execute on function public.record_demo_page_view(uuid, text) to authenticated;
