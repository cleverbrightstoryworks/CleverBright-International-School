-- Migration 0013: enforce owner-issued demo package campus and division scope.
-- NULL scope codes mean school-wide access. Scoped packages are checked in RLS,
-- not merely hidden in the interface. Codes are resolved inside the package's
-- own institution, preventing cross-tenant scope references.

alter table public.demo_access_packages
  add column if not exists campus_scope_code text,
  add column if not exists division_scope_code text;

alter table public.demo_access_packages
  add constraint demo_access_packages_campus_scope_code_check
    check (campus_scope_code is null or campus_scope_code ~ '^[A-Z0-9_-]{1,30}$'),
  add constraint demo_access_packages_division_scope_code_check
    check (division_scope_code is null or division_scope_code ~ '^[A-Z0-9_-]{1,30}$');

comment on column public.demo_access_packages.campus_scope_code is
  'Optional campus code within the package workspace institution; NULL means all campuses.';
comment on column public.demo_access_packages.division_scope_code is
  'Optional division code within the package workspace institution; NULL means all divisions.';

-- Renewal creates a replacement package; carry both restrictions forward.
create or replace function public.preserve_demo_package_scope()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
set row_security = off
as $$
declare
  previous_scope record;
begin
  if new.campus_scope_code is null and new.division_scope_code is null then
    select dap.campus_scope_code, dap.division_scope_code
      into previous_scope
    from public.demo_access_packages dap
    where dap.demo_workspace_id = new.demo_workspace_id
    order by dap.created_at desc
    limit 1;

    if found then
      new.campus_scope_code := previous_scope.campus_scope_code;
      new.division_scope_code := previous_scope.division_scope_code;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists preserve_demo_package_scope_before_insert on public.demo_access_packages;
create trigger preserve_demo_package_scope_before_insert
before insert on public.demo_access_packages
for each row execute function public.preserve_demo_package_scope();

revoke all on function public.preserve_demo_package_scope() from public, anon, authenticated;

-- Ten-argument owner-only provisioning RPC. The existing eight-argument
-- overload still performs the atomic tenant/workspace/package creation and
-- binds the trusted role. This overload then validates and binds scope.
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
  result_row record;
  clean_campus_code text := nullif(upper(trim(coalesce(p_campus_code, ''))), '');
  clean_division_code text := nullif(upper(trim(coalesce(p_division_code, ''))), '');
begin
  if clean_campus_code is not null and clean_campus_code !~ '^[A-Z0-9_-]{1,30}$' then
    raise exception 'invalid_campus_scope' using errcode = '22023';
  end if;
  if clean_division_code is not null and clean_division_code !~ '^[A-Z0-9_-]{1,30}$' then
    raise exception 'invalid_division_scope' using errcode = '22023';
  end if;

  select * into result_row
  from public.provision_demo_workspace(
    p_prospect_id, p_institution_slug, p_code_hash, p_package_label,
    p_expires_at, p_max_activations, p_max_concurrent_sessions, p_demo_role
  );

  if clean_campus_code is not null and not exists (
    select 1 from public.campuses c
    where c.institution_id = result_row.institution_id
      and c.code = clean_campus_code and c.status = 'active'
  ) then
    raise exception 'campus_scope_not_found' using errcode = '22023';
  end if;
  if clean_division_code is not null and not exists (
    select 1 from public.divisions d
    where d.institution_id = result_row.institution_id
      and d.code = clean_division_code and d.status = 'active'
  ) then
    raise exception 'division_scope_not_found' using errcode = '22023';
  end if;

  update public.demo_access_packages dap
  set campus_scope_code = clean_campus_code,
      division_scope_code = clean_division_code
  where dap.code_hash = p_code_hash;

  return query select result_row.workspace_id, result_row.package_id, result_row.institution_id;
end;
$$;

revoke all on function public.provision_demo_workspace(uuid,text,text,text,timestamptz,integer,integer,text,text,text) from public, anon;
grant execute on function public.provision_demo_workspace(uuid,text,text,text,timestamptz,integer,integer,text,text,text) to authenticated;

