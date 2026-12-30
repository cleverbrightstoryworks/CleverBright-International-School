-- Migration 0013: enforce owner-issued demo package campus and division scope.
-- NULL scope IDs mean school-wide access. RLS checks each resource row.

alter table public.demo_access_packages
  add column if not exists campus_id uuid references public.campuses(id) on delete restrict,
  add column if not exists division_id uuid references public.divisions(id) on delete restrict;

comment on column public.demo_access_packages.campus_id is
  'Optional campus boundary for this access package; NULL means all campuses.';
comment on column public.demo_access_packages.division_id is
  'Optional division boundary for this access package; NULL means all divisions.';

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
  if new.campus_id is null and new.division_id is null then
    select dap.campus_id, dap.division_id into previous_scope
    from public.demo_access_packages dap
    where dap.demo_workspace_id = new.demo_workspace_id
    order by dap.created_at desc limit 1;
    if found then
      new.campus_id := previous_scope.campus_id;
      new.division_id := previous_scope.division_id;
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

-- Owner-only provisioning overload. Resolve supplied codes within the newly
-- created institution, then persist the resulting UUID boundaries.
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
  resolved_campus_id uuid;
  resolved_division_id uuid;
begin
  if clean_campus_code is not null then
    if clean_campus_code !~ '^[A-Z0-9_-]{1,30}$' then
      raise exception 'invalid_campus_scope' using errcode = '22023';
    end if;
  end if;
  if clean_division_code is not null then
    if clean_division_code !~ '^[A-Z0-9_-]{1,30}$' then
      raise exception 'invalid_division_scope' using errcode = '22023';
    end if;
  end if;

  select * into result_row
  from public.provision_demo_workspace(
    p_prospect_id, p_institution_slug, p_code_hash, p_package_label,
    p_expires_at, p_max_activations, p_max_concurrent_sessions, p_demo_role
  );

  if clean_campus_code is not null then
    select c.id into resolved_campus_id
    from public.campuses c
    where c.institution_id = result_row.institution_id
      and c.code = clean_campus_code and c.status = 'active';
    if resolved_campus_id is null then
      raise exception 'campus_scope_not_found' using errcode = '22023';
    end if;
  end if;

  if clean_division_code is not null then
    select d.id into resolved_division_id
    from public.divisions d
    where d.institution_id = result_row.institution_id
      and d.code = clean_division_code and d.status = 'active';
    if resolved_division_id is null then
      raise exception 'division_scope_not_found' using errcode = '22023';
    end if;
  end if;

  update public.demo_access_packages dap
  set campus_id = resolved_campus_id, division_id = resolved_division_id
  where dap.code_hash = p_code_hash;

  return query select result_row.workspace_id, result_row.package_id, result_row.institution_id;
end;
$$;

revoke all on function public.provision_demo_workspace(uuid,text,text,text,timestamptz,integer,integer,text,text,text) from public, anon;
grant execute on function public.provision_demo_workspace(uuid,text,text,text,timestamptz,integer,integer,text,text,text) to authenticated;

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
      and (dap.campus_id is null or dap.campus_id = requested_campus_id)
      and (requested_division_id is null or dap.division_id is null or dap.division_id = requested_division_id)
      and (dap.campus_id is null or exists (
        select 1 from public.campuses c
        where c.id = dap.campus_id and c.institution_id = dw.institution_id and c.status = 'active'
      ))
      and (dap.division_id is null or exists (
        select 1 from public.divisions d
        where d.id = dap.division_id and d.institution_id = dw.institution_id and d.status = 'active'
      ))
  );
$$;

-- Subject catalogue rows are division-scoped and shared across campuses.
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
      and (requested_division_id is null or dap.division_id is null or dap.division_id = requested_division_id)
      and (dap.division_id is null or exists (
        select 1 from public.divisions d
        where d.id = dap.division_id and d.institution_id = dw.institution_id and d.status = 'active'
      ))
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
      and dap.campus_id is null and dap.division_id is null
  );
$$;

revoke all on function public.has_demo_workspace_scope(uuid,uuid,uuid,text[]) from public;
revoke all on function public.has_demo_workspace_division_scope(uuid,uuid,text[]) from public;
revoke all on function public.has_demo_workspace_global_role(uuid,text[]) from public;
grant execute on function public.has_demo_workspace_scope(uuid,uuid,uuid,text[]) to authenticated;
grant execute on function public.has_demo_workspace_division_scope(uuid,uuid,text[]) to authenticated;
grant execute on function public.has_demo_workspace_global_role(uuid,text[]) to authenticated;

