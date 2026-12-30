-- Migration 0012: bind prospect access roles to owner-issued packages.
-- A redeeming user may not choose or elevate their own role.

alter table public.demo_access_packages
  add column if not exists demo_role text;

update public.demo_access_packages
set demo_role = 'school_administrator'
where demo_role is null;

alter table public.demo_access_packages
  alter column demo_role set default 'school_administrator',
  alter column demo_role set not null;

alter table public.demo_access_packages
  add constraint demo_access_packages_demo_role_check
  check (demo_role in (
    'proprietor', 'school_administrator', 'principal', 'teacher',
    'accountant', 'admissions_officer', 'parent', 'student', 'librarian'
  ));

-- Renewal creates a replacement package in the same workspace. Carry forward
-- the trusted role unless the owner explicitly creates a new role-bound package.
create or replace function public.preserve_demo_package_role()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  previous_role text;
begin
  if new.demo_role = 'school_administrator' then
    select dap.demo_role into previous_role
    from public.demo_access_packages dap
    where dap.demo_workspace_id = new.demo_workspace_id
    order by dap.created_at desc
    limit 1;

    if previous_role is not null then
      new.demo_role := previous_role;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists preserve_demo_package_role_before_insert on public.demo_access_packages;
create trigger preserve_demo_package_role_before_insert
before insert on public.demo_access_packages
for each row execute function public.preserve_demo_package_role();

-- Owner-only overload: role is selected in the private Control Centre.
-- The original seven-argument function remains owner-only for compatibility
-- and creates the least-surprising default administrator package.
create or replace function public.provision_demo_workspace(
  p_prospect_id uuid,
  p_institution_slug text,
  p_code_hash text,
  p_package_label text,
  p_expires_at timestamptz,
  p_max_activations integer,
  p_max_concurrent_sessions integer,
  p_demo_role text
)
returns table (workspace_id uuid, package_id uuid, institution_id uuid)
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
begin
  if p_demo_role not in (
    'proprietor', 'school_administrator', 'principal', 'teacher',
    'accountant', 'admissions_officer', 'parent', 'student', 'librarian'
  ) then
    raise exception 'invalid_demo_role' using errcode = '22023';
  end if;

  return query
  select provisioned.workspace_id, provisioned.package_id, provisioned.institution_id
  from public.provision_demo_workspace(
    p_prospect_id, p_institution_slug, p_code_hash, p_package_label,
    p_expires_at, p_max_activations, p_max_concurrent_sessions
  ) as provisioned;

  update public.demo_access_packages dap
  set demo_role = p_demo_role
  where dap.code_hash = p_code_hash;
end;
$$;

revoke all on function public.provision_demo_workspace(uuid, text, text, text, timestamptz, integer, integer, text) from public, anon;
grant execute on function public.provision_demo_workspace(uuid, text, text, text, timestamptz, integer, integer, text) to authenticated;

-- Keep the existing RPC signature for deployed clients, but deliberately ignore
-- p_demo_role. The role saved on the package is the only authority.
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
  if length(coalesce(p_code_hash, '')) <> 64 or coalesce(p_code_hash, '') ~ '[^a-f0-9]'
     or length(coalesce(p_intent_hash, '')) <> 64 or coalesce(p_intent_hash, '') ~ '[^a-f0-9]' then
    raise exception 'invalid_access_request' using errcode = '22023';
  end if;
  if clean_email !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' or length(clean_email) > 254 then
    raise exception 'invalid_email' using errcode = '22023';
  end if;
  if p_display_label is null or length(trim(p_display_label)) not between 2 and 100 then
    raise exception 'invalid_display_label' using errcode = '22023';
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
    package_row.id, clean_email, trim(p_display_label),
    package_row.demo_role, p_intent_hash, intent_expiry
  );

  return intent_expiry;
end;
$$;

revoke all on function public.request_demo_enrollment(text, text, text, text, text) from public;
-- Disable the legacy immediate-redemption RPC; new enrolment must pass
-- through verified email and the package-bound role.
revoke all on function public.redeem_demo_access_code(text, text, text) from public, anon, authenticated;
grant execute on function public.request_demo_enrollment(text, text, text, text, text) to anon, authenticated;

comment on column public.demo_access_packages.demo_role is
  'Trusted role assigned by the platform owner when issuing the package; invitees cannot override it.';