-- Scope-aware package membership. The package's own institution is used to
-- resolve its scope codes, and participant role must match the package role.
create or replace function public.has_demo_workspace_scope(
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
      and dp.demo_role = dap.demo_role
      and (allowed_roles is null or dp.demo_role = any(allowed_roles))
      and dap.revoked_at is null
      and dap.starts_at <= now() and dap.expires_at > now()
      and (
        dap.campus_scope_code is null
        or exists (
          select 1 from public.campuses c
          where c.institution_id = dw.institution_id
            and c.code = dap.campus_scope_code
            and c.id = requested_campus_id
            and c.status = 'active'
        )
      )
      and (
        dap.division_scope_code is null
        or exists (
          select 1 from public.divisions d
          where d.institution_id = dw.institution_id
            and d.code = dap.division_scope_code
            and d.id = requested_division_id
            and d.status = 'active'
        )
      )
  );
$$;

create or replace function public.has_demo_workspace_division_scope(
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
      and dp.demo_role = dap.demo_role
      and (allowed_roles is null or dp.demo_role = any(allowed_roles))
      and dap.revoked_at is null
      and dap.starts_at <= now() and dap.expires_at > now()
      and (
        dap.division_scope_code is null
        or exists (
          select 1 from public.divisions d
          where d.institution_id = dw.institution_id
            and d.code = dap.division_scope_code
            and d.id = requested_division_id
            and d.status = 'active'
        )
      )
  );
$$;

create or replace function public.has_demo_workspace_global_role(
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
    join public.demo_account_links dal on dal.participant_id = dp.id
    join public.demo_access_packages dap on dap.id = dal.package_id
    where dp.auth_user_id = (select auth.uid())
      and dp.status = 'active'
      and dw.institution_id = requested_institution_id
      and dw.status = 'active'
      and dw.starts_at <= now() and dw.expires_at > now()
      and i.status = 'active'
      and dp.demo_role = dap.demo_role
      and (allowed_roles is null or dp.demo_role = any(allowed_roles))
      and dap.revoked_at is null
      and dap.starts_at <= now() and dap.expires_at > now()
      and dap.campus_scope_code is null
      and dap.division_scope_code is null
  );
$$;

revoke all on function public.has_demo_workspace_scope(uuid,uuid,uuid,text[]) from public;
revoke all on function public.has_demo_workspace_division_scope(uuid,uuid,text[]) from public;
revoke all on function public.has_demo_workspace_global_role(uuid,text[]) from public;
grant execute on function public.has_demo_workspace_scope(uuid,uuid,uuid,text[]) to authenticated;
grant execute on function public.has_demo_workspace_division_scope(uuid,uuid,text[]) to authenticated;
grant execute on function public.has_demo_workspace_global_role(uuid,text[]) to authenticated;

-- Admissions and student records: every row is checked against both scope axes.
drop policy if exists admission_enquiries_read on public.admission_enquiries;
create policy admission_enquiries_read on public.admission_enquiries for select to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','admissions_officer']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','admissions_officer']::text[])
);
drop policy if exists admission_enquiries_insert on public.admission_enquiries;
create policy admission_enquiries_insert on public.admission_enquiries for insert to authenticated
with check (
  created_by = (select auth.uid()) and (
    public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','admissions_officer']::text[])
    or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','admissions_officer']::text[])
  )
);
drop policy if exists admission_enquiries_update on public.admission_enquiries;
create policy admission_enquiries_update on public.admission_enquiries for update to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','admissions_officer']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','admissions_officer']::text[])
)
with check (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','admissions_officer']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','admissions_officer']::text[])
);
drop policy if exists admission_enquiries_delete on public.admission_enquiries;
create policy admission_enquiries_delete on public.admission_enquiries for delete to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator']::text[])
);

drop policy if exists students_read on public.students;
create policy students_read on public.students for select to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','teacher','accountant','admissions_officer']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','teacher','accountant','admissions_officer']::text[])
);
drop policy if exists students_insert on public.students;
create policy students_insert on public.students for insert to authenticated
with check (
  created_by = (select auth.uid()) and (
    public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','admissions_officer']::text[])
    or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','admissions_officer']::text[])
  )
);
drop policy if exists students_update on public.students;
create policy students_update on public.students for update to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
)
with check (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
);
drop policy if exists students_delete on public.students;
create policy students_delete on public.students for delete to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator']::text[])
);

