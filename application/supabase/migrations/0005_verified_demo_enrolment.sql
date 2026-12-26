-- Migration 0005: verified-email demo enrolment and participant workspace access.
-- A prospect code is not enough by itself: the invited participant must verify
-- control of an email address before being linked to the prospect tenant.

create table public.demo_enrollment_intents (
  id uuid primary key default gen_random_uuid(),
  package_id uuid not null references public.demo_access_packages(id) on delete cascade,
  email text not null,
  display_label text not null,
  demo_role text not null check (demo_role in (
    'proprietor', 'school_administrator', 'principal', 'teacher',
    'accountant', 'admissions_officer', 'parent', 'student', 'librarian'
  )),
  intent_hash text not null unique check (intent_hash ~ '^[a-f0-9]{64}$'),
  expires_at timestamptz not null,
  completed_at timestamptz,
  created_at timestamptz not null default now()
);

create index demo_enrollment_email_created_idx
  on public.demo_enrollment_intents(lower(email), created_at desc);
create index demo_enrollment_package_created_idx
  on public.demo_enrollment_intents(package_id, created_at desc);

alter table public.demo_enrollment_intents enable row level security;
revoke all on table public.demo_enrollment_intents from anon, authenticated;

-- Anonymous users may request an email verification link only when they know
-- a valid code. The raw code and raw intent token are never stored.
create or replace function public.request_demo_enrollment(
  p_code_hash text,
  p_email text,
  p_display_label text,
  p_demo_role text,
  p_intent_hash text
)
returns timestamptz
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  package_row public.demo_access_packages%rowtype;
  workspace_row public.demo_workspaces%rowtype;
  clean_email text := lower(trim(coalesce(p_email, '')));
  pending_count integer;
  intent_expiry timestamptz := now() + interval '15 minutes';
begin
  if length(coalesce(p_code_hash, '')) <> 64 or coalesce(p_code_hash, '') ~ '[^a-f0-9]' or
     length(coalesce(p_intent_hash, '')) <> 64 or coalesce(p_intent_hash, '') ~ '[^a-f0-9]' then
    raise exception 'invalid_access_request' using errcode = '22023';
  end if;
  if clean_email !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
     or length(clean_email) > 254 then
    raise exception 'invalid_email' using errcode = '22023';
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

  if package_row.activation_count >= package_row.max_activations
     or workspace_row.activation_count >= workspace_row.max_activations then
    raise exception 'activation_limit_reached' using errcode = '42501';
  end if;

  select count(*) into pending_count
  from public.demo_enrollment_intents dei
  where dei.package_id = package_row.id
    and lower(dei.email) = clean_email
    and dei.completed_at is null
    and dei.expires_at > now()
    and dei.created_at > now() - interval '15 minutes';

  if pending_count >= 3 then
    raise exception 'email_request_limit_reached' using errcode = '42900';
  end if;

  insert into public.demo_enrollment_intents (
    package_id, email, display_label, demo_role, intent_hash, expires_at
  ) values (
    package_row.id, clean_email, trim(p_display_label), p_demo_role, p_intent_hash, intent_expiry
  );

  return intent_expiry;
end;
$$;

-- The email OTP callback authenticates the user first. This function then
-- checks the verified JWT email and atomically consumes the one-time intent.
create or replace function public.complete_demo_enrollment(p_intent_hash text)
returns table (workspace_id uuid, participant_id uuid)
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  current_user_id uuid := (select auth.uid());
  verified_email text;
  email_confirmed_at timestamptz;
  intent_row public.demo_enrollment_intents%rowtype;
  package_row public.demo_access_packages%rowtype;
  workspace_row public.demo_workspaces%rowtype;
  participant_row_id uuid;
begin
  if current_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;
  select lower(u.email), u.email_confirmed_at into verified_email, email_confirmed_at
  from auth.users u where u.id = current_user_id;
  if verified_email is null or email_confirmed_at is null then
    raise exception 'verified_email_required' using errcode = '42501';
  end if;
  if p_intent_hash !~ '^[a-f0-9]{64}$' then
    raise exception 'invalid_enrollment_intent' using errcode = '22023';
  end if;

  select dei.* into intent_row
  from public.demo_enrollment_intents dei
  where dei.intent_hash = p_intent_hash
  for update;

  if not found or intent_row.completed_at is not null
     or intent_row.expires_at <= now()
     or lower(intent_row.email) <> verified_email then
    raise exception 'enrollment_intent_unavailable' using errcode = '42501';
  end if;

  select dap.* into package_row
  from public.demo_access_packages dap
  where dap.id = intent_row.package_id
  for update;

  if not found or package_row.revoked_at is not null
     or package_row.starts_at > now() or package_row.expires_at <= now()
     or package_row.activation_count >= package_row.max_activations then
    raise exception 'access_code_unavailable' using errcode = '42501';
  end if;

  select dw.* into workspace_row
  from public.demo_workspaces dw
  where dw.id = package_row.demo_workspace_id
  for update;

  if not found or workspace_row.status <> 'active'
     or workspace_row.starts_at > now() or workspace_row.expires_at <= now()
     or workspace_row.activation_count >= workspace_row.max_activations then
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

  insert into public.demo_participants (
    demo_workspace_id, auth_user_id, display_label, demo_role
  ) values (
    workspace_row.id, current_user_id, intent_row.display_label, intent_row.demo_role
  ) returning id into participant_row_id;

  insert into public.demo_account_links (package_id, participant_id)
  values (package_row.id, participant_row_id);

  update public.demo_access_packages
  set activation_count = activation_count + 1
  where id = package_row.id;

  update public.demo_workspaces
  set activation_count = activation_count + 1
  where id = workspace_row.id;

  update public.demo_enrollment_intents
  set completed_at = now()
  where id = intent_row.id;

  insert into public.platform_audit_events (
    action, target_type, target_id, metadata
  ) values (
    'demo.access_redeemed', 'demo_participant', participant_row_id,
    jsonb_build_object('workspace_id', workspace_row.id, 'role', intent_row.demo_role)
  );

  return query select workspace_row.id, participant_row_id;
