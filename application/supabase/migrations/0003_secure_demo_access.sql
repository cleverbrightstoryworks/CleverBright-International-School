-- Migration 0003: secure demo provisioning and access-code redemption.
-- Codes are generated and hashed by the trusted server. Raw codes are never stored.
-- Both RPCs execute atomically and are callable only by authenticated users.

create or replace function public.provision_demo_workspace(
  p_prospect_id uuid,
  p_institution_slug text,
  p_code_hash text,
  p_package_label text,
  p_expires_at timestamptz,
  p_max_activations integer,
  p_max_concurrent_sessions integer
)
returns table (workspace_id uuid, package_id uuid, institution_id uuid)
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  owner_id uuid;
  prospect_row public.prospects%rowtype;
  new_institution_id uuid;
  new_workspace_id uuid;
  new_package_id uuid;
  clean_slug text;
begin
  select po.id into owner_id
  from public.platform_owners po
  where po.auth_user_id = (select auth.uid())
    and po.status = 'active'
  limit 1;

  if owner_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if p_code_hash !~ '^[a-f0-9]{64}$' then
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

  clean_slug := lower(regexp_replace(coalesce(p_institution_slug, ''), '[^a-z0-9-]+', '-', 'g'));
  clean_slug := trim(both '-' from clean_slug);
  if length(clean_slug) < 3 or length(clean_slug) > 60 then
    raise exception 'invalid_slug' using errcode = '22023';
  end if;

  select * into prospect_row
  from public.prospects
  where id = p_prospect_id
  for update;

  if not found then
    raise exception 'prospect_not_found' using errcode = 'P0002';
  end if;

  if exists (select 1 from public.demo_workspaces where prospect_id = p_prospect_id and status not in ('revoked', 'archived', 'expired')) then
    raise exception 'prospect_already_has_workspace' using errcode = '23505';
  end if;

  insert into public.institutions (name, slug, environment, status)
  values (prospect_row.school_name, clean_slug, 'demo', 'active')
  returning id into new_institution_id;

  insert into public.divisions (institution_id, name, code)
  values
    (new_institution_id, 'Nursery', 'NURSERY'),
    (new_institution_id, 'Primary', 'PRIMARY'),
    (new_institution_id, 'Secondary', 'SECONDARY');

  insert into public.campuses (institution_id, name, code)
  values (new_institution_id, 'Main Campus', 'MAIN');

  insert into public.demo_workspaces (
    institution_id, prospect_id, status, starts_at, expires_at,
    max_activations, created_by
  )
  values (
    new_institution_id, p_prospect_id, 'active', now(), p_expires_at,
    p_max_activations, owner_id
  )
  returning id into new_workspace_id;

  insert into public.demo_access_packages (
    demo_workspace_id, label, code_hash, starts_at, expires_at,
    max_activations, max_concurrent_sessions, created_by
  )
  values (
    new_workspace_id, trim(p_package_label), p_code_hash, now(), p_expires_at,
    p_max_activations, p_max_concurrent_sessions, owner_id
  )
  returning id into new_package_id;

  update public.prospects set status = 'demo_issued' where id = p_prospect_id;

  insert into public.platform_audit_events (
    actor_owner_id, action, target_type, target_id, metadata
  ) values (
    owner_id, 'demo.workspace_provisioned', 'demo_workspace', new_workspace_id,
    jsonb_build_object(
      'prospect_id', p_prospect_id,
      'package_id', new_package_id,
      'expires_at', p_expires_at,
      'max_activations', p_max_activations,
      'max_concurrent_sessions', p_max_concurrent_sessions
    )
  );

  return query select new_workspace_id, new_package_id, new_institution_id;
end;
$$;

create or replace function public.redeem_demo_access_code(
  p_code_hash text,
  p_display_label text,
  p_demo_role text
)
returns table (workspace_id uuid, participant_id uuid)
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  current_user_id uuid := (select auth.uid());
  package_row public.demo_access_packages%rowtype;
  workspace_row public.demo_workspaces%rowtype;
  participant_row_id uuid;
