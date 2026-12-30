-- Migration 0013: bind demo packages to optional campus and division scopes.
-- NULL scope means all campuses/divisions. Resource rows with NULL scope are shared
-- school-wide catalogues and remain visible to scoped roles.

alter table public.demo_access_packages
  add column campus_id uuid,
  add column division_id uuid;

create index demo_access_packages_scope_idx
  on public.demo_access_packages(demo_workspace_id, campus_id, division_id);

create or replace function public.validate_demo_package_scope()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
set row_security = off
as $$
declare
  workspace_institution_id uuid;
begin
  select dw.institution_id into workspace_institution_id
  from public.demo_workspaces dw
  where dw.id = new.demo_workspace_id;

  if workspace_institution_id is null then
    raise exception 'demo_workspace_not_found' using errcode = '23503';
  end if;

  if new.campus_id is not null and not exists (
    select 1 from public.campuses c
    where c.id = new.campus_id and c.institution_id = workspace_institution_id
  ) then
    raise exception 'demo_package_campus_mismatch' using errcode = '23514';
  end if;

  if new.division_id is not null and not exists (
    select 1 from public.divisions d
    where d.id = new.division_id and d.institution_id = workspace_institution_id
  ) then
    raise exception 'demo_package_division_mismatch' using errcode = '23514';
  end if;

  return new;
end;
$$;

create trigger demo_access_packages_validate_scope
before insert or update of demo_workspace_id, campus_id, division_id
on public.demo_access_packages
for each row execute function public.validate_demo_package_scope();

-- Renewals inherit the previous package's scope. The owner can issue a fresh
-- package with a different scope through the scoped provisioning RPC below.
create or replace function public.preserve_demo_package_scope()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  previous_scope record;
begin
  if new.campus_id is null and new.division_id is null then
    select dap.campus_id, dap.division_id
      into previous_scope
    from public.demo_access_packages dap
    where dap.demo_workspace_id = new.demo_workspace_id
    order by dap.created_at desc
    limit 1;

    if found then
      new.campus_id := previous_scope.campus_id;
      new.division_id := previous_scope.division_id;
    end if;
  end if;
  return new;
end;
$$;

create trigger preserve_demo_package_scope_before_insert
before insert on public.demo_access_packages
for each row execute function public.preserve_demo_package_scope();

-- Owner-only scoped provisioning. Campus/division codes are resolved inside the
-- trusted database function, never accepted as arbitrary row IDs from invitees.
create or replace function public.provision_demo_workspace(
  p_prospect_id uuid,
  p_institution_slug text,
  p_code_hash text,
  p_package_label text,
  p_expires_at timestamptz,
  p_max_activations integer,
  p_max_concurrent_sessions integer,
  p_demo_role text,
  p_campus_code text,
  p_division_code text
)
returns table (workspace_id uuid, package_id uuid, institution_id uuid)
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  provisioned record;
  selected_campus_id uuid;
  selected_division_id uuid;
begin
  if p_campus_code is not null and p_campus_code not in ('ALL','MAIN') then
    raise exception 'invalid_campus_scope' using errcode = '22023';
  end if;
  if p_division_code is not null and p_division_code not in ('ALL','NURSERY','PRIMARY','SECONDARY') then
    raise exception 'invalid_division_scope' using errcode = '22023';
  end if;

  select * into provisioned
  from public.provision_demo_workspace(
    p_prospect_id, p_institution_slug, p_code_hash, p_package_label,
    p_expires_at, p_max_activations, p_max_concurrent_sessions, p_demo_role
  );

  if p_campus_code = 'MAIN' then
    select c.id into selected_campus_id
    from public.campuses c
    where c.institution_id = provisioned.institution_id and c.code = 'MAIN';
    if selected_campus_id is null then
      raise exception 'campus_scope_not_found' using errcode = 'P0002';
    end if;
  end if;

  if p_division_code is not null and p_division_code <> 'ALL' then
    select d.id into selected_division_id
    from public.divisions d
    where d.institution_id = provisioned.institution_id and d.code = p_division_code;
    if selected_division_id is null then
      raise exception 'division_scope_not_found' using errcode = 'P0002';
    end if;
  end if;

  update public.demo_access_packages dap
  set campus_id = selected_campus_id,
      division_id = selected_division_id
  where dap.id = provisioned.package_id;

  return query select provisioned.workspace_id, provisioned.package_id, provisioned.institution_id;
end;
$$;

revoke all on function public.provision_demo_workspace(uuid,text,text,text,timestamptz,integer,integer,text,text,text) from public, anon;
grant execute on function public.provision_demo_workspace(uuid,text,text,text,timestamptz,integer,integer,text,text,text) to authenticated;