-- Academic structure: classes and assignments follow both scope axes.
drop policy if exists school_classes_read on public.school_classes;
create policy school_classes_read on public.school_classes for select to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','teacher','admissions_officer']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','teacher','admissions_officer']::text[])
);
drop policy if exists school_classes_insert on public.school_classes;
create policy school_classes_insert on public.school_classes for insert to authenticated
with check (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
);
drop policy if exists school_classes_update on public.school_classes;
create policy school_classes_update on public.school_classes for update to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
)
with check (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
);
drop policy if exists school_classes_delete on public.school_classes;
create policy school_classes_delete on public.school_classes for delete to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator']::text[])
);

-- Subject catalogues are division-scoped and shared across campuses.
drop policy if exists subjects_read on public.subjects;
create policy subjects_read on public.subjects for select to authenticated
using (
  (division_id is null and (
    public.has_institution_role(institution_id,array['proprietor','school_administrator','principal','teacher']::text[])
    or public.has_demo_workspace_global_role(institution_id,array['proprietor','school_administrator','principal','teacher']::text[])
  ))
  or (division_id is not null and (
    public.has_institution_division_role(institution_id,division_id,array['proprietor','school_administrator','principal','teacher']::text[])
    or public.has_demo_workspace_division_scope(institution_id,division_id,array['proprietor','school_administrator','principal','teacher']::text[])
  ))
);
drop policy if exists subjects_insert on public.subjects;
create policy subjects_insert on public.subjects for insert to authenticated
with check (
  public.has_institution_role(institution_id,array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(institution_id,division_id,array['principal']::text[]))
  or (division_id is null and public.has_demo_workspace_global_role(institution_id,array['proprietor','school_administrator']::text[]))
  or (division_id is not null and public.has_demo_workspace_division_scope(institution_id,division_id,array['proprietor','school_administrator','principal']::text[]))
);
drop policy if exists subjects_update on public.subjects;
create policy subjects_update on public.subjects for update to authenticated
using (
  public.has_institution_role(institution_id,array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(institution_id,division_id,array['principal']::text[]))
  or (division_id is null and public.has_demo_workspace_global_role(institution_id,array['proprietor','school_administrator']::text[]))
  or (division_id is not null and public.has_demo_workspace_division_scope(institution_id,division_id,array['proprietor','school_administrator','principal']::text[]))
)
with check (
  public.has_institution_role(institution_id,array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(institution_id,division_id,array['principal']::text[]))
  or (division_id is null and public.has_demo_workspace_global_role(institution_id,array['proprietor','school_administrator']::text[]))
  or (division_id is not null and public.has_demo_workspace_division_scope(institution_id,division_id,array['proprietor','school_administrator','principal']::text[]))
);
drop policy if exists subjects_delete on public.subjects;
create policy subjects_delete on public.subjects for delete to authenticated
using (
  public.has_institution_role(institution_id,array['proprietor','school_administrator']::text[])
  or (division_id is null and public.has_demo_workspace_global_role(institution_id,array['proprietor','school_administrator']::text[]))
  or (division_id is not null and public.has_demo_workspace_division_scope(institution_id,division_id,array['proprietor','school_administrator']::text[]))
);

-- Class-subject assignment and timetable policies derive scope from the class.
drop policy if exists class_subjects_read on public.class_subjects;
create policy class_subjects_read on public.class_subjects for select to authenticated
using (exists (
  select 1 from public.school_classes sc
  where sc.institution_id=class_subjects.institution_id and sc.id=class_subjects.class_id
    and (
      public.has_institution_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal','teacher']::text[])
      or public.has_demo_workspace_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal','teacher']::text[])
    )
));
drop policy if exists class_subjects_insert on public.class_subjects;
create policy class_subjects_insert on public.class_subjects for insert to authenticated
with check (exists (
  select 1 from public.school_classes sc
  where sc.institution_id=class_subjects.institution_id and sc.id=class_subjects.class_id
    and (
      public.has_institution_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal']::text[])
      or public.has_demo_workspace_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal']::text[])
    )
));
drop policy if exists class_subjects_delete on public.class_subjects;
create policy class_subjects_delete on public.class_subjects for delete to authenticated
using (exists (
  select 1 from public.school_classes sc
  where sc.institution_id=class_subjects.institution_id and sc.id=class_subjects.class_id
    and (
      public.has_institution_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator']::text[])
      or public.has_demo_workspace_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator']::text[])
    )
));

