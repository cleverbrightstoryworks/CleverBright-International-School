-- Exercise real row-level security as authenticated users, not only helper functions.
-- Run after demo_access_integration.sql, which creates the disposable tenant fixtures.
-- All rows created here are rolled back; this suite is CI-only.

begin;

do $fixtures$
declare
  v_admin_id uuid := '22222222-2222-4222-8222-222222222222';
  v_scoped_id uuid := '44444444-4444-4444-8444-444444444444';
  v_institution_id uuid;
  v_other_institution_id uuid;
  v_campus_id uuid;
  v_other_campus_id uuid;
  v_division_id uuid;
  v_other_division_id uuid;
  v_admission_id uuid;
begin
  select up.institution_id into v_institution_id
  from public.user_profiles up
  where up.auth_user_id = v_admin_id
    and up.display_name = 'Demo Administrator Profile'
    and up.status = 'active';

  select dw.institution_id into v_other_institution_id
  from public.demo_workspaces dw
  join public.prospects p on p.id = dw.prospect_id
  where p.school_name = 'Second Prospect School'
  limit 1;

  select ra.campus_id, ra.division_id
  into v_campus_id, v_division_id
  from public.user_profiles up
  join public.role_assignments ra
    on ra.user_profile_id = up.id
   and ra.institution_id = up.institution_id
  where up.auth_user_id = v_scoped_id
    and up.display_name = 'Scoped Principal'
    and ra.status = 'active'
  limit 1;

  select c.id into v_other_campus_id
  from public.campuses c
  where c.institution_id = v_institution_id
    and c.id <> v_campus_id
  limit 1;

  select d.id into v_other_division_id
  from public.divisions d
  where d.institution_id = v_institution_id
    and d.id <> v_division_id
  limit 1;

  if v_institution_id is null or v_other_institution_id is null
    or v_campus_id is null or v_other_campus_id is null
    or v_division_id is null or v_other_division_id is null then
    raise exception 'required tenant/campus/division fixtures were not created by demo_access_integration.sql';
  end if;

  insert into public.admission_enquiries (
    institution_id, campus_id, division_id,
    student_first_name, student_last_name, guardian_name, source, created_by
  ) values
    (v_institution_id, v_campus_id, v_division_id,
      'RLS Scope Match', 'Fixture', 'RLS Test Guardian', 'other', v_scoped_id),
    (v_institution_id, v_other_campus_id, v_division_id,
      'RLS Scope Other Campus', 'Fixture', 'RLS Test Guardian', 'other', v_scoped_id),
    (v_institution_id, v_campus_id, v_other_division_id,
      'RLS Scope Other Division', 'Fixture', 'RLS Test Guardian', 'other', v_scoped_id),
    (v_institution_id, null, null,
      'RLS Scope Unscoped', 'Fixture', 'RLS Test Guardian', 'other', v_scoped_id),
    (v_other_institution_id, null, null,
      'RLS Other Tenant', 'Fixture', 'RLS Test Guardian', 'other', v_scoped_id);

  insert into public.students (
    institution_id, campus_id, division_id, first_name, last_name, created_by
  ) values
    (v_institution_id, v_campus_id, v_division_id,
      'RLS Scope Match', 'Fixture', v_scoped_id),
    (v_institution_id, v_other_campus_id, v_division_id,
      'RLS Scope Other Campus', 'Fixture', v_scoped_id),
    (v_institution_id, v_campus_id, v_other_division_id,
      'RLS Scope Other Division', 'Fixture', v_scoped_id),
    (v_institution_id, null, null,
      'RLS Scope Unscoped', 'Fixture', v_scoped_id),
    (v_other_institution_id, null, null,
      'RLS Other Tenant', 'Fixture', v_scoped_id);
end
$fixtures$;

-- A school-wide administrator can read its own institution, but never another tenant.
select set_config('request.jwt.claim.sub', '22222222-2222-4222-8222-222222222222', true);
select set_config(
  'request.jwt.claims',
  '{"sub":"22222222-2222-4222-8222-222222222222","email":"admin@prospect.test"}',
  true
);
set local role authenticated;

do $tenant_boundary$
declare
  v_admissions integer;
  v_students integer;
begin
  select count(*) into v_admissions
  from public.admission_enquiries
  where student_first_name like 'RLS %';

  select count(*) into v_students
  from public.students
  where first_name like 'RLS %';

  if v_admissions <> 4 then
    raise exception 'school-wide administrator expected 4 own-tenant enquiries, saw %', v_admissions;
  end if;
  if v_students <> 4 then
    raise exception 'school-wide administrator expected 4 own-tenant students, saw %', v_students;
  end if;
  if exists (
    select 1 from public.admission_enquiries
    where student_first_name = 'RLS Other Tenant'
  ) or exists (
    select 1 from public.students
    where first_name = 'RLS Other Tenant'
  ) then
    raise exception 'authenticated school administrator read records from another institution';
  end if;
end
$tenant_boundary$;

reset role;

-- A campus-and-division-scoped principal sees only the matching rows.
select set_config('request.jwt.claim.sub', '44444444-4444-4444-8444-444444444444', true);
select set_config(
  'request.jwt.claims',
  '{"sub":"44444444-4444-4444-8444-444444444444","email":"scoped.principal@cleverbright.test"}',
  true
);
set local role authenticated;

do $scope_boundary$
declare
  v_admissions integer;
  v_students integer;
begin
  select count(*) into v_admissions
  from public.admission_enquiries
  where student_first_name like 'RLS Scope %';

  select count(*) into v_students
  from public.students
  where first_name like 'RLS Scope %';

  if v_admissions <> 1 or not exists (
    select 1 from public.admission_enquiries
    where student_first_name = 'RLS Scope Match'
  ) then
    raise exception 'scoped principal RLS should expose only the matching admission; saw %', v_admissions;
  end if;

  if v_students <> 1 or not exists (
    select 1 from public.students
    where first_name = 'RLS Scope Match'
  ) then
    raise exception 'scoped principal RLS should expose only the matching student; saw %', v_students;
  end if;

  if exists (
    select 1 from public.admission_enquiries
    where student_first_name in (
      'RLS Scope Other Campus', 'RLS Scope Other Division',
      'RLS Scope Unscoped', 'RLS Other Tenant'
    )
  ) or exists (
    select 1 from public.students
    where first_name in (
      'RLS Scope Other Campus', 'RLS Scope Other Division',
      'RLS Scope Unscoped', 'RLS Other Tenant'
    )
  ) then
    raise exception 'scoped principal RLS exposed a campus, division, unscoped, or foreign-tenant record';
  end if;

  -- WITH CHECK must also prevent writes outside the principal's assigned scope.
  begin
    insert into public.admission_enquiries (
      institution_id, campus_id, division_id,
      student_first_name, student_last_name, guardian_name, source, created_by
    )
    select institution_id, campus_id, division_id,
      'RLS Scope Forbidden Write', 'Fixture', 'RLS Test Guardian', 'other',
      (select auth.uid())
    from public.admission_enquiries
    where student_first_name = 'RLS Scope Match'
    limit 1;
    raise exception 'scoped principal inserted an admission outside the assigned campus/division';
  exception when insufficient_privilege then
    null;
  end;
end
$scope_boundary$;

rollback;
