-- CleverBright International School
-- Migration 0001: core tenancy, owner control plane, demo access and telemetry.
-- No production school records or credentials are seeded by this migration.

create extension if not exists pgcrypto;

create table public.institutions (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  environment text not null default 'demo'
    check (environment in ('demo', 'production', 'staging')),
  status text not null default 'pending'
    check (status in ('pending', 'active', 'suspended', 'archived')),
  timezone text not null default 'Africa/Lagos',
  locale text not null default 'en-NG',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.platform_owners (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid not null unique references auth.users(id) on delete restrict,
  status text not null default 'active' check (status in ('active', 'suspended')),
  created_at timestamptz not null default now()
);

create table public.prospects (
  id uuid primary key default gen_random_uuid(),
  school_name text not null,
  contact_name text,
  email text,
  phone text,
  status text not null default 'new'
    check (status in ('new', 'contacted', 'qualified', 'demo_issued', 'converted', 'closed')),
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.access_requests (
  id uuid primary key default gen_random_uuid(),
  prospect_id uuid references public.prospects(id) on delete set null,
  requester_name text not null,
  email text not null,
  requested_purpose text,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'declined', 'withdrawn')),
  received_at timestamptz not null default now(),
  reviewed_by uuid references public.platform_owners(id) on delete set null,
  reviewed_at timestamptz
);

create table public.demo_workspaces (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null unique references public.institutions(id) on delete restrict,
  prospect_id uuid not null references public.prospects(id) on delete restrict,
  status text not null default 'provisioning'
    check (status in ('provisioning', 'active', 'suspended', 'expired', 'revoked', 'archived')),
  starts_at timestamptz not null default now(),
  expires_at timestamptz not null,
  max_activations integer check (max_activations is null or max_activations > 0),
  activation_count integer not null default 0 check (activation_count >= 0),
  reset_policy text not null default 'manual'
    check (reset_policy in ('manual', 'on_expiry', 'scheduled')),
  created_by uuid references public.platform_owners(id) on delete set null,
  created_at timestamptz not null default now(),
  check (expires_at > starts_at)
);

create table public.demo_applications (
  id uuid primary key default gen_random_uuid(),
  application_key text not null unique,
  name text not null,
  repository_url text,
  status text not null default 'active' check (status in ('active', 'disabled')),
  created_at timestamptz not null default now()
);

create table public.demo_workspace_applications (
  id uuid primary key default gen_random_uuid(),
  demo_workspace_id uuid not null references public.demo_workspaces(id) on delete cascade,
  demo_application_id uuid not null references public.demo_applications(id) on delete restrict,
  enabled_features text[] not null default '{}',
  enabled boolean not null default true,
  unique (demo_workspace_id, demo_application_id)
);

create table public.demo_access_packages (
  id uuid primary key default gen_random_uuid(),
  demo_workspace_id uuid not null references public.demo_workspaces(id) on delete cascade,
  label text not null,
  code_hash text not null unique,
  starts_at timestamptz not null default now(),
  expires_at timestamptz not null,
  max_activations integer check (max_activations is null or max_activations > 0),
  activation_count integer not null default 0 check (activation_count >= 0),
  max_concurrent_sessions integer check (max_concurrent_sessions is null or max_concurrent_sessions > 0),
  revoked_at timestamptz,
  created_by uuid references public.platform_owners(id) on delete set null,
  created_at timestamptz not null default now(),
  check (expires_at > starts_at)
);

create table public.demo_participants (
  id uuid primary key default gen_random_uuid(),
  demo_workspace_id uuid not null references public.demo_workspaces(id) on delete cascade,
  auth_user_id uuid references auth.users(id) on delete set null,
  display_label text not null,
  demo_role text not null check (demo_role in (
    'proprietor', 'school_administrator', 'principal', 'teacher',
    'accountant', 'admissions_officer', 'parent', 'student', 'librarian'
  )),
  status text not null default 'active' check (status in ('active', 'suspended', 'revoked')),
  created_at timestamptz not null default now(),
  unique (demo_workspace_id, auth_user_id)
);