create or replace function public.has_demo_workspace_scope(
  requested_institution_id uuid,
  requested_campus_id uuid,
  requested_division_id uuid,
  allowed_roles text[] default null,
  ignore_campus_scope boolean default false,
  allow_unscoped_division boolean default false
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
    from public.demo_participants dp
    join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
    join public.institutions i on i.id = dw.institution_id
    join public.demo_account_links dal on dal.participant_id = dp.id
    join public.demo_access_packages dap on dap.id = dal.package_id
    where dp.auth_user_id = (select auth.uid())
      and dp.status = 'active'
      and dw.institution_id = requested_institution_id
      and dw.status = 'active'
      and dw.starts_at <= now() and dw.expires_at > now()
      and i.status = 'active'
      and dap.demo_workspace_id = dp.demo_workspace_id
      and dap.revoked_at is null
      and dap.starts_at <= now() and dap.expires_at > now()
      and dp.demo_role = dap.demo_role
      and (allowed_roles is null or dp.demo_role = any(allowed_roles))
      and (ignore_campus_scope or dap.campus_id is null or dap.campus_id = requested_campus_id)
      and (
        dap.division_id is null
        or dap.division_id = requested_division_id
        or (allow_unscoped_division and requested_division_id is null)
      )
  );
$$;

revoke all on function public.has_demo_workspace_scope(uuid,uuid,uuid,text[],boolean,boolean) from public, anon;
grant execute on function public.has_demo_workspace_scope(uuid,uuid,uuid,text[],boolean,boolean) to authenticated;

-- Keep the demo context lists consistent with the package's enforced scope.
create or replace function public.get_my_demo_workspace_context(p_workspace_id uuid)
returns table (
  institution_id uuid,
  participant_role text,
  campuses jsonb,
  divisions jsonb
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select i.id, dp.demo_role,
    coalesce((
      select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name)
      from public.campuses c
      where c.institution_id = i.id and c.status = 'active'
        and exists (
          select 1 from public.demo_account_links dal
          join public.demo_access_packages dap on dap.id = dal.package_id
          where dal.participant_id = dp.id
            and dap.demo_workspace_id = dp.demo_workspace_id
            and dap.revoked_at is null and dap.starts_at <= now() and dap.expires_at > now()
            and (dap.campus_id is null or dap.campus_id = c.id)
        )
    ), '[]'::jsonb),
    coalesce((
      select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name) order by d.name)
      from public.divisions d
      where d.institution_id = i.id and d.status = 'active'
        and exists (
          select 1 from public.demo_account_links dal
          join public.demo_access_packages dap on dap.id = dal.package_id
          where dal.participant_id = dp.id
            and dap.demo_workspace_id = dp.demo_workspace_id
            and dap.revoked_at is null and dap.starts_at <= now() and dap.expires_at > now()
            and (dap.division_id is null or dap.division_id = d.id)
        )
    ), '[]'::jsonb)
  from public.demo_participants dp
  join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
  join public.institutions i on i.id = dw.institution_id
  where dp.demo_workspace_id = p_workspace_id
    and dp.auth_user_id = (select auth.uid())
    and dp.status = 'active'
    and dw.status = 'active'
    and dw.starts_at <= now() and dw.expires_at > now()
    and i.status = 'active'
    and exists (
      select 1 from public.demo_account_links dal
      join public.demo_access_packages dap on dap.id = dal.package_id
      where dal.participant_id = dp.id
        and dap.demo_workspace_id = dp.demo_workspace_id
        and dap.revoked_at is null and dap.starts_at <= now() and dap.expires_at > now()
    );
$$;

revoke all on function public.get_my_demo_workspace_context(uuid) from public, anon;
grant execute on function public.get_my_demo_workspace_context(uuid) to authenticated;

-- Admissions: enforce both the role and package-bound campus/division scope.
drop policy admission_enquiries_read on public.admission_enquiries;
create policy admission_enquiries_read on public.admission_enquiries
for select to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[])
);

drop policy admission_enquiries_insert on public.admission_enquiries;
create policy admission_enquiries_insert on public.admission_enquiries
for insert to authenticated
with check (
  created_by = (select auth.uid())
  and (
    public.has_institution_scope(institution_id, campus_id, division_id,
      array['proprietor','school_administrator','principal','admissions_officer']::text[])
    or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
      array['proprietor','school_administrator','principal','admissions_officer']::text[])
  )
);

drop policy admission_enquiries_update on public.admission_enquiries;
create policy admission_enquiries_update on public.admission_enquiries
for update to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[])
)
with check (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','admissions_officer']::text[])
);

drop policy admission_enquiries_delete on public.admission_enquiries;
create policy admission_enquiries_delete on public.admission_enquiries
for delete to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[])
);

-- Student records.
drop policy students_read on public.students;
create policy students_read on public.students
for select to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','teacher','accountant','admissions_officer']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','teacher','accountant','admissions_officer']::text[])
);

drop policy students_insert on public.students;
create policy students_insert on public.students
for insert to authenticated
with check (
  created_by = (select auth.uid())
  and (
    public.has_institution_scope(institution_id, campus_id, division_id,
      array['proprietor','school_administrator','principal','admissions_officer']::text[])
    or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
      array['proprietor','school_administrator','principal','admissions_officer']::text[])
  )
);

drop policy students_update on public.students;
create policy students_update on public.students
for update to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
)
with check (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
);

drop policy students_delete on public.students;
create policy students_delete on public.students
for delete to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[])
);