-- Return only the campus/division resources granted by the participant's
-- active package. This keeps the UI selectors consistent with RLS enforcement.
create or replace function public.get_my_demo_workspaces()
returns table (
  workspace_id uuid, institution_name text, display_label text, demo_role text,
  expires_at timestamptz, divisions text[], campuses text[]
)
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select dw.id, i.name, dp.display_label, dp.demo_role, dw.expires_at,
    coalesce((select array_agg(d.name order by d.name) from public.divisions d
      where d.institution_id = i.id and d.status = 'active'
        and (dap.division_id is null or d.id = dap.division_id)), '{}'::text[]),
    coalesce((select array_agg(c.name order by c.name) from public.campuses c
      where c.institution_id = i.id and c.status = 'active'
        and (dap.campus_id is null or c.id = dap.campus_id)), '{}'::text[])
  from public.demo_participants dp
  join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
  join public.institutions i on i.id = dw.institution_id
  join lateral (
    select package_row.* from public.demo_account_links dal
    join public.demo_access_packages package_row on package_row.id = dal.package_id
    where dal.participant_id = dp.id and package_row.demo_role = dp.demo_role
      and package_row.revoked_at is null
      and package_row.starts_at <= now() and package_row.expires_at > now()
    order by package_row.created_at desc limit 1
  ) dap on true
  where dp.auth_user_id = (select auth.uid()) and dp.status = 'active'
    and dw.status = 'active' and dw.starts_at <= now() and dw.expires_at > now()
    and i.status = 'active';
$$;

create or replace function public.get_my_demo_workspace_context(p_workspace_id uuid)
returns table (
  institution_id uuid, participant_role text, campuses jsonb, divisions jsonb
)
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
  select i.id, dp.demo_role,
    coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name)
      from public.campuses c where c.institution_id = i.id and c.status = 'active'
        and (dap.campus_id is null or c.id = dap.campus_id)), '[]'::jsonb),
    coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name) order by d.name)
      from public.divisions d where d.institution_id = i.id and d.status = 'active'
        and (dap.division_id is null or d.id = dap.division_id)), '[]'::jsonb)
  from public.demo_participants dp
  join public.demo_workspaces dw on dw.id = dp.demo_workspace_id
  join public.institutions i on i.id = dw.institution_id
  join lateral (
    select package_row.* from public.demo_account_links dal
    join public.demo_access_packages package_row on package_row.id = dal.package_id
    where dal.participant_id = dp.id and package_row.demo_role = dp.demo_role
      and package_row.revoked_at is null
      and package_row.starts_at <= now() and package_row.expires_at > now()
    order by package_row.created_at desc limit 1
  ) dap on true
  where dp.demo_workspace_id = p_workspace_id
    and dp.auth_user_id = (select auth.uid()) and dp.status = 'active'
    and dw.status = 'active' and dw.starts_at <= now() and dw.expires_at > now()
    and i.status = 'active';
$$;

-- Admissions and student records: enforce both campus and division boundaries.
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

-- Classes and class-subject assignments inherit their class campus/division.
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

-- Subject catalogue entries are shared across campuses but still division-scoped.
drop policy if exists subjects_read on public.subjects;
create policy subjects_read on public.subjects for select to authenticated
using (
  public.has_institution_role(institution_id,array['proprietor','school_administrator','principal','teacher']::text[])
  or public.has_demo_workspace_division_scope(institution_id,division_id,array['proprietor','school_administrator','principal','teacher']::text[])
);
drop policy if exists subjects_insert on public.subjects;
create policy subjects_insert on public.subjects for insert to authenticated
with check (
  public.has_institution_role(institution_id,array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(institution_id,division_id,array['principal']::text[]))
  or public.has_demo_workspace_division_scope(institution_id,division_id,array['proprietor','school_administrator','principal']::text[])
);
drop policy if exists subjects_update on public.subjects;
create policy subjects_update on public.subjects for update to authenticated
using (
  public.has_institution_role(institution_id,array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(institution_id,division_id,array['principal']::text[]))
  or public.has_demo_workspace_division_scope(institution_id,division_id,array['proprietor','school_administrator','principal']::text[])
)
with check (
  public.has_institution_role(institution_id,array['proprietor','school_administrator']::text[])
  or (division_id is not null and public.has_institution_division_role(institution_id,division_id,array['principal']::text[]))
  or public.has_demo_workspace_division_scope(institution_id,division_id,array['proprietor','school_administrator','principal']::text[])
);
drop policy if exists subjects_delete on public.subjects;
create policy subjects_delete on public.subjects for delete to authenticated
using (
  public.has_institution_role(institution_id,array['proprietor','school_administrator']::text[])
  or public.has_demo_workspace_division_scope(institution_id,division_id,array['proprietor','school_administrator']::text[])
);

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

-- Staff and timetable policies enforce the class or staff row's own scope.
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

-- Calendar rows are institution-wide. Scoped packages may read the calendar,
-- but only a school-wide manager package may change it.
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
