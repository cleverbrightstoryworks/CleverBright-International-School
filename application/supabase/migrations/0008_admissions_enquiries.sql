-- Migration 0008: first live school workflow — admissions enquiries.
-- Every row is tied to one institution and optional campus/division scope.

create or replace function public.has_institution_scope(
  requested_institution_id uuid,
  requested_campus_id uuid,
  requested_division_id uuid,
  allowed_roles text[] default null
)
returns boolean
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select exists (
    select 1
    from public.user_profiles up
    join public.role_assignments ra
      on ra.institution_id = up.institution_id and ra.user_profile_id = up.id
    join public.institutions i on i.id = up.institution_id
    where up.auth_user_id = (select auth.uid())
      and up.institution_id = requested_institution_id
      and up.status = 'active' and ra.status = 'active' and i.status = 'active'
      and (allowed_roles is null or ra.role = any(allowed_roles))
      and (ra.campus_id is null or ra.campus_id = requested_campus_id)
      and (ra.division_id is null or ra.division_id = requested_division_id)
  );
$$;

create or replace function public.has_demo_workspace_role(
  requested_institution_id uuid,
  allowed_roles text[] default null
)
returns boolean
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select exists (
    select 1
    from public.demo_participants dp
    join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
    join public.institutions i on i.id = dw.institution_id
    where dp.auth_user_id = (select auth.uid())
      and dp.demo_workspace_id is not null
      and dp.status = 'active'
      and dw.institution_id = requested_institution_id
      and dw.status = 'active'
      and dw.starts_at <= now() and dw.expires_at > now()
      and i.status = 'active'
      and (allowed_roles is null or dp.demo_role = any(allowed_roles))
      and exists (
        select 1
        from public.demo_account_links dal
        join public.demo_access_packages dap on dap.id = dal.package_id
        where dal.participant_id = dp.id
          and dap.revoked_at is null
          and dap.starts_at <= now()
          and dap.expires_at > now()
      )
  );
$$;

create table public.admission_enquiries (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  campus_id uuid,
  division_id uuid,
  enquiry_number text not null default (
    'ENQ-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))
  ),
  student_first_name text not null,
  student_last_name text not null,
  guardian_name text not null,
  guardian_email text,
  guardian_phone text,
  source text not null default 'other'
    check (source in ('website', 'walk_in', 'phone', 'referral', 'social_media', 'other')),
  status text not null default 'new'
    check (status in ('new', 'contacted', 'application_sent', 'under_review', 'offered', 'enrolled', 'declined')),
  notes text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (institution_id, enquiry_number),
  foreign key (institution_id, campus_id)
    references public.campuses(institution_id, id) on delete restrict,
  foreign key (institution_id, division_id)
    references public.divisions(institution_id, id) on delete restrict,
  check (length(trim(student_first_name)) between 1 and 80),
  check (length(trim(student_last_name)) between 1 and 80),
  check (length(trim(guardian_name)) between 2 and 120),
  check (guardian_email is null or length(guardian_email) <= 254),
  check (guardian_phone is null or length(guardian_phone) <= 40),
  check (notes is null or length(notes) <= 2000)
);

create index admission_enquiries_institution_status_idx
  on public.admission_enquiries(institution_id, status, created_at desc);
create index admission_enquiries_campus_idx
  on public.admission_enquiries(institution_id, campus_id, division_id, created_at desc);

create trigger admission_enquiries_set_updated_at
before update on public.admission_enquiries
for each row execute function public.set_updated_at();

alter table public.admission_enquiries enable row level security;

create policy admission_enquiries_read on public.admission_enquiries
for select to authenticated
using (
  public.has_institution_scope(
    institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[]
  )
  or public.has_demo_workspace_role(
    institution_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[]
  )
);

create policy admission_enquiries_insert on public.admission_enquiries
for insert to authenticated
with check (
  created_by = (select auth.uid())
  and (
    public.has_institution_scope(
      institution_id, campus_id, division_id,
      array['proprietor','school_administrator','principal','admissions_officer']::text[]
    )
    or public.has_demo_workspace_role(
      institution_id,
      array['proprietor','school_administrator','principal','admissions_officer']::text[]
    )
  )
);

create policy admission_enquiries_update on public.admission_enquiries
for update to authenticated
using (
  public.has_institution_scope(
    institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[]
  )
  or public.has_demo_workspace_role(
    institution_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[]
  )
)
with check (
  public.has_institution_scope(
    institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[]
  )
  or public.has_demo_workspace_role(
    institution_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[]
  )
);

create policy admission_enquiries_delete on public.admission_enquiries
for delete to authenticated
using (
  public.has_institution_scope(
    institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[]
  )
  or public.has_demo_workspace_role(
    institution_id,
    array['proprietor','school_administrator']::text[]
  )
);

grant select, insert, update, delete on public.admission_enquiries to authenticated;

revoke all on function public.has_institution_scope(uuid, uuid, uuid, text[]) from public;
revoke all on function public.has_demo_workspace_role(uuid, text[]) from public;
grant execute on function public.has_institution_scope(uuid, uuid, uuid, text[]) to authenticated;
grant execute on function public.has_demo_workspace_role(uuid, text[]) to authenticated;

create or replace function public.get_my_demo_workspace_context(p_workspace_id uuid)
returns table (
  institution_id uuid,
  participant_role text,
  campuses jsonb,
  divisions jsonb
)
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select i.id, dp.demo_role,
    coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name)
      from public.campuses c where c.institution_id = i.id and c.status = 'active'), '[]'::jsonb),
    coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name) order by d.name)
      from public.divisions d where d.institution_id = i.id and d.status = 'active'), '[]'::jsonb)
  from public.demo_participants dp
  join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
  join public.institutions i on i.id = dw.institution_id
  where dp.demo_workspace_id = p_workspace_id
    and dp.auth_user_id = (select auth.uid())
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

revoke all on function public.get_my_demo_workspace_context(uuid) from public, anon;
grant execute on function public.get_my_demo_workspace_context(uuid) to authenticated;
