-- Migration 0010: academic structure — classes, subjects and class/term assignments.
-- Nursery, Primary and Secondary remain divisions; campuses remain physical locations.

create table public.school_classes (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  campus_id uuid,
  division_id uuid not null,
  academic_year_id uuid not null,
  name text not null,
  code text not null,
  capacity integer check (capacity is null or capacity > 0),
  status text not null default 'active' check (status in ('active','inactive','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (institution_id, id),
  foreign key (institution_id, campus_id)
    references public.campuses(institution_id, id) on delete restrict,
  foreign key (institution_id, division_id)
    references public.divisions(institution_id, id) on delete restrict,
  foreign key (institution_id, academic_year_id)
    references public.academic_years(institution_id, id) on delete restrict,
  check (length(trim(name)) between 1 and 100),
  check (length(trim(code)) between 1 and 30)
);

create unique index school_classes_scope_name_uidx
  on public.school_classes (
    institution_id, academic_year_id, division_id,
    coalesce(campus_id, '00000000-0000-0000-0000-000000000000'::uuid),
    lower(trim(name))
  );
create unique index school_classes_scope_code_uidx
  on public.school_classes (
    institution_id, academic_year_id, division_id,
    coalesce(campus_id, '00000000-0000-0000-0000-000000000000'::uuid),
    upper(trim(code))
  );
create index school_classes_scope_status_idx
  on public.school_classes(institution_id, campus_id, division_id, academic_year_id, status);

create table public.subjects (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  division_id uuid,
  name text not null,
  code text not null,
  description text,
  status text not null default 'active' check (status in ('active','inactive','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (institution_id, id),
  foreign key (institution_id, division_id)
    references public.divisions(institution_id, id) on delete restrict,
  check (length(trim(name)) between 1 and 100),
  check (length(trim(code)) between 1 and 30),
  check (description is null or length(description) <= 500)
);

create unique index subjects_scope_name_uidx
  on public.subjects(institution_id, coalesce(division_id, '00000000-0000-0000-0000-000000000000'::uuid), lower(trim(name)));
create unique index subjects_scope_code_uidx
  on public.subjects(institution_id, coalesce(division_id, '00000000-0000-0000-0000-000000000000'::uuid), upper(trim(code)));
create index subjects_institution_status_idx on public.subjects(institution_id, status, name);

create table public.class_subjects (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  class_id uuid not null,
  subject_id uuid not null,
  term_id uuid not null,
  created_at timestamptz not null default now(),
  unique (institution_id, id),
  unique (class_id, subject_id, term_id),
  foreign key (institution_id, class_id)
    references public.school_classes(institution_id, id) on delete cascade,
  foreign key (institution_id, subject_id)
    references public.subjects(institution_id, id) on delete restrict,
  foreign key (institution_id, term_id)
    references public.terms(institution_id, id) on delete restrict
);

create index class_subjects_institution_term_idx
  on public.class_subjects(institution_id, term_id, class_id);

create or replace function public.validate_class_subject_assignment()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  class_year_id uuid;
  class_division_id uuid;
  subject_division_id uuid;
  term_year_id uuid;
begin
  select academic_year_id, division_id into class_year_id, class_division_id
  from public.school_classes
  where institution_id = new.institution_id and id = new.class_id;

  select division_id into subject_division_id
  from public.subjects
  where institution_id = new.institution_id and id = new.subject_id;

  select academic_year_id into term_year_id
  from public.terms
  where institution_id = new.institution_id and id = new.term_id;

  if class_year_id is null or term_year_id is null or class_year_id <> term_year_id then
    raise exception 'class_subject_term_year_mismatch' using errcode = '23514';
  end if;
  if subject_division_id is not null and subject_division_id <> class_division_id then
    raise exception 'subject_division_mismatch' using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger class_subjects_validate_assignment
before insert or update on public.class_subjects
for each row execute function public.validate_class_subject_assignment();

create trigger school_classes_set_updated_at
before update on public.school_classes
for each row execute function public.set_updated_at();
create trigger subjects_set_updated_at
before update on public.subjects
for each row execute function public.set_updated_at();

alter table public.school_classes enable row level security;
alter table public.subjects enable row level security;
alter table public.class_subjects enable row level security;

create policy school_classes_read on public.school_classes
for select to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','teacher','admissions_officer']::text[])
  or public.has_demo_workspace_role(institution_id,
    array['proprietor','school_administrator','principal','teacher','admissions_officer']::text[])
);

create policy school_classes_insert on public.school_classes
for insert to authenticated
with check (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_role(institution_id,
    array['proprietor','school_administrator','principal']::text[])
);
create policy school_classes_update on public.school_classes
for update to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_role(institution_id,
    array['proprietor','school_administrator','principal']::text[])
)
with check (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_role(institution_id,
    array['proprietor','school_administrator','principal']::text[])
);
create policy school_classes_delete on public.school_classes
for delete to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_role(institution_id,
    array['proprietor','school_administrator']::text[])
);


-- Division-scoped subject access intentionally ignores campus scope: a subject
-- catalogue entry is shared by campuses within the same school division.
create or replace function public.has_institution_division_role(
  requested_institution_id uuid,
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
      and (ra.division_id is null or ra.division_id = requested_division_id)
  );
$$;
revoke all on function public.has_institution_division_role(uuid, uuid, text[]) from public;
grant execute on function public.has_institution_division_role(uuid, uuid, text[]) to authenticated;

create policy subjects_read on public.subjects
for select to authenticated
using (
  (division_id is null and public.has_institution_role(institution_id,
    array['proprietor','school_administrator','principal','teacher']::text[]))
  or (division_id is not null and public.has_institution_division_role(institution_id, division_id,
    array['proprietor','school_administrator','principal','teacher']::text[]))
  or public.has_demo_workspace_role(institution_id,
    array['proprietor','school_administrator','principal','teacher']::text[])
);
create policy subjects_insert on public.subjects
for insert to authenticated
with check (
  (public.has_institution_role(institution_id, array['proprietor','school_administrator']::text[])
    or (division_id is not null and public.has_institution_division_role(institution_id, division_id,
      array['principal']::text[])))
  or public.has_demo_workspace_role(institution_id, array['proprietor','school_administrator','principal']::text[])
);
create policy subjects_update on public.subjects
for update to authenticated
using (
  (public.has_institution_role(institution_id, array['proprietor','school_administrator']::text[])
    or (division_id is not null and public.has_institution_division_role(institution_id, division_id,
      array['principal']::text[])))
  or public.has_demo_workspace_role(institution_id, array['proprietor','school_administrator','principal']::text[])
)
with check (
  (public.has_institution_role(institution_id, array['proprietor','school_administrator']::text[])
    or (division_id is not null and public.has_institution_division_role(institution_id, division_id,
      array['principal']::text[])))
  or public.has_demo_workspace_role(institution_id, array['proprietor','school_administrator','principal']::text[])
);
create policy subjects_delete on public.subjects
for delete to authenticated
using (
  public.has_institution_role(institution_id, array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_role(institution_id, array['proprietor','school_administrator']::text[])
);

create policy class_subjects_read on public.class_subjects
for select to authenticated
using (
  exists (
    select 1 from public.school_classes sc
    where sc.id = class_subjects.class_id
      and sc.institution_id = class_subjects.institution_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal','teacher']::text[])
        or public.has_demo_workspace_role(sc.institution_id,
          array['proprietor','school_administrator','principal','teacher']::text[])
      )
  )
);
create policy class_subjects_insert on public.class_subjects
for insert to authenticated
with check (
  exists (
    select 1 from public.school_classes sc
    where sc.id = class_subjects.class_id
      and sc.institution_id = class_subjects.institution_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal']::text[])
        or public.has_demo_workspace_role(sc.institution_id,
          array['proprietor','school_administrator','principal']::text[])
      )
  )
);
create policy class_subjects_delete on public.class_subjects
for delete to authenticated
using (
  exists (
    select 1 from public.school_classes sc
    where sc.id = class_subjects.class_id
      and sc.institution_id = class_subjects.institution_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator']::text[])
        or public.has_demo_workspace_role(sc.institution_id,
          array['proprietor','school_administrator']::text[])
      )
  )
);