-- Staff and timetable entries use the same class/campus/division boundary.
drop policy if exists school_staff_read on public.school_staff;
create policy school_staff_read on public.school_staff for select to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','teacher']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','teacher']::text[])
);
drop policy if exists school_staff_insert on public.school_staff;
create policy school_staff_insert on public.school_staff for insert to authenticated
with check (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
);
drop policy if exists school_staff_update on public.school_staff;
create policy school_staff_update on public.school_staff for update to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
)
with check (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal']::text[])
);
drop policy if exists school_staff_delete on public.school_staff;
create policy school_staff_delete on public.school_staff for delete to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator']::text[])
);

drop policy if exists timetable_entries_read on public.timetable_entries;
create policy timetable_entries_read on public.timetable_entries for select to authenticated
using (exists (
  select 1 from public.class_subjects cs
  join public.school_classes sc on sc.institution_id=cs.institution_id and sc.id=cs.class_id
  where cs.institution_id=timetable_entries.institution_id and cs.id=timetable_entries.class_subject_id
    and (
      public.has_institution_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal','teacher']::text[])
      or public.has_demo_workspace_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal','teacher']::text[])
    )
));
drop policy if exists timetable_entries_insert on public.timetable_entries;
create policy timetable_entries_insert on public.timetable_entries for insert to authenticated
with check (exists (
  select 1 from public.class_subjects cs
  join public.school_classes sc on sc.institution_id=cs.institution_id and sc.id=cs.class_id
  where cs.institution_id=timetable_entries.institution_id and cs.id=timetable_entries.class_subject_id
    and (
      public.has_institution_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal']::text[])
      or public.has_demo_workspace_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal']::text[])
    )
));
drop policy if exists timetable_entries_update on public.timetable_entries;
create policy timetable_entries_update on public.timetable_entries for update to authenticated
using (exists (
  select 1 from public.class_subjects cs
  join public.school_classes sc on sc.institution_id=cs.institution_id and sc.id=cs.class_id
  where cs.institution_id=timetable_entries.institution_id and cs.id=timetable_entries.class_subject_id
    and (
      public.has_institution_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal']::text[])
      or public.has_demo_workspace_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal']::text[])
    )
))
with check (exists (
  select 1 from public.class_subjects cs
  join public.school_classes sc on sc.institution_id=cs.institution_id and sc.id=cs.class_id
  where cs.institution_id=timetable_entries.institution_id and cs.id=timetable_entries.class_subject_id
    and (
      public.has_institution_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal']::text[])
      or public.has_demo_workspace_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator','principal']::text[])
    )
));
drop policy if exists timetable_entries_delete on public.timetable_entries;
create policy timetable_entries_delete on public.timetable_entries for delete to authenticated
using (exists (
  select 1 from public.class_subjects cs
  join public.school_classes sc on sc.institution_id=cs.institution_id and sc.id=cs.class_id
  where cs.institution_id=timetable_entries.institution_id and cs.id=timetable_entries.class_subject_id
    and (
      public.has_institution_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator']::text[])
      or public.has_demo_workspace_scope(sc.institution_id,sc.campus_id,sc.division_id,array['proprietor','school_administrator']::text[])
    )
));

-- Academic calendar is institution-wide. Scoped packages may read it, but only
-- an unscoped school manager may modify the shared calendar.
drop policy if exists academic_years_demo_manager_write on public.academic_years;
create policy academic_years_demo_manager_write on public.academic_years
for all to authenticated
using (public.has_demo_workspace_global_role(institution_id,array['proprietor','school_administrator','principal']::text[]))
with check (public.has_demo_workspace_global_role(institution_id,array['proprietor','school_administrator','principal']::text[]));
drop policy if exists terms_demo_manager_write on public.terms;
create policy terms_demo_manager_write on public.terms
for all to authenticated
using (public.has_demo_workspace_global_role(institution_id,array['proprietor','school_administrator','principal']::text[]))
with check (public.has_demo_workspace_global_role(institution_id,array['proprietor','school_administrator','principal']::text[]));