end;
$$;

-- Participant-scoped read of a single workspace overview. No credential or
-- session internals are exposed to the browser.
create or replace function public.get_my_demo_workspaces()
returns table (
  workspace_id uuid,
  institution_name text,
  display_label text,
  demo_role text,
  expires_at timestamptz,
  divisions text[],
  campuses text[]
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select dw.id, i.name, dp.display_label, dp.demo_role, dw.expires_at,
    coalesce((select array_agg(d.name order by d.name) from public.divisions d where d.institution_id = i.id and d.status = 'active'), '{}'),
    coalesce((select array_agg(c.name order by c.name) from public.campuses c where c.institution_id = i.id and c.status = 'active'), '{}')
  from public.demo_participants dp
  join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
  join public.institutions i on i.id = dw.institution_id
  where dp.auth_user_id = (select auth.uid())
    and dp.status = 'active'
    and dw.status = 'active'
    and dw.starts_at <= now()
    and dw.expires_at > now()
    and i.status = 'active'
    and exists (
      select 1 from public.demo_account_links dal
      join public.demo_access_packages dap on dap.id = dal.package_id
      where dal.participant_id = dp.id
        and dap.revoked_at is null
        and dap.starts_at <= now()
        and dap.expires_at > now()
    );
$$;

-- Seed the school-portal demo application and attach it to newly provisioned
-- workspaces. This makes the session telemetry RPC usable from day one.
insert into public.demo_applications (application_key, name, status)
values ('school-platform', 'CleverBright School Platform', 'active')
on conflict (application_key) do update set status = 'active';

create or replace function public.attach_school_demo_application(p_workspace_id uuid)
returns void
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  owner_ok boolean;
  application_id uuid;
begin
  select public.is_platform_owner() into owner_ok;
  if not coalesce(owner_ok, false) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select id into application_id from public.demo_applications where application_key = 'school-platform' and status = 'active';
  if application_id is null then
    raise exception 'demo_application_unavailable' using errcode = 'P0002';
  end if;

  insert into public.demo_workspace_applications (demo_workspace_id, demo_application_id, enabled_features, enabled)
  values (p_workspace_id, application_id, array['dashboard','admissions','students','academics','fees','staff','communications'], true)
  on conflict (demo_workspace_id, demo_application_id) do update set enabled = true;
end;
$$;

-- Amend provisioning to attach the enabled app within the same transaction.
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
  school_app_id uuid;
begin
  select po.id into owner_id from public.platform_owners po
  where po.auth_user_id = (select auth.uid()) and po.status = 'active' limit 1;
  if owner_id is null then raise exception 'not_authorized' using errcode = '42501'; end if;
  if p_code_hash !~ '^[a-f0-9]{64}$' then raise exception 'invalid_code_hash' using errcode = '22023'; end if;
  if p_package_label is null or length(trim(p_package_label)) not between 2 and 100 then raise exception 'invalid_package_label' using errcode = '22023'; end if;
  if p_expires_at <= now() or p_expires_at > now() + interval '90 days' then raise exception 'invalid_expiry' using errcode = '22023'; end if;
  if p_max_activations not between 1 and 100 or p_max_concurrent_sessions not between 1 and 50 then raise exception 'invalid_limits' using errcode = '22023'; end if;

  clean_slug := lower(regexp_replace(coalesce(p_institution_slug, ''), '[^a-z0-9-]+', '-', 'g'));
  clean_slug := trim(both '-' from clean_slug);
  if length(clean_slug) < 3 or length(clean_slug) > 60 then raise exception 'invalid_slug' using errcode = '22023'; end if;

  select * into prospect_row from public.prospects where id = p_prospect_id for update;
  if not found then raise exception 'prospect_not_found' using errcode = 'P0002'; end if;
  if exists (select 1 from public.demo_workspaces where prospect_id = p_prospect_id and status not in ('revoked','archived','expired')) then
    raise exception 'prospect_already_has_workspace' using errcode = '23505';
  end if;

  select id into school_app_id from public.demo_applications where application_key = 'school-platform' and status = 'active';
  if school_app_id is null then raise exception 'demo_application_unavailable' using errcode = 'P0002'; end if;

  insert into public.institutions (name, slug, environment, status)
  values (prospect_row.school_name, clean_slug, 'demo', 'active')
  returning id into new_institution_id;

  insert into public.divisions (institution_id, name, code)
  values (new_institution_id, 'Nursery', 'NURSERY'), (new_institution_id, 'Primary', 'PRIMARY'), (new_institution_id, 'Secondary', 'SECONDARY');

  insert into public.campuses (institution_id, name, code)
  values (new_institution_id, 'Main Campus', 'MAIN');

  insert into public.demo_workspaces (institution_id, prospect_id, status, starts_at, expires_at, max_activations, created_by)
  values (new_institution_id, p_prospect_id, 'active', now(), p_expires_at, p_max_activations, owner_id)
  returning id into new_workspace_id;

  insert into public.demo_workspace_applications (demo_workspace_id, demo_application_id, enabled_features, enabled)
  values (new_workspace_id, school_app_id, array['dashboard','admissions','students','academics','fees','staff','communications'], true);

  insert into public.demo_access_packages (demo_workspace_id, label, code_hash, starts_at, expires_at, max_activations, max_concurrent_sessions, created_by)
  values (new_workspace_id, trim(p_package_label), p_code_hash, now(), p_expires_at, p_max_activations, p_max_concurrent_sessions, owner_id)
  returning id into new_package_id;

  update public.prospects set status = 'demo_issued' where id = p_prospect_id;
  insert into public.platform_audit_events (actor_owner_id, action, target_type, target_id, metadata)
  values (owner_id, 'demo.workspace_provisioned', 'demo_workspace', new_workspace_id,
    jsonb_build_object('prospect_id', p_prospect_id, 'package_id', new_package_id, 'expires_at', p_expires_at,
      'max_activations', p_max_activations, 'max_concurrent_sessions', p_max_concurrent_sessions));

  return query select new_workspace_id, new_package_id, new_institution_id;
end;
$$;

-- Count only sessions whose last heartbeat is recent; crashed/closed tabs cannot
-- permanently consume the concurrent-session allowance.
create or replace function public.start_demo_session(p_workspace_id uuid, p_application_key text)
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
  if current_user_id is null then raise exception 'authentication_required' using errcode = '42501'; end if;

  select dp.* into participant_row from public.demo_participants dp
  where dp.demo_workspace_id = p_workspace_id and dp.auth_user_id = current_user_id and dp.status = 'active' for update;
  if not found then raise exception 'participant_not_authorized' using errcode = '42501'; end if;

  select dw.* into workspace_row from public.demo_workspaces dw where dw.id = p_workspace_id for update;
  if not found or workspace_row.status <> 'active' or workspace_row.starts_at > now() or workspace_row.expires_at <= now() then
    raise exception 'demo_workspace_unavailable' using errcode = '42501';
  end if;

  select da.* into application_row
  from public.demo_applications da join public.demo_workspace_applications dwa on dwa.demo_application_id = da.id
  where dwa.demo_workspace_id = p_workspace_id and dwa.enabled = true and da.status = 'active' and da.application_key = p_application_key;
  if not found then raise exception 'application_not_enabled' using errcode = '42501'; end if;

  select min(dap.max_concurrent_sessions) filter (where dap.revoked_at is null and dap.starts_at <= now() and dap.expires_at > now()),
         bool_or(dap.revoked_at is null and dap.starts_at <= now() and dap.expires_at > now())
    into session_limit, package_valid
  from public.demo_account_links dal join public.demo_access_packages dap on dap.id = dal.package_id
  where dal.participant_id = participant_row.id;
  if coalesce(package_valid, false) is false then raise exception 'access_package_unavailable' using errcode = '42501'; end if;

  update public.demo_sessions
  set status = 'ended', ended_at = coalesce(ended_at, now())
  where demo_workspace_id = p_workspace_id and status = 'active' and ended_at is null
    and last_activity_at < now() - interval '2 minutes';

  select count(*) into active_sessions from public.demo_sessions ds
  where ds.demo_workspace_id = p_workspace_id and ds.status = 'active' and ds.ended_at is null
    and ds.last_activity_at >= now() - interval '2 minutes';
  if session_limit is not null and active_sessions >= session_limit then
    raise exception 'concurrent_session_limit_reached' using errcode = '42501';
  end if;

  insert into public.demo_sessions (demo_workspace_id, participant_id, demo_application_id)
  values (p_workspace_id, participant_row.id, application_row.id) returning id into session_id;

  insert into public.demo_usage_events (demo_workspace_id, session_id, participant_id, demo_application_id, event_type, feature_key)
  values (p_workspace_id, session_id, participant_row.id, application_row.id, 'session_started', p_application_key);
  return session_id;
end;
$$;

revoke all on function public.request_demo_enrollment(text, text, text, text, text) from public;
grant execute on function public.request_demo_enrollment(text, text, text, text, text) to anon, authenticated;
revoke all on function public.complete_demo_enrollment(text) from public, anon;
grant execute on function public.complete_demo_enrollment(text) to authenticated;
revoke all on function public.get_my_demo_workspaces() from public, anon;
grant execute on function public.get_my_demo_workspaces() to authenticated;
revoke all on function public.attach_school_demo_application(uuid) from public, anon;
grant execute on function public.attach_school_demo_application(uuid) to authenticated;

 or coalesce(p_intent_hash, '') !~ '^[a-f0-9]{64}
    raise exception 'invalid_access_request' using errcode = '22023';
  end if;
  if clean_email !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
     or length(clean_email) > 254 then
    raise exception 'invalid_email' using errcode = '22023';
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

  if package_row.activation_count >= package_row.max_activations
     or workspace_row.activation_count >= workspace_row.max_activations then
    raise exception 'activation_limit_reached' using errcode = '42501';
  end if;

  select count(*) into pending_count
  from public.demo_enrollment_intents dei
  where dei.package_id = package_row.id
    and lower(dei.email) = clean_email
    and dei.completed_at is null
    and dei.expires_at > now()
    and dei.created_at > now() - interval '15 minutes';

  if pending_count >= 3 then
    raise exception 'email_request_limit_reached' using errcode = '42900';
  end if;

  insert into public.demo_enrollment_intents (
    package_id, email, display_label, demo_role, intent_hash, expires_at
  ) values (
    package_row.id, clean_email, trim(p_display_label), p_demo_role, p_intent_hash, intent_expiry
  );

  return intent_expiry;
end;
$$;

-- The email OTP callback authenticates the user first. This function then
-- checks the verified JWT email and atomically consumes the one-time intent.
create or replace function public.complete_demo_enrollment(p_intent_hash text)
returns table (workspace_id uuid, participant_id uuid)
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  current_user_id uuid := (select auth.uid());
  verified_email text;
  email_confirmed_at timestamptz;
  intent_row public.demo_enrollment_intents%rowtype;
  package_row public.demo_access_packages%rowtype;
  workspace_row public.demo_workspaces%rowtype;
  participant_row_id uuid;
begin
  if current_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;
  select lower(u.email), u.email_confirmed_at into verified_email, email_confirmed_at
  from auth.users u where u.id = current_user_id;
  if verified_email is null or email_confirmed_at is null then
    raise exception 'verified_email_required' using errcode = '42501';
  end if;
  if p_intent_hash !~ '^[a-f0-9]{64}$' then
    raise exception 'invalid_enrollment_intent' using errcode = '22023';
  end if;

  select dei.* into intent_row
  from public.demo_enrollment_intents dei
  where dei.intent_hash = p_intent_hash
  for update;

  if not found or intent_row.completed_at is not null
     or intent_row.expires_at <= now()
     or lower(intent_row.email) <> verified_email then
    raise exception 'enrollment_intent_unavailable' using errcode = '42501';
  end if;

  select dap.* into package_row
  from public.demo_access_packages dap
  where dap.id = intent_row.package_id
  for update;

  if not found or package_row.revoked_at is not null
     or package_row.starts_at > now() or package_row.expires_at <= now()
     or package_row.activation_count >= package_row.max_activations then
    raise exception 'access_code_unavailable' using errcode = '42501';
  end if;

  select dw.* into workspace_row
  from public.demo_workspaces dw
  where dw.id = package_row.demo_workspace_id
  for update;

  if not found or workspace_row.status <> 'active'
     or workspace_row.starts_at > now() or workspace_row.expires_at <= now()
     or workspace_row.activation_count >= workspace_row.max_activations then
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

  insert into public.demo_participants (
    demo_workspace_id, auth_user_id, display_label, demo_role
  ) values (
    workspace_row.id, current_user_id, intent_row.display_label, intent_row.demo_role
  ) returning id into participant_row_id;

  insert into public.demo_account_links (package_id, participant_id)
  values (package_row.id, participant_row_id);

  update public.demo_access_packages
  set activation_count = activation_count + 1
  where id = package_row.id;

  update public.demo_workspaces
  set activation_count = activation_count + 1
  where id = workspace_row.id;

  update public.demo_enrollment_intents
  set completed_at = now()
  where id = intent_row.id;

  insert into public.platform_audit_events (
    action, target_type, target_id, metadata
  ) values (
    'demo.access_redeemed', 'demo_participant', participant_row_id,
    jsonb_build_object('workspace_id', workspace_row.id, 'role', intent_row.demo_role)
  );

  return query select workspace_row.id, participant_row_id;
end;
$$;

-- Participant-scoped read of a single workspace overview. No credential or
-- session internals are exposed to the browser.
create or replace function public.get_my_demo_workspaces()
returns table (
  workspace_id uuid,
  institution_name text,
  display_label text,
  demo_role text,
  expires_at timestamptz,
  divisions text[],
  campuses text[]
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select dw.id, i.name, dp.display_label, dp.demo_role, dw.expires_at,
    coalesce((select array_agg(d.name order by d.name) from public.divisions d where d.institution_id = i.id and d.status = 'active'), '{}'),
    coalesce((select array_agg(c.name order by c.name) from public.campuses c where c.institution_id = i.id and c.status = 'active'), '{}')
  from public.demo_participants dp
  join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
  join public.institutions i on i.id = dw.institution_id
  where dp.auth_user_id = (select auth.uid())
    and dp.status = 'active'
    and dw.status = 'active'
    and dw.starts_at <= now()
    and dw.expires_at > now()
    and exists (
      select 1 from public.demo_account_links dal
      join public.demo_access_packages dap on dap.id = dal.package_id
      where dal.participant_id = dp.id
        and dap.revoked_at is null
        and dap.starts_at <= now()
        and dap.expires_at > now()
    );
$$;

-- Seed the school-portal demo application and attach it to newly provisioned
-- workspaces. This makes the session telemetry RPC usable from day one.
insert into public.demo_applications (application_key, name, status)
values ('school-platform', 'CleverBright School Platform', 'active')
on conflict (application_key) do update set status = 'active';

create or replace function public.attach_school_demo_application(p_workspace_id uuid)
returns void
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  owner_ok boolean;
  application_id uuid;
begin
  select public.is_platform_owner() into owner_ok;
  if not coalesce(owner_ok, false) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select id into application_id from public.demo_applications where application_key = 'school-platform' and status = 'active';
  if application_id is null then
    raise exception 'demo_application_unavailable' using errcode = 'P0002';
  end if;

  insert into public.demo_workspace_applications (demo_workspace_id, demo_application_id, enabled_features, enabled)
  values (p_workspace_id, application_id, array['dashboard','admissions','students','academics','fees','staff','communications'], true)
  on conflict (demo_workspace_id, demo_application_id) do update set enabled = true;
end;
$$;

-- Amend provisioning to attach the enabled app within the same transaction.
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
  school_app_id uuid;
begin
  select po.id into owner_id from public.platform_owners po
  where po.auth_user_id = (select auth.uid()) and po.status = 'active' limit 1;
  if owner_id is null then raise exception 'not_authorized' using errcode = '42501'; end if;
  if p_code_hash !~ '^[a-f0-9]{64}$' then raise exception 'invalid_code_hash' using errcode = '22023'; end if;
  if p_package_label is null or length(trim(p_package_label)) not between 2 and 100 then raise exception 'invalid_package_label' using errcode = '22023'; end if;
  if p_expires_at <= now() or p_expires_at > now() + interval '90 days' then raise exception 'invalid_expiry' using errcode = '22023'; end if;
  if p_max_activations not between 1 and 100 or p_max_concurrent_sessions not between 1 and 50 then raise exception 'invalid_limits' using errcode = '22023'; end if;

  clean_slug := lower(regexp_replace(coalesce(p_institution_slug, ''), '[^a-z0-9-]+', '-', 'g'));
  clean_slug := trim(both '-' from clean_slug);
  if length(clean_slug) < 3 or length(clean_slug) > 60 then raise exception 'invalid_slug' using errcode = '22023'; end if;

  select * into prospect_row from public.prospects where id = p_prospect_id for update;
  if not found then raise exception 'prospect_not_found' using errcode = 'P0002'; end if;
  if exists (select 1 from public.demo_workspaces where prospect_id = p_prospect_id and status not in ('revoked','archived','expired')) then
    raise exception 'prospect_already_has_workspace' using errcode = '23505';
  end if;

  select id into school_app_id from public.demo_applications where application_key = 'school-platform' and status = 'active';
  if school_app_id is null then raise exception 'demo_application_unavailable' using errcode = 'P0002'; end if;

  insert into public.institutions (name, slug, environment, status)
  values (prospect_row.school_name, clean_slug, 'demo', 'active')
  returning id into new_institution_id;

  insert into public.divisions (institution_id, name, code)
  values (new_institution_id, 'Nursery', 'NURSERY'), (new_institution_id, 'Primary', 'PRIMARY'), (new_institution_id, 'Secondary', 'SECONDARY');

  insert into public.campuses (institution_id, name, code)
  values (new_institution_id, 'Main Campus', 'MAIN');

  insert into public.demo_workspaces (institution_id, prospect_id, status, starts_at, expires_at, max_activations, created_by)
  values (new_institution_id, p_prospect_id, 'active', now(), p_expires_at, p_max_activations, owner_id)
  returning id into new_workspace_id;

  insert into public.demo_workspace_applications (demo_workspace_id, demo_application_id, enabled_features, enabled)
  values (new_workspace_id, school_app_id, array['dashboard','admissions','students','academics','fees','staff','communications'], true);

  insert into public.demo_access_packages (demo_workspace_id, label, code_hash, starts_at, expires_at, max_activations, max_concurrent_sessions, created_by)
  values (new_workspace_id, trim(p_package_label), p_code_hash, now(), p_expires_at, p_max_activations, p_max_concurrent_sessions, owner_id)
  returning id into new_package_id;

  update public.prospects set status = 'demo_issued' where id = p_prospect_id;
  insert into public.platform_audit_events (actor_owner_id, action, target_type, target_id, metadata)
  values (owner_id, 'demo.workspace_provisioned', 'demo_workspace', new_workspace_id,
    jsonb_build_object('prospect_id', p_prospect_id, 'package_id', new_package_id, 'expires_at', p_expires_at,
      'max_activations', p_max_activations, 'max_concurrent_sessions', p_max_concurrent_sessions));

  return query select new_workspace_id, new_package_id, new_institution_id;
end;
$$;

-- Count only sessions whose last heartbeat is recent; crashed/closed tabs cannot
-- permanently consume the concurrent-session allowance.
create or replace function public.start_demo_session(p_workspace_id uuid, p_application_key text)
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
  if current_user_id is null then raise exception 'authentication_required' using errcode = '42501'; end if;

  select dp.* into participant_row from public.demo_participants dp
  where dp.demo_workspace_id = p_workspace_id and dp.auth_user_id = current_user_id and dp.status = 'active' for update;
  if not found then raise exception 'participant_not_authorized' using errcode = '42501'; end if;

  select dw.* into workspace_row from public.demo_workspaces dw where dw.id = p_workspace_id for update;
  if not found or workspace_row.status <> 'active' or workspace_row.starts_at > now() or workspace_row.expires_at <= now() then
    raise exception 'demo_workspace_unavailable' using errcode = '42501';
  end if;

  select da.* into application_row
  from public.demo_applications da join public.demo_workspace_applications dwa on dwa.demo_application_id = da.id
  where dwa.demo_workspace_id = p_workspace_id and dwa.enabled = true and da.status = 'active' and da.application_key = p_application_key;
  if not found then raise exception 'application_not_enabled' using errcode = '42501'; end if;

  select min(dap.max_concurrent_sessions),
         bool_or(dap.revoked_at is null and dap.starts_at <= now() and dap.expires_at > now())
    into session_limit, package_valid
  from public.demo_account_links dal join public.demo_access_packages dap on dap.id = dal.package_id
  where dal.participant_id = participant_row.id;
  if coalesce(package_valid, false) is false then raise exception 'access_package_unavailable' using errcode = '42501'; end if;

  update public.demo_sessions
  set status = 'ended', ended_at = coalesce(ended_at, now())
  where demo_workspace_id = p_workspace_id and status = 'active' and ended_at is null
    and last_activity_at < now() - interval '2 minutes';

  select count(*) into active_sessions from public.demo_sessions ds
  where ds.demo_workspace_id = p_workspace_id and ds.status = 'active' and ds.ended_at is null
    and ds.last_activity_at >= now() - interval '2 minutes';
  if session_limit is not null and active_sessions >= session_limit then
    raise exception 'concurrent_session_limit_reached' using errcode = '42501';
  end if;

  insert into public.demo_sessions (demo_workspace_id, participant_id, demo_application_id)
  values (p_workspace_id, participant_row.id, application_row.id) returning id into session_id;

  insert into public.demo_usage_events (demo_workspace_id, session_id, participant_id, demo_application_id, event_type, feature_key)
  values (p_workspace_id, session_id, participant_row.id, application_row.id, 'session_started', p_application_key);
  return session_id;
end;
$$;

revoke all on function public.request_demo_enrollment(text, text, text, text, text) from public;
grant execute on function public.request_demo_enrollment(text, text, text, text, text) to anon, authenticated;
revoke all on function public.complete_demo_enrollment(text) from public, anon;
grant execute on function public.complete_demo_enrollment(text) to authenticated;
revoke all on function public.get_my_demo_workspaces() from public, anon;
grant execute on function public.get_my_demo_workspaces() to authenticated;
revoke all on function public.attach_school_demo_application(uuid) from public, anon;
grant execute on function public.attach_school_demo_application(uuid) to authenticated;

 then
    raise exception 'invalid_access_request' using errcode = '22023';
  end if;
  if clean_email !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
     or length(clean_email) > 254 then
    raise exception 'invalid_email' using errcode = '22023';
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

  if package_row.activation_count >= package_row.max_activations
     or workspace_row.activation_count >= workspace_row.max_activations then
    raise exception 'activation_limit_reached' using errcode = '42501';
  end if;

  select count(*) into pending_count
  from public.demo_enrollment_intents dei
  where dei.package_id = package_row.id
    and lower(dei.email) = clean_email
    and dei.completed_at is null
    and dei.expires_at > now()
    and dei.created_at > now() - interval '15 minutes';

  if pending_count >= 3 then
    raise exception 'email_request_limit_reached' using errcode = '42900';
  end if;

  insert into public.demo_enrollment_intents (
    package_id, email, display_label, demo_role, intent_hash, expires_at
  ) values (
    package_row.id, clean_email, trim(p_display_label), p_demo_role, p_intent_hash, intent_expiry
  );

  return intent_expiry;
end;
$$;

-- The email OTP callback authenticates the user first. This function then
-- checks the verified JWT email and atomically consumes the one-time intent.
create or replace function public.complete_demo_enrollment(p_intent_hash text)
returns table (workspace_id uuid, participant_id uuid)
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  current_user_id uuid := (select auth.uid());
  verified_email text;
  email_confirmed_at timestamptz;
  intent_row public.demo_enrollment_intents%rowtype;
  package_row public.demo_access_packages%rowtype;
  workspace_row public.demo_workspaces%rowtype;
  participant_row_id uuid;
begin
  if current_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;
  select lower(u.email), u.email_confirmed_at into verified_email, email_confirmed_at
  from auth.users u where u.id = current_user_id;
  if verified_email is null or email_confirmed_at is null then
    raise exception 'verified_email_required' using errcode = '42501';
  end if;
  if p_intent_hash !~ '^[a-f0-9]{64}$' then
    raise exception 'invalid_enrollment_intent' using errcode = '22023';
  end if;

  select dei.* into intent_row
  from public.demo_enrollment_intents dei
  where dei.intent_hash = p_intent_hash
  for update;

  if not found or intent_row.completed_at is not null
     or intent_row.expires_at <= now()
     or lower(intent_row.email) <> verified_email then
    raise exception 'enrollment_intent_unavailable' using errcode = '42501';
  end if;

  select dap.* into package_row
  from public.demo_access_packages dap
  where dap.id = intent_row.package_id
  for update;

  if not found or package_row.revoked_at is not null
     or package_row.starts_at > now() or package_row.expires_at <= now()
     or package_row.activation_count >= package_row.max_activations then
    raise exception 'access_code_unavailable' using errcode = '42501';
  end if;

  select dw.* into workspace_row
  from public.demo_workspaces dw
  where dw.id = package_row.demo_workspace_id
  for update;

  if not found or workspace_row.status <> 'active'
     or workspace_row.starts_at > now() or workspace_row.expires_at <= now()
     or workspace_row.activation_count >= workspace_row.max_activations then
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

  insert into public.demo_participants (
    demo_workspace_id, auth_user_id, display_label, demo_role
  ) values (
    workspace_row.id, current_user_id, intent_row.display_label, intent_row.demo_role
  ) returning id into participant_row_id;

  insert into public.demo_account_links (package_id, participant_id)
  values (package_row.id, participant_row_id);

  update public.demo_access_packages
  set activation_count = activation_count + 1
  where id = package_row.id;

  update public.demo_workspaces
  set activation_count = activation_count + 1
  where id = workspace_row.id;

  update public.demo_enrollment_intents
  set completed_at = now()
  where id = intent_row.id;

  insert into public.platform_audit_events (
    action, target_type, target_id, metadata
  ) values (
    'demo.access_redeemed', 'demo_participant', participant_row_id,
    jsonb_build_object('workspace_id', workspace_row.id, 'role', intent_row.demo_role)
  );

  return query select workspace_row.id, participant_row_id;
end;
$$;

-- Participant-scoped read of a single workspace overview. No credential or
-- session internals are exposed to the browser.
create or replace function public.get_my_demo_workspaces()
returns table (
  workspace_id uuid,
  institution_name text,
  display_label text,
  demo_role text,
  expires_at timestamptz,
  divisions text[],
  campuses text[]
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select dw.id, i.name, dp.display_label, dp.demo_role, dw.expires_at,
    coalesce((select array_agg(d.name order by d.name) from public.divisions d where d.institution_id = i.id and d.status = 'active'), '{}'),
    coalesce((select array_agg(c.name order by c.name) from public.campuses c where c.institution_id = i.id and c.status = 'active'), '{}')
  from public.demo_participants dp
  join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
  join public.institutions i on i.id = dw.institution_id
  where dp.auth_user_id = (select auth.uid())
    and dp.status = 'active'
    and dw.status = 'active'
    and dw.starts_at <= now()
    and dw.expires_at > now()
    and exists (
      select 1 from public.demo_account_links dal
      join public.demo_access_packages dap on dap.id = dal.package_id
      where dal.participant_id = dp.id
        and dap.revoked_at is null
        and dap.starts_at <= now()
        and dap.expires_at > now()
    );
$$;

-- Seed the school-portal demo application and attach it to newly provisioned
-- workspaces. This makes the session telemetry RPC usable from day one.
insert into public.demo_applications (application_key, name, status)
values ('school-platform', 'CleverBright School Platform', 'active')
on conflict (application_key) do update set status = 'active';

create or replace function public.attach_school_demo_application(p_workspace_id uuid)
returns void
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  owner_ok boolean;
  application_id uuid;
begin
  select public.is_platform_owner() into owner_ok;
  if not coalesce(owner_ok, false) then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  select id into application_id from public.demo_applications where application_key = 'school-platform' and status = 'active';
  if application_id is null then
    raise exception 'demo_application_unavailable' using errcode = 'P0002';
  end if;

  insert into public.demo_workspace_applications (demo_workspace_id, demo_application_id, enabled_features, enabled)
  values (p_workspace_id, application_id, array['dashboard','admissions','students','academics','fees','staff','communications'], true)
  on conflict (demo_workspace_id, demo_application_id) do update set enabled = true;
end;
$$;

-- Amend provisioning to attach the enabled app within the same transaction.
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
  school_app_id uuid;
begin
  select po.id into owner_id from public.platform_owners po
  where po.auth_user_id = (select auth.uid()) and po.status = 'active' limit 1;
  if owner_id is null then raise exception 'not_authorized' using errcode = '42501'; end if;
  if p_code_hash !~ '^[a-f0-9]{64}$' then raise exception 'invalid_code_hash' using errcode = '22023'; end if;
  if p_package_label is null or length(trim(p_package_label)) not between 2 and 100 then raise exception 'invalid_package_label' using errcode = '22023'; end if;
  if p_expires_at <= now() or p_expires_at > now() + interval '90 days' then raise exception 'invalid_expiry' using errcode = '22023'; end if;
  if p_max_activations not between 1 and 100 or p_max_concurrent_sessions not between 1 and 50 then raise exception 'invalid_limits' using errcode = '22023'; end if;

  clean_slug := lower(regexp_replace(coalesce(p_institution_slug, ''), '[^a-z0-9-]+', '-', 'g'));
  clean_slug := trim(both '-' from clean_slug);
  if length(clean_slug) < 3 or length(clean_slug) > 60 then raise exception 'invalid_slug' using errcode = '22023'; end if;

  select * into prospect_row from public.prospects where id = p_prospect_id for update;
  if not found then raise exception 'prospect_not_found' using errcode = 'P0002'; end if;
  if exists (select 1 from public.demo_workspaces where prospect_id = p_prospect_id and status not in ('revoked','archived','expired')) then
    raise exception 'prospect_already_has_workspace' using errcode = '23505';
  end if;

  select id into school_app_id from public.demo_applications where application_key = 'school-platform' and status = 'active';
  if school_app_id is null then raise exception 'demo_application_unavailable' using errcode = 'P0002'; end if;

  insert into public.institutions (name, slug, environment, status)
  values (prospect_row.school_name, clean_slug, 'demo', 'active')
  returning id into new_institution_id;

  insert into public.divisions (institution_id, name, code)
  values (new_institution_id, 'Nursery', 'NURSERY'), (new_institution_id, 'Primary', 'PRIMARY'), (new_institution_id, 'Secondary', 'SECONDARY');

  insert into public.campuses (institution_id, name, code)
  values (new_institution_id, 'Main Campus', 'MAIN');

  insert into public.demo_workspaces (institution_id, prospect_id, status, starts_at, expires_at, max_activations, created_by)
  values (new_institution_id, p_prospect_id, 'active', now(), p_expires_at, p_max_activations, owner_id)
  returning id into new_workspace_id;

  insert into public.demo_workspace_applications (demo_workspace_id, demo_application_id, enabled_features, enabled)
  values (new_workspace_id, school_app_id, array['dashboard','admissions','students','academics','fees','staff','communications'], true);

  insert into public.demo_access_packages (demo_workspace_id, label, code_hash, starts_at, expires_at, max_activations, max_concurrent_sessions, created_by)
  values (new_workspace_id, trim(p_package_label), p_code_hash, now(), p_expires_at, p_max_activations, p_max_concurrent_sessions, owner_id)
  returning id into new_package_id;

  update public.prospects set status = 'demo_issued' where id = p_prospect_id;
  insert into public.platform_audit_events (actor_owner_id, action, target_type, target_id, metadata)
  values (owner_id, 'demo.workspace_provisioned', 'demo_workspace', new_workspace_id,
    jsonb_build_object('prospect_id', p_prospect_id, 'package_id', new_package_id, 'expires_at', p_expires_at,
      'max_activations', p_max_activations, 'max_concurrent_sessions', p_max_concurrent_sessions));

  return query select new_workspace_id, new_package_id, new_institution_id;
end;
$$;

-- Count only sessions whose last heartbeat is recent; crashed/closed tabs cannot
-- permanently consume the concurrent-session allowance.
create or replace function public.start_demo_session(p_workspace_id uuid, p_application_key text)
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
  if current_user_id is null then raise exception 'authentication_required' using errcode = '42501'; end if;

  select dp.* into participant_row from public.demo_participants dp
  where dp.demo_workspace_id = p_workspace_id and dp.auth_user_id = current_user_id and dp.status = 'active' for update;
  if not found then raise exception 'participant_not_authorized' using errcode = '42501'; end if;

  select dw.* into workspace_row from public.demo_workspaces dw where dw.id = p_workspace_id for update;
  if not found or workspace_row.status <> 'active' or workspace_row.starts_at > now() or workspace_row.expires_at <= now() then
    raise exception 'demo_workspace_unavailable' using errcode = '42501';
  end if;

  select da.* into application_row
  from public.demo_applications da join public.demo_workspace_applications dwa on dwa.demo_application_id = da.id
  where dwa.demo_workspace_id = p_workspace_id and dwa.enabled = true and da.status = 'active' and da.application_key = p_application_key;
  if not found then raise exception 'application_not_enabled' using errcode = '42501'; end if;

  select min(dap.max_concurrent_sessions),
         bool_or(dap.revoked_at is null and dap.starts_at <= now() and dap.expires_at > now())
    into session_limit, package_valid
  from public.demo_account_links dal join public.demo_access_packages dap on dap.id = dal.package_id
  where dal.participant_id = participant_row.id;
  if coalesce(package_valid, false) is false then raise exception 'access_package_unavailable' using errcode = '42501'; end if;

  update public.demo_sessions
  set status = 'ended', ended_at = coalesce(ended_at, now())
  where demo_workspace_id = p_workspace_id and status = 'active' and ended_at is null
    and last_activity_at < now() - interval '2 minutes';

  select count(*) into active_sessions from public.demo_sessions ds
  where ds.demo_workspace_id = p_workspace_id and ds.status = 'active' and ds.ended_at is null
    and ds.last_activity_at >= now() - interval '2 minutes';
  if session_limit is not null and active_sessions >= session_limit then
    raise exception 'concurrent_session_limit_reached' using errcode = '42501';
  end if;

  insert into public.demo_sessions (demo_workspace_id, participant_id, demo_application_id)
  values (p_workspace_id, participant_row.id, application_row.id) returning id into session_id;

  insert into public.demo_usage_events (demo_workspace_id, session_id, participant_id, demo_application_id, event_type, feature_key)
  values (p_workspace_id, session_id, participant_row.id, application_row.id, 'session_started', p_application_key);
  return session_id;
end;
$$;

revoke all on function public.request_demo_enrollment(text, text, text, text, text) from public;
grant execute on function public.request_demo_enrollment(text, text, text, text, text) to anon, authenticated;
revoke all on function public.complete_demo_enrollment(text) from public, anon;
grant execute on function public.complete_demo_enrollment(text) to authenticated;
revoke all on function public.get_my_demo_workspaces() from public, anon;
grant execute on function public.get_my_demo_workspaces() to authenticated;
revoke all on function public.attach_school_demo_application(uuid) from public, anon;
grant execute on function public.attach_school_demo_application(uuid) to authenticated;