begin
  if current_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;
  if p_code_hash !~ '^[a-f0-9]{64}$' then
    raise exception 'invalid_access_code' using errcode = '22023';
  end if;
  if p_display_label is null or length(trim(p_display_label)) not between 2 and 100 then
    raise exception 'invalid_display_label' using errcode = '22023';
  end if;
  if p_demo_role not in ('proprietor','school_administrator','principal','teacher','accountant','admissions_officer','parent','student','librarian') then
    raise exception 'invalid_demo_role' using errcode = '22023';
  end if;

  select dap.* into package_row
  from public.demo_access_packages dap
  where dap.code_hash = p_code_hash
  for update;

  if not found or package_row.revoked_at is not null
     or package_row.starts_at > now() or package_row.expires_at <= now() then
    raise exception 'access_code_unavailable' using errcode = '42501';
  end if;

  select dw.* into workspace_row
  from public.demo_workspaces dw
  where dw.id = package_row.demo_workspace_id
  for update;

  if not found or workspace_row.status <> 'active'
     or workspace_row.starts_at > now() or workspace_row.expires_at <= now() then
    raise exception 'demo_workspace_unavailable' using errcode = '42501';
  end if;

  if exists (
    select 1 from public.demo_participants dp
    where dp.demo_workspace_id = workspace_row.id
      and dp.auth_user_id = current_user_id
      and dp.status = 'active'
  ) then
    raise exception 'already_enrolled' using errcode = '23505';
  end if;

  if package_row.max_activations is not null
     and package_row.activation_count >= package_row.max_activations then
    raise exception 'activation_limit_reached' using errcode = '42501';
  end if;

  if workspace_row.max_activations is not null
     and workspace_row.activation_count >= workspace_row.max_activations then
    raise exception 'workspace_activation_limit_reached' using errcode = '42501';
  end if;

  insert into public.demo_participants (
    demo_workspace_id, auth_user_id, display_label, demo_role
  ) values (
    workspace_row.id, current_user_id, trim(p_display_label), p_demo_role
  )
  returning id into participant_row_id;

  insert into public.demo_account_links (package_id, participant_id)
  values (package_row.id, participant_row_id);

  update public.demo_access_packages
  set activation_count = activation_count + 1
  where id = package_row.id;

  update public.demo_workspaces
  set activation_count = activation_count + 1
  where id = workspace_row.id;

  insert into public.platform_audit_events (
    action, target_type, target_id, metadata
  ) values (
    'demo.access_redeemed', 'demo_participant', participant_row_id,
    jsonb_build_object('workspace_id', workspace_row.id, 'role', p_demo_role)
  );

  return query select workspace_row.id, participant_row_id;
end;
$$;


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
  package_valid boolean;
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

  select min(dap.max_concurrent_sessions),
         bool_or(dap.revoked_at is null and dap.starts_at <= now() and dap.expires_at > now())
    into session_limit, package_valid
  from public.demo_account_links dal
  join public.demo_access_packages dap on dap.id = dal.package_id
  where dal.participant_id = participant_row.id;

  if coalesce(package_valid, false) is false then
    raise exception 'access_package_unavailable' using errcode = '42501';
  end if;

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
  added_seconds integer;
