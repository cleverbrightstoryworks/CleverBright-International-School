-- Migration 0009: tenant-scoped student records linked to admissions.

alter table public.admission_enquiries
  add constraint admission_enquiries_institution_id_id_key unique (institution_id, id);

create table public.students (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  campus_id uuid,
  division_id uuid,
  admission_enquiry_id uuid,
  student_number text not null default (
    'STU-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))
  ),
  first_name text not null,
  last_name text not null,
  status text not null default 'active'
    check (status in ('active', 'suspended', 'withdrawn', 'graduated')),
  enrollment_date date not null default current_date,
  notes text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (institution_id, student_number),
  foreign key (institution_id, campus_id)
    references public.campuses(institution_id, id) on delete restrict,
  foreign key (institution_id, division_id)
    references public.divisions(institution_id, id) on delete restrict,
  foreign key (institution_id, admission_enquiry_id)
    references public.admission_enquiries(institution_id, id) on delete restrict,
  check (length(trim(first_name)) between 1 and 80),
  check (length(trim(last_name)) between 1 and 80),
  check (notes is null or length(notes) <= 2000)
);

create index students_institution_status_idx
  on public.students(institution_id, status, created_at desc);
create index students_campus_division_idx
  on public.students(institution_id, campus_id, division_id);

create trigger students_set_updated_at
before update on public.students
for each row execute function public.set_updated_at();

alter table public.students enable row level security;

create policy students_read on public.students
for select to authenticated
using (
  public.has_institution_scope(
    institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','teacher','accountant','admissions_officer']::text[]
  )
  or public.has_demo_workspace_role(
    institution_id,
    array['proprietor','school_administrator','principal','teacher','accountant','admissions_officer']::text[]
  )
);

create policy students_insert on public.students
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

create policy students_update on public.students
for update to authenticated
using (
  public.has_institution_scope(
    institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[]
  )
  or public.has_demo_workspace_role(
    institution_id,
    array['proprietor','school_administrator','principal']::text[]
  )
)
with check (
  public.has_institution_scope(
    institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[]
  )
  or public.has_demo_workspace_role(
    institution_id,
    array['proprietor','school_administrator','principal']::text[]
  )
);

create policy students_delete on public.students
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

grant select, insert, update, delete on public.students to authenticated;