-- Academic classes.
drop policy school_classes_read on public.school_classes;
create policy school_classes_read on public.school_classes
for select to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','teacher','admissions_officer']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','teacher','admissions_officer']::text[])
);

drop policy school_classes_insert on public.school_classes;
create policy school_classes_insert on public.school_classes
for insert to authenticated
with check (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
);

drop policy school_classes_update on public.school_classes;
create policy school_classes_update on public.school_classes
for update to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
)
with check (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
);

drop policy school_classes_delete on public.school_classes;
create policy school_classes_delete on public.school_classes
for delete to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[])
);

-- Subject catalogues are division-scoped; campus does not apply to this table.
drop policy subjects_read on public.subjects;
create policy subjects_read on public.subjects
for select to authenticated
using (
  (division_id is null and public.has_institution_role(institution_id,
    array['proprietor','school_administrator','principal','teacher']::text[]))
  or (division_id is not null and public.has_institution_division_role(institution_id, division_id,
    array['proprietor','school_administrator','principal','teacher']::text[]))
  or public.has_demo_workspace_scope(institution_id, null, division_id,
    array['proprietor','school_administrator','principal','teacher']::text[], true, true)
);

drop policy subjects_insert on public.subjects;
create policy subjects_insert on public.subjects
for insert to authenticated
with check (
  public.has_institution_role(institution_id, array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(institution_id, division_id,
    array['principal']::text[]))
  or public.has_demo_workspace_scope(institution_id, null, division_id,
    array['proprietor','school_administrator','principal']::text[], true, true)
);

drop policy subjects_update on public.subjects;
create policy subjects_update on public.subjects
for update to authenticated
using (
  public.has_institution_role(institution_id, array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(institution_id, division_id,
    array['principal']::text[]))
  or public.has_demo_workspace_scope(institution_id, null, division_id,
    array['proprietor','school_administrator','principal']::text[], true, true)
)
with check (
  public.has_institution_role(institution_id, array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(institution_id, division_id,
    array['principal']::text[]))
  or public.has_demo_workspace_scope(institution_id, null, division_id,
    array['proprietor','school_administrator','principal']::text[], true, true)
);

drop policy subjects_delete on public.subjects;
create policy subjects_delete on public.subjects
for delete to authenticated
using (
  public.has_institution_role(institution_id, array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_scope(institution_id, null, division_id,
    array['proprietor','school_administrator']::text[], true, true)
);

-- Class/subject assignments inherit the class campus and division scope.
drop policy class_subjects_read on public.class_subjects;
create policy class_subjects_read on public.class_subjects
for select to authenticated
using (
  exists (
    select 1 from public.school_classes sc
    where sc.id = class_subjects.class_id and sc.institution_id = class_subjects.institution_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal','teacher']::text[])
        or public.has_demo_workspace_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal','teacher']::text[])
      )
  )
);

drop policy class_subjects_insert on public.class_subjects;
create policy class_subjects_insert on public.class_subjects
for insert to authenticated
with check (
  exists (
    select 1 from public.school_classes sc
    where sc.id = class_subjects.class_id and sc.institution_id = class_subjects.institution_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal']::text[])
        or public.has_demo_workspace_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal']::text[])
      )
  )
);

drop policy class_subjects_delete on public.class_subjects;
create policy class_subjects_delete on public.class_subjects
for delete to authenticated
using (
  exists (
    select 1 from public.school_classes sc
    where sc.id = class_subjects.class_id and sc.institution_id = class_subjects.institution_id
      and (
        public.has_institution_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator']::text[])
        or public.has_demo_workspace_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator']::text[])
      )
  )
);

-- Staff records.
drop policy school_staff_read on public.school_staff;
create policy school_staff_read on public.school_staff
for select to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','teacher']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal','teacher']::text[])
);

drop policy school_staff_insert on public.school_staff;
create policy school_staff_insert on public.school_staff
for insert to authenticated
with check (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
);

drop policy school_staff_update on public.school_staff;
create policy school_staff_update on public.school_staff
for update to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
)
with check (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator','principal']::text[])
);

drop policy school_staff_delete on public.school_staff;
create policy school_staff_delete on public.school_staff
for delete to authenticated
using (
  public.has_institution_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_scope(institution_id, campus_id, division_id,
    array['proprietor','school_administrator']::text[])
);

-- Timetable entries inherit scope from their assigned class.
drop policy timetable_entries_read on public.timetable_entries;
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
        or public.has_demo_workspace_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal','teacher']::text[])
      )
  )
);

drop policy timetable_entries_insert on public.timetable_entries;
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
        or public.has_demo_workspace_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal']::text[])
      )
  )
);

drop policy timetable_entries_update on public.timetable_entries;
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
        or public.has_demo_workspace_scope(sc.institution_id, sc.campus_id, sc.division_id,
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
        or public.has_demo_workspace_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator','principal']::text[])
      )
  )
);

drop policy timetable_entries_delete on public.timetable_entries;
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
        or public.has_demo_workspace_scope(sc.institution_id, sc.campus_id, sc.division_id,
          array['proprietor','school_administrator']::text[])
      )
  )
);