create table public.demo_account_links (
  id uuid primary key default gen_random_uuid(),
  package_id uuid not null references public.demo_access_packages(id) on delete cascade,
  participant_id uuid not null references public.demo_participants(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (package_id, participant_id)
);

create table public.demo_sessions (
  id uuid primary key default gen_random_uuid(),
  demo_workspace_id uuid not null references public.demo_workspaces(id) on delete cascade,
  participant_id uuid not null references public.demo_participants(id) on delete cascade,
  demo_application_id uuid references public.demo_applications(id) on delete set null,
  started_at timestamptz not null default now(),
  last_activity_at timestamptz not null default now(),
  ended_at timestamptz,
  active_seconds integer not null default 0 check (active_seconds >= 0),
  status text not null default 'active' check (status in ('active', 'paused', 'ended', 'revoked')),
  check (ended_at is null or ended_at >= started_at)
);

create table public.demo_usage_events (
  id uuid primary key default gen_random_uuid(),
  demo_workspace_id uuid not null references public.demo_workspaces(id) on delete cascade,
  session_id uuid references public.demo_sessions(id) on delete set null,
  participant_id uuid references public.demo_participants(id) on delete set null,
  demo_application_id uuid references public.demo_applications(id) on delete set null,
  event_type text not null check (event_type in (
    'session_started', 'application_opened', 'page_viewed', 'module_opened',
    'feature_used', 'heartbeat', 'session_paused', 'session_resumed',
    'session_ended', 'access_denied'
  )),
  feature_key text,
  occurred_at timestamptz not null default now(),
  metadata jsonb not null default '{}'::jsonb,
  constraint demo_usage_events_metadata_object check (jsonb_typeof(metadata) = 'object')
);

create table public.platform_audit_events (
  id uuid primary key default gen_random_uuid(),
  actor_owner_id uuid references public.platform_owners(id) on delete set null,
  action text not null,
  target_type text not null,
  target_id uuid,
  metadata jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now(),
  constraint platform_audit_metadata_object check (jsonb_typeof(metadata) = 'object')
);

create table public.campuses (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  name text not null,
  code text not null,
  address text,
  status text not null default 'active' check (status in ('active', 'inactive')),
  created_at timestamptz not null default now(),
  unique (institution_id, id),
  unique (institution_id, code)
);

create table public.divisions (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  name text not null,
  code text not null,
  status text not null default 'active' check (status in ('active', 'inactive')),
  created_at timestamptz not null default now(),
  unique (institution_id, id),
  unique (institution_id, code)
);

create table public.academic_years (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  name text not null,
  starts_on date not null,
  ends_on date not null,
  status text not null default 'planned' check (status in ('planned', 'active', 'completed', 'archived')),
  created_at timestamptz not null default now(),
  unique (institution_id, id),
  unique (institution_id, name),
  check (ends_on >= starts_on)
);

create table public.terms (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  academic_year_id uuid not null,
  name text not null,
  starts_on date not null,
  ends_on date not null,
  created_at timestamptz not null default now(),
  unique (institution_id, id),
  unique (institution_id, academic_year_id, name),
  foreign key (institution_id, academic_year_id)
    references public.academic_years(institution_id, id) on delete cascade,
  check (ends_on >= starts_on)
);

create table public.user_profiles (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid not null references auth.users(id) on delete restrict,
  institution_id uuid not null references public.institutions(id) on delete cascade,
  display_name text not null,
  phone text,
  status text not null default 'active' check (status in ('active', 'suspended', 'archived')),
  created_at timestamptz not null default now(),
  unique (institution_id, id),
  unique (institution_id, auth_user_id)
);

create table public.role_assignments (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null,
  user_profile_id uuid not null,
  role text not null check (role in (
    'proprietor', 'school_administrator', 'principal', 'teacher',
    'accountant', 'admissions_officer', 'parent', 'student', 'librarian'
  )),
  campus_id uuid,
  division_id uuid,
  status text not null default 'active' check (status in ('active', 'suspended', 'revoked')),
  created_at timestamptz not null default now(),
  foreign key (institution_id, user_profile_id)
    references public.user_profiles(institution_id, id) on delete cascade,
  foreign key (institution_id, campus_id)
    references public.campuses(institution_id, id) on delete restrict,
  foreign key (institution_id, division_id)
    references public.divisions(institution_id, id) on delete restrict,
  unique (institution_id, id)
);

create index institutions_environment_status_idx on public.institutions(environment, status);
create index prospects_status_created_idx on public.prospects(status, created_at desc);
create index demo_workspaces_prospect_status_idx on public.demo_workspaces(prospect_id, status);
create index demo_packages_workspace_expiry_idx on public.demo_access_packages(demo_workspace_id, expires_at);
create index demo_participants_auth_user_idx on public.demo_participants(auth_user_id);
create index demo_sessions_workspace_started_idx on public.demo_sessions(demo_workspace_id, started_at desc);
create index demo_events_workspace_time_idx on public.demo_usage_events(demo_workspace_id, occurred_at desc);
create index role_assignments_user_institution_idx on public.role_assignments(user_profile_id, institution_id, status);
create index terms_year_idx on public.terms(institution_id, academic_year_id);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger institutions_set_updated_at
before update on public.institutions
for each row execute function public.set_updated_at();

create trigger prospects_set_updated_at
before update on public.prospects
for each row execute function public.set_updated_at();

-- SECURITY DEFINER helpers read membership tables without recursive RLS evaluation.
create or replace function public.is_platform_owner()
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select exists (
    select 1
    from public.platform_owners po
    where po.auth_user_id = (select auth.uid())
      and po.status = 'active'
  );
$$;

create or replace function public.has_institution_role(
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
      and i.status = 'active'
      and (allowed_roles is null or ra.role = any(allowed_roles))
  );
$$;

create or replace function public.can_manage_institution(requested_institution_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select public.has_institution_role(
    requested_institution_id,
    array['proprietor', 'school_administrator']::text[]
  );
$$;

revoke all on function public.set_updated_at() from public;
revoke all on function public.is_platform_owner() from public;
revoke all on function public.has_institution_role(uuid, text[]) from public;
revoke all on function public.can_manage_institution(uuid) from public;
grant execute on function public.is_platform_owner() to authenticated;
grant execute on function public.has_institution_role(uuid, text[]) to authenticated;
grant execute on function public.can_manage_institution(uuid) to authenticated;

alter table public.institutions enable row level security;
alter table public.platform_owners enable row level security;
alter table public.prospects enable row level security;
alter table public.access_requests enable row level security;
alter table public.demo_workspaces enable row level security;
alter table public.demo_applications enable row level security;
alter table public.demo_workspace_applications enable row level security;
alter table public.demo_access_packages enable row level security;
alter table public.demo_participants enable row level security;
alter table public.demo_account_links enable row level security;
alter table public.demo_sessions enable row level security;
alter table public.demo_usage_events enable row level security;
alter table public.platform_audit_events enable row level security;
alter table public.campuses enable row level security;
alter table public.divisions enable row level security;
alter table public.academic_years enable row level security;
alter table public.terms enable row level security;
alter table public.user_profiles enable row level security;
alter table public.role_assignments enable row level security;

-- Tenant-facing read access is limited to active members of that institution.
create policy institutions_member_read on public.institutions
for select to authenticated
using (public.has_institution_role(id));

create policy campuses_member_read on public.campuses
for select to authenticated
using (public.has_institution_role(institution_id));

create policy campuses_manager_write on public.campuses
for all to authenticated
using (public.can_manage_institution(institution_id))
with check (public.can_manage_institution(institution_id));

create policy divisions_member_read on public.divisions
for select to authenticated
using (public.has_institution_role(institution_id));

create policy divisions_manager_write on public.divisions
for all to authenticated
using (public.can_manage_institution(institution_id))
with check (public.can_manage_institution(institution_id));

create policy academic_years_member_read on public.academic_years
for select to authenticated
using (public.has_institution_role(institution_id));

create policy academic_years_manager_write on public.academic_years
for all to authenticated
using (public.can_manage_institution(institution_id))
with check (public.can_manage_institution(institution_id));

create policy terms_member_read on public.terms
for select to authenticated
using (public.has_institution_role(institution_id));

create policy terms_manager_write on public.terms
for all to authenticated
using (public.can_manage_institution(institution_id))
with check (public.can_manage_institution(institution_id));

create policy profiles_member_read on public.user_profiles
for select to authenticated
using (public.has_institution_role(institution_id));

create policy role_assignments_member_read on public.role_assignments
for select to authenticated
using (public.has_institution_role(institution_id));

-- The control plane is private to verified platform owners.
create policy platform_owners_self_read on public.platform_owners
for select to authenticated
using (auth_user_id = (select auth.uid()) and public.is_platform_owner());

create policy prospects_owner_all on public.prospects
for all to authenticated
using (public.is_platform_owner())
with check (public.is_platform_owner());

create policy access_requests_owner_all on public.access_requests
for all to authenticated
using (public.is_platform_owner())
with check (public.is_platform_owner());

create policy demo_workspaces_owner_all on public.demo_workspaces
for all to authenticated
using (public.is_platform_owner())
with check (public.is_platform_owner());

create policy demo_applications_owner_all on public.demo_applications
for all to authenticated
using (public.is_platform_owner())
with check (public.is_platform_owner());

create policy demo_workspace_apps_owner_all on public.demo_workspace_applications
for all to authenticated
using (public.is_platform_owner())
with check (public.is_platform_owner());

create policy demo_packages_owner_all on public.demo_access_packages
for all to authenticated
using (public.is_platform_owner())
with check (public.is_platform_owner());

create policy demo_participants_owner_all on public.demo_participants
for all to authenticated
using (public.is_platform_owner())
with check (public.is_platform_owner());

create policy demo_account_links_owner_all on public.demo_account_links
for all to authenticated
using (public.is_platform_owner())
with check (public.is_platform_owner());

create policy demo_sessions_owner_all on public.demo_sessions
for all to authenticated
using (public.is_platform_owner())
with check (public.is_platform_owner());

create policy demo_events_owner_read on public.demo_usage_events
for select to authenticated
using (public.is_platform_owner());

create policy platform_audit_owner_read on public.platform_audit_events
for select to authenticated
using (public.is_platform_owner());

-- Authenticated browser users receive only the minimum table privileges.
grant select on public.institutions to authenticated;
grant select, insert, update, delete on public.campuses to authenticated;
grant select, insert, update, delete on public.divisions to authenticated;
grant select, insert, update, delete on public.academic_years to authenticated;
grant select, insert, update, delete on public.terms to authenticated;
grant select on public.user_profiles to authenticated;
grant select on public.role_assignments to authenticated;
grant select on public.platform_owners to authenticated;

-- No direct browser grants are given to owner-control, demo-credential or analytics
-- mutation tables. Trusted server routes will use narrowly controlled service access
-- only after performing explicit owner/session checks.