begin
  select ds.* into session_row
  from public.demo_sessions ds
  where ds.id = p_session_id
    and ds.status = 'active'
    and ds.ended_at is null
  for update;

  if not found then
    raise exception 'session_unavailable' using errcode = '42501';
  end if;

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
      and dw.status = 'active'
      and dw.expires_at > now()
      and dw.starts_at <= now()
  ) then
    raise exception 'demo_workspace_unavailable' using errcode = '42501';
  end if;

  added_seconds := greatest(0, least(90, floor(extract(epoch from (now() - session_row.last_activity_at)))::integer));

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
  select po.id into owner_id
  from public.platform_owners po
  where po.auth_user_id = (select auth.uid())
    and po.status = 'active'
  limit 1;

  if owner_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select dap.* into package_row
  from public.demo_access_packages dap
  where dap.id = p_package_id
  for update;

  if not found then
    raise exception 'package_not_found' using errcode = 'P0002';
  end if;

  if package_row.revoked_at is not null then
    return;
  end if;

  update public.demo_access_packages
  set revoked_at = now()
  where id = p_package_id;

  update public.demo_participants dp
  set status = 'revoked'
  where exists (
    select 1 from public.demo_account_links dal
    where dal.package_id = p_package_id
      and dal.participant_id = dp.id
  )
  and not exists (
    select 1
    from public.demo_account_links other_link
    join public.demo_access_packages other_package on other_package.id = other_link.package_id
    where other_link.participant_id = dp.id
      and other_link.package_id <> p_package_id
      and other_package.revoked_at is null
      and other_package.expires_at > now()
  );

  update public.demo_sessions ds
  set status = 'revoked',
      ended_at = coalesce(ended_at, now())
  where ds.status = 'active'
    and ds.ended_at is null
    and exists (
      select 1 from public.demo_account_links dal
      where dal.package_id = p_package_id
        and dal.participant_id = ds.participant_id
    )
    and exists (
      select 1 from public.demo_participants dp
      where dp.id = ds.participant_id and dp.status = 'revoked'
    );

  insert into public.platform_audit_events (
    actor_owner_id, action, target_type, target_id, metadata
  ) values (
    owner_id, 'demo.access_revoked', 'demo_access_package', p_package_id,
    jsonb_build_object('workspace_id', package_row.demo_workspace_id)
  );
end;
$$;

revoke all on function public.revoke_demo_access_package(uuid) from public, anon;
grant execute on function public.revoke_demo_access_package(uuid) to authenticated;

revoke all on function public.provision_demo_workspace(uuid, text, text, text, timestamptz, integer, integer) from public, anon;
revoke all on function public.redeem_demo_access_code(text, text, text) from public, anon;
grant execute on function public.provision_demo_workspace(uuid, text, text, text, timestamptz, integer, integer) to authenticated;
grant execute on function public.redeem_demo_access_code(text, text, text) to authenticated;

comment on function public.provision_demo_workspace(uuid, text, text, text, timestamptz, integer, integer) is
  'Atomically creates an isolated prospect demo tenant, default school divisions/campus, and hashed access package. Platform-owner only.';
comment on function public.redeem_demo_access_code(text, text, text) is
  'Atomically redeems a hashed demo access code for the signed-in user, enforcing expiry, activation and concurrent-session limits.';


create or replace function public.end_demo_session(p_session_id uuid)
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
  added_seconds integer;
begin
  select ds.* into session_row
  from public.demo_sessions ds
  where ds.id = p_session_id
    and ds.status = 'active'
    and ds.ended_at is null
  for update;

  if not found then
    return;
  end if;

  select dp.auth_user_id into participant_auth_id
  from public.demo_participants dp
  where dp.id = session_row.participant_id
    and dp.demo_workspace_id = session_row.demo_workspace_id
    and dp.status = 'active';

  if participant_auth_id is distinct from current_user_id then
    raise exception 'session_not_authorized' using errcode = '42501';
  end if;

  added_seconds := greatest(0, least(90, floor(extract(epoch from (now() - session_row.last_activity_at)))::integer));

  update public.demo_sessions
  set last_activity_at = now(),
      active_seconds = active_seconds + added_seconds,
      ended_at = now(),
      status = 'ended'
  where id = p_session_id;

  insert into public.demo_usage_events (
    demo_workspace_id, session_id, participant_id,
    demo_application_id, event_type
  ) values (
    session_row.demo_workspace_id, session_row.id, session_row.participant_id,
    session_row.demo_application_id, 'session_ended'
  );
end;
$$;

revoke all on function public.start_demo_session(uuid, text) from public, anon;
revoke all on function public.record_demo_heartbeat(uuid, text) from public, anon;
grant execute on function public.start_demo_session(uuid, text) to authenticated;
grant execute on function public.record_demo_heartbeat(uuid, text) to authenticated;

revoke all on function public.end_demo_session(uuid) from public, anon;
grant execute on function public.end_demo_session(uuid) to authenticated;
