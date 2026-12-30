-- Migration 0011: academic staff assignments and timetable scheduling.
-- Staff records are tenant-scoped and can exist before a staff member receives a portal account.

create table public.school_staff (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  user_profile_id uuid,
  campus_id uuid,
  division_id uuid,
  staff_number text not null,
  display_name text not null,
  staff_type text not null default 'teacher' check (staff_type in ('teacher','academic_support')),
  status text not null default 'active' check (status in ('active','inactive','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (institution_id, id),
  foreign key (institution_id, user_profile_id)
    references public.user_profiles(institution_id, id) on delete restrict,
  foreign key (institution_id, campus_id)
    references public.campuses(institution_id, id) on delete restrict,
  foreign key (institution_id, division_id)
    references public.divisions(institution_id, id) on delete restrict,
  check (length(trim(staff_number)) between 1 and 30),
  check (length(trim(display_name)) between 2 and 120)
);

create unique index school_staff_number_uidx
  on public.school_staff(institution_id, upper(trim(staff_number)));
create unique index school_staff_profile_uidx
  on public.school_staff(institution_id, user_profile_id)
  where user_profile_id is not null;
create index school_staff_scope_status_idx
  on public.school_staff(institution_id, campus_id, division_id, status);

create table public.timetable_entries (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  class_subject_id uuid not null,
  teacher_id uuid,
  day_of_week smallint not null check (day_of_week between 1 and 7),
  starts_at time not null,
  ends_at time not null,
  room text,
  status text not null default 'active' check (status in ('active','cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (institution_id, id),
  foreign key (institution_id, class_subject_id)
    references public.class_subjects(institution_id, id) on delete cascade,
  foreign key (institution_id, teacher_id)
    references public.school_staff(institution_id, id) on delete restrict,
  check (ends_at > starts_at),
  check (room is null or length(trim(room)) <= 80)
);

create index timetable_entries_term_day_idx
  on public.timetable_entries(institution_id, class_subject_id, day_of_week, starts_at);
create index timetable_entries_teacher_day_idx
  on public.timetable_entries(institution_id, teacher_id, day_of_week, starts_at)
  where teacher_id is not null;

create trigger school_staff_set_updated_at
before update on public.school_staff
for each row execute function public.set_updated_at();
create trigger timetable_entries_set_updated_at
before update on public.timetable_entries
for each row execute function public.set_updated_at();

-- Validate teacher scope and prevent overlapping class or teacher timetable slots.
create or replace function public.validate_timetable_entry()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
set row_security = off
as $$
declare
  class_campus_id uuid;
  class_division_id uuid;
  staff_campus_id uuid;
  staff_division_id uuid;
  staff_status text;
  staff_user_profile_id uuid;
  term_id uuid;
begin
  -- Serialize schedule writes for this school/day so concurrent requests cannot
  -- both pass the overlap checks and create conflicting periods.
  perform pg_advisory_xact_lock(hashtextextended(new.institution_id::text || ':' || new.day_of_week::text, 0));

  select sc.campus_id, sc.division_id, cs.term_id
    into class_campus_id, class_division_id, term_id
  from public.class_subjects cs
  join public.school_classes sc
    on sc.institution_id = cs.institution_id and sc.id = cs.class_id
  where cs.institution_id = new.institution_id and cs.id = new.class_subject_id;

  if term_id is null then
    raise exception 'timetable_class_subject_not_found' using errcode = '23503';
  end if;

  if new.teacher_id is not null then
    select campus_id, division_id, status, user_profile_id
      into staff_campus_id, staff_division_id, staff_status, staff_user_profile_id
    from public.school_staff
    where institution_id = new.institution_id and id = new.teacher_id
      and staff_type = 'teacher';

    if staff_status is distinct from 'active' then
      raise exception 'timetable_teacher_not_active' using errcode = '23514';
    end if;
    if staff_campus_id is not null and class_campus_id is distinct from staff_campus_id then
      raise exception 'timetable_teacher_campus_mismatch' using errcode = '23514';
    end if;
    if staff_division_id is not null and class_division_id is distinct from staff_division_id then
      raise exception 'timetable_teacher_division_mismatch' using errcode = '23514';
    end if;
    if staff_user_profile_id is not null and not exists (
      select 1 from public.role_assignments ra
      where ra.institution_id = new.institution_id
        and ra.user_profile_id = staff_user_profile_id
        and ra.role = 'teacher' and ra.status = 'active'
        and (ra.campus_id is null or ra.campus_id = class_campus_id)
        and (ra.division_id is null or ra.division_id = class_division_id)
    ) then
      raise exception 'timetable_profile_missing_teacher_scope' using errcode = '23514';
    end if;
  end if;

  if exists (
    select 1
    from public.timetable_entries te
    join public.class_subjects existing_cs
      on existing_cs.institution_id = te.institution_id and existing_cs.id = te.class_subject_id
    join public.class_subjects current_cs
      on current_cs.institution_id = new.institution_id and current_cs.id = new.class_subject_id
    where te.institution_id = new.institution_id
      and te.status = 'active'
      and te.day_of_week = new.day_of_week
      and existing_cs.class_id = current_cs.class_id
      and existing_cs.term_id = current_cs.term_id
      and te.id is distinct from new.id
      and te.starts_at < new.ends_at and new.starts_at < te.ends_at
  ) then
    raise exception 'timetable_class_time_conflict' using errcode = '23P01';
  end if;

  if new.teacher_id is not null and exists (
    select 1
    from public.timetable_entries te
    join public.class_subjects existing_cs
      on existing_cs.institution_id = te.institution_id and existing_cs.id = te.class_subject_id
    join public.class_subjects current_cs
      on current_cs.institution_id = new.institution_id and current_cs.id = new.class_subject_id
    where te.institution_id = new.institution_id
      and te.status = 'active'
      and te.teacher_id = new.teacher_id
      and te.day_of_week = new.day_of_week
      and existing_cs.term_id = current_cs.term_id
      and te.id is distinct from new.id
      and te.starts_at < new.ends_at and new.starts_at < te.ends_at
  ) then
    raise exception 'timetable_teacher_time_conflict' using errcode = '23P01';
  end if;

  return new;
end;
$$;

create trigger timetable_entries_validate
before insert or update on public.timetable_entries
for each row execute function public.validate_timetable_entry();

alter table public.school_staff enable row level security;
alter table public.timetable_entries enable row level security;

create policy school_staff_read on public.school_staff
for select to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','teacher']::text[])
  or public.has_demo_workspace_role(institution_id,
    array['proprietor','school_administrator','principal','teacher']::text[])
);
create policy school_staff_insert on public.school_staff
for insert to authenticated
with check (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_role(institution_id,
    array['proprietor','school_administrator','principal']::text[])
);
create policy school_staff_update on public.school_staff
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
create policy school_staff_delete on public.school_staff
for delete to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_role(institution_id,
    array['proprietor','school_administrator']::text[])
);

create policy timetable_entries_read on public.timetable_entries
for select to authenticated
using (
  exists (
    select 1 from public.class_subjects cs
    join public.school_classes sc on sc.institution_id = cs.institution_id and sc.id = cs.class_id
    where cs.institution_id = timetable_entries.institution_id
      and cs.id = timetable_entries.class_subject_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal','teacher']::text[])
        or public.has_demo_workspace_role(sc.institution_id,
          array['proprietor','school_administrator','principal','teacher']::text[])
      )
  )
);
create policy timetable_entries_insert on public.timetable_entries
for insert to authenticated
with check (
  exists (
    select 1 from public.class_subjects cs
    join public.school_classes sc on sc.institution_id = cs.institution_id and sc.id = cs.class_id
    where cs.institution_id = timetable_entries.institution_id
      and cs.id = timetable_entries.class_subject_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal']::text[])
        or public.has_demo_workspace_role(sc.institution_id,
          array['proprietor','school_administrator','principal']::text[])
      )
  )
);
create policy timetable_entries_update on public.timetable_entries
for update to authenticated
using (
  exists (
    select 1 from public.class_subjects cs
    join public.school_classes sc on sc.institution_id = cs.institution_id and sc.id = cs.class_id
    where cs.institution_id = timetable_entries.institution_id
      and cs.id = timetable_entries.class_subject_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal']::text[])
        or public.has_demo_workspace_role(sc.institution_id,
          array['proprietor','school_administrator','principal']::text[])
      )
  )
)
with check (
  exists (
    select 1 from public.class_subjects cs
    join public.school_classes sc on sc.institution_id = cs.institution_id and sc.id = cs.class_id
    where cs.institution_id = timetable_entries.institution_id
      and cs.id = timetable_entries.class_subject_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal']::text[])
        or public.has_demo_workspace_role(sc.institution_id,
          array['proprietor','school_administrator','principal']::text[])
      )
  )
);
create policy timetable_entries_delete on public.timetable_entries
for delete to authenticated
using (
  exists (
    select 1 from public.class_subjects cs
    join public.school_classes sc on sc.institution_id = cs.institution_id and sc.id = cs.class_id
    where cs.institution_id = timetable_entries.institution_id
      and cs.id = timetable_entries.class_subject_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator']::text[])
        or public.has_demo_workspace_role(sc.institution_id,
          array['proprietor','school_administrator']::text[])
      )
  )
);

grant select, insert, update, delete on public.school_staff to authenticated;
grant select, insert, update, delete on public.timetable_entries to authenticated;
revoke all on function public.validate_timetable_entry() from public;