grant select, insert, update, delete on public.school_classes to authenticated;
grant select, insert, update, delete on public.subjects to authenticated;
grant select, insert, delete on public.class_subjects to authenticated;

revoke all on function public.validate_class_subject_assignment() from public;


-- Demo participants also need the school calendar used by the academic workspace.
create policy academic_years_demo_read on public.academic_years
for select to authenticated
using (public.has_demo_workspace_role(institution_id,
  array['proprietor','school_administrator','principal','teacher']::text[]));
create policy terms_demo_read on public.terms
for select to authenticated
using (public.has_demo_workspace_role(institution_id,
  array['proprietor','school_administrator','principal','teacher']::text[]));


-- Demo school managers may configure the calendar inside their own workspace.
create policy academic_years_demo_manager_write on public.academic_years
for all to authenticated
using (public.has_demo_workspace_role(institution_id,
  array['proprietor','school_administrator','principal']::text[]))
with check (public.has_demo_workspace_role(institution_id,
  array['proprietor','school_administrator','principal']::text[]));

create policy terms_demo_manager_write on public.terms
for all to authenticated
using (public.has_demo_workspace_role(institution_id,
  array['proprietor','school_administrator','principal']::text[]))
with check (public.has_demo_workspace_role(institution_id,
  array['proprietor','school_administrator','principal']::text[]));

create or replace function public.validate_academic_term_dates()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  year_start date;
  year_end date;
begin
  select starts_on, ends_on into year_start, year_end
  from public.academic_years
  where institution_id = new.institution_id and id = new.academic_year_id;
  if year_start is null or new.starts_on < year_start or new.ends_on > year_end then
    raise exception 'term_dates_outside_academic_year' using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger terms_validate_academic_year_dates
before insert or update on public.terms
for each row execute function public.validate_academic_term_dates();

revoke all on function public.validate_academic_term_dates() from public;
