-- Database integration test for migrations 0001–0025.
-- Runs against PostgreSQL with a minimal Supabase Auth compatibility schema.

do $$
declare
  v_owner_id uuid := '11111111-1111-4111-8111-111111111111';
  v_participant_id uuid := '22222222-2222-4222-8222-222222222222';
  v_demo_participant_id uuid;
  v_other_participant_id uuid := '33333333-3333-4333-8333-333333333333';
  v_scoped_user_id uuid := '44444444-4444-4444-8444-444444444444';
  v_division_user_id uuid := '55555555-5555-4555-8555-555555555555';
  v_prospect_id uuid;
  v_second_prospect_id uuid;
  v_workspace_id uuid;
  v_second_workspace_id uuid;
  v_second_package_id uuid;
  v_package_id uuid;
  v_new_package_id uuid;
  v_teacher_renewed_package_id uuid;
  v_session_id uuid;
  v_revoked_session_id uuid;
  v_institution_id uuid;
  v_admission_id uuid;
  v_student_id uuid;
  v_fee_schedule_id uuid;
  v_invoice_id uuid;
  v_payment_id uuid;
  v_academic_year_id uuid;
  v_term_id uuid;
  v_class_id uuid;
  v_subject_id uuid;
  v_assignment_id uuid;
  v_division_id uuid;
  v_other_division_id uuid;
  v_campus_id uuid;
  v_other_campus_id uuid;
  v_staff_id uuid;
  v_second_staff_id uuid;
  v_second_class_id uuid;
  v_second_assignment_id uuid;
  v_timetable_id uuid;
  v_visible_count integer;
begin
  insert into auth.users (id, email, email_confirmed_at)
  values
    (v_owner_id, 'owner@cleverbright.test', now()),
    (v_participant_id, 'admin@prospect.test', now()),
    (v_other_participant_id, 'outsider@other.test', now()),
    (v_scoped_user_id, 'scoped.principal@cleverbright.test', now()),
    (v_division_user_id, 'division.principal@cleverbright.test', now());

  insert into public.platform_owners (auth_user_id) values (v_owner_id);
  insert into public.prospects (school_name) values ('Test Prospect Academy') returning id into v_prospect_id;
  insert into public.prospects (school_name) values ('Second Prospect School') returning id into v_second_prospect_id;

  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);

  select provisioned.workspace_id, provisioned.package_id
  into v_workspace_id, v_package_id
  from public.provision_demo_workspace(
    v_prospect_id, 'test-prospect-academy', repeat('a', 64), 'Initial preview',
    now() + interval '14 days', 5, 2
  ) as provisioned;

  if (select count(*) from public.divisions where institution_id =
      (select institution_id from public.demo_workspaces where id = v_workspace_id)) <> 3 then
    raise exception 'expected nursery, primary and secondary divisions';
  end if;
  if (select count(*) from public.demo_workspace_applications where demo_workspace_id = v_workspace_id) <> 1 then
    raise exception 'school application was not attached to demo workspace';
  end if;

  select provisioned.workspace_id, provisioned.package_id into v_second_workspace_id, v_second_package_id
  from public.provision_demo_workspace(
    v_second_prospect_id, 'second-prospect-school', repeat('d', 64), 'Second preview',
    now() + interval '14 days', 3, 1, 'teacher', 'MAIN', 'PRIMARY'
  ) as provisioned;

  if not exists (
    select 1
    from public.demo_access_packages dap
    join public.campuses c on c.id = dap.campus_id
    join public.divisions d on d.id = dap.division_id
    where dap.demo_workspace_id = v_second_workspace_id
      and dap.demo_role = 'teacher'
      and c.code = 'MAIN'
      and d.code = 'PRIMARY'
  ) then
    raise exception 'owner-selected role and campus/division scope were not persisted';
  end if;

  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);

  perform public.request_demo_enrollment(
    repeat('a', 64), 'admin@prospect.test', 'Demo Administrator',
    'school_administrator', repeat('b', 64)
  );
  select participant_id into v_demo_participant_id
  from public.complete_demo_enrollment(repeat('b', 64));

  -- A recipient attempting to request a proprietor role must still receive
  -- the owner-assigned role bound to the package.
  perform public.request_demo_enrollment(
    repeat('a', 64), 'outsider@other.test', 'Untrusted Role Request',
    'proprietor', repeat('c', 64)
  );
  if (select dei.demo_role from public.demo_enrollment_intents dei
      where dei.intent_hash = repeat('c', 64)) <> 'school_administrator' then
    raise exception 'recipient-controlled role escalation was not blocked';
  end if;

  -- The public enrollment endpoint allows at most three pending requests
  -- for one email and package in a rolling 15-minute window.
  perform public.request_demo_enrollment(
    repeat('a', 64), 'throttle@prospect.test', 'Throttle Test',
    'school_administrator', repeat('1', 64)
  );
  perform public.request_demo_enrollment(
    repeat('a', 64), 'throttle@prospect.test', 'Throttle Test',
    'school_administrator', repeat('2', 64)
  );
  perform public.request_demo_enrollment(
    repeat('a', 64), 'throttle@prospect.test', 'Throttle Test',
    'school_administrator', repeat('3', 64)
  );
  begin
    perform public.request_demo_enrollment(
      repeat('a', 64), 'throttle@prospect.test', 'Throttle Test',
      'school_administrator', repeat('4', 64)
    );
    raise exception 'fourth pending enrollment request bypassed the email rate limit';
  exception when sqlstate '42900' then
    null;
  end;

  select count(*) into v_visible_count from public.get_my_demo_workspaces();
  if v_visible_count <> 1 then
    raise exception 'participant must see only their own prospect workspace; saw %', v_visible_count;
  end if;

  select institution_id into v_institution_id
  from public.demo_workspaces where id = v_workspace_id;

  -- The self-scoped profile RPC must return only the caller's own active
  -- institution profile while keeping auth_user_id and phone private.
  insert into public.user_profiles (auth_user_id, institution_id, display_name, phone)
  values
    (v_participant_id, v_institution_id, 'Demo Administrator Profile', '555-0101'),
    (v_other_participant_id, v_institution_id, 'Unrelated Member Profile', '555-0102');

  insert into public.role_assignments (institution_id, user_profile_id, role)
  select v_institution_id, up.id,
    case when up.auth_user_id = v_participant_id then 'school_administrator' else 'teacher' end
  from public.user_profiles up
  where up.institution_id = v_institution_id
    and up.auth_user_id in (v_participant_id, v_other_participant_id);

  select count(*) into v_visible_count from public.get_my_institution_profiles();
  if v_visible_count <> 1 or not exists (
    select 1 from public.get_my_institution_profiles()
    where display_name = 'Demo Administrator Profile'
  ) then
    raise exception 'self profile RPC did not return exactly the authenticated participant profile';
  end if;
  if exists (
    select 1 from public.get_my_institution_profiles()
    where display_name = 'Unrelated Member Profile'
  ) then
    raise exception 'self profile RPC exposed another institution member profile';
  end if;
  select count(*) into v_visible_count from public.get_my_institution_roles();
  if v_visible_count <> 1 or not exists (
    select 1 from public.get_my_institution_roles()
    where role = 'school_administrator'
  ) then
    raise exception 'self role RPC did not return exactly the authenticated participant role';
  end if;
  if exists (select 1 from public.get_my_institution_roles() where role = 'teacher') then
    raise exception 'self role RPC exposed another member role assignment';
  end if;

  perform set_config('request.jwt.claim.sub', v_other_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_other_participant_id, 'email', 'outsider@other.test')::text, true);
  select count(*) into v_visible_count from public.get_my_institution_profiles();
  if v_visible_count <> 1 or not exists (
    select 1 from public.get_my_institution_profiles()
    where display_name = 'Unrelated Member Profile'
  ) then
    raise exception 'self profile RPC did not resolve the second authenticated member independently';
  end if;
  select count(*) into v_visible_count from public.get_my_institution_roles();
  if v_visible_count <> 1 or not exists (
    select 1 from public.get_my_institution_roles() where role = 'teacher'
  ) then
    raise exception 'self role RPC did not return the second member role independently';
  end if;

  -- Suspended role assignments and suspended profiles must not be returned
  -- by either self-scoped lookup.
  update public.role_assignments ra
  set status = 'suspended'
  from public.user_profiles up
  where ra.user_profile_id = up.id
    and up.auth_user_id = v_other_participant_id
    and ra.institution_id = v_institution_id;
  select count(*) into v_visible_count from public.get_my_institution_roles();
  if v_visible_count <> 0 then
    raise exception 'self role RPC returned a suspended role assignment';
  end if;
  update public.role_assignments ra
  set status = 'active'
  from public.user_profiles up
  where ra.user_profile_id = up.id
    and up.auth_user_id = v_other_participant_id
    and ra.institution_id = v_institution_id;

  update public.user_profiles
  set status = 'suspended'
  where auth_user_id = v_other_participant_id
    and institution_id = v_institution_id;
  select count(*) into v_visible_count from public.get_my_institution_profiles();
  if v_visible_count <> 0 then
    raise exception 'self profile RPC returned a suspended profile';
  end if;
  select count(*) into v_visible_count from public.get_my_institution_roles();
  if v_visible_count <> 0 then
    raise exception 'self role RPC returned roles for a suspended profile';
  end if;
  update public.user_profiles
  set status = 'active'
  where auth_user_id = v_other_participant_id
    and institution_id = v_institution_id;

  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);

  if not public.has_demo_workspace_role(
    v_institution_id, array['school_administrator','admissions_officer']::text[]
  ) then
    raise exception 'school administrator should be authorised for admissions';
  end if;
  if public.has_demo_workspace_role(v_institution_id, array['student']::text[]) then
    raise exception 'school administrator must not be treated as a student role';
  end if;

  -- Role checks must stop authorising a participant if the owner-issued
  -- package role no longer matches the participant's bound role.
  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_access_packages
  set demo_role = 'teacher'
  where id = v_package_id;

  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);
  if public.has_demo_workspace_role(v_institution_id, array['school_administrator']::text[]) then
    raise exception 'participant role must not remain authorised after package role changes';
  end if;

  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_access_packages
  set demo_role = 'school_administrator'
  where id = v_package_id;

  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);
  if not public.has_demo_workspace_role(v_institution_id, array['school_administrator']::text[]) then
    raise exception 'restored matching package role should restore participant access';
  end if;

  -- A participant must not inherit access from a package belonging to another
  -- prospect workspace, even if that package is changed to the same role.
  -- Perform owner-managed mutations under the owner JWT; then test as participant.
  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_access_packages
  set demo_role = 'school_administrator'
  where id = v_second_package_id;

  update public.demo_account_links
  set package_id = v_second_package_id
  where participant_id = v_demo_participant_id and package_id = v_package_id;

  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);

  if public.has_demo_workspace_role(v_institution_id, array['school_administrator']::text[]) then
    raise exception 'role helper accepted a package from another workspace';
  end if;
  if exists (
    select 1 from public.get_my_demo_workspaces()
    where workspace_id = v_workspace_id
  ) then
    raise exception 'workspace list exposed a participant without a matching workspace package';
  end if;
  begin
    perform public.start_demo_session(v_workspace_id, 'school-platform');
    raise exception 'session helper accepted a package from another workspace';
  exception when insufficient_privilege then
    null;
  end;
  if public.has_demo_workspace_scope(
    v_institution_id, null, null, array['school_administrator']::text[]
  ) then
    raise exception 'scope helper accepted a package from another workspace';
  end if;
  if public.has_demo_workspace_global_role(
    v_institution_id, array['school_administrator']::text[]
  ) then
    raise exception 'global-role helper accepted a package from another workspace';
  end if;
  if public.has_demo_workspace_division_scope(
    v_institution_id, v_division_id, array['school_administrator']::text[]
  ) then
    raise exception 'division helper accepted a package from another workspace';
  end if;
  if exists (select 1 from public.get_my_demo_workspace_context(v_workspace_id)) then
    raise exception 'workspace context exposed data through a package from another workspace';
  end if;

  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_account_links
  set package_id = v_package_id
  where participant_id = v_demo_participant_id and package_id = v_second_package_id;
  update public.demo_access_packages
  set demo_role = 'teacher'
  where id = v_second_package_id;

  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);

  insert into public.admission_enquiries (
    institution_id, student_first_name, student_last_name,
    guardian_name, guardian_email, source, created_by
  ) values (
    v_institution_id, 'Sample', 'Learner', 'Sample Guardian',
    'guardian@prospect.test', 'website', v_participant_id
  ) returning id into v_admission_id;

  if not exists (
    select 1 from public.admission_enquiries
    where id = v_admission_id and institution_id = v_institution_id and status = 'new'
  ) then
    raise exception 'admissions enquiry was not stored in its school tenant';
  end if;

  insert into public.students (
    institution_id, admission_enquiry_id, first_name, last_name,
    enrollment_date, created_by
  ) values (
    v_institution_id, v_admission_id, 'Sample', 'Learner', current_date, v_participant_id
  ) returning id into v_student_id;

  if not exists (
    select 1 from public.students
    where id = v_student_id and institution_id = v_institution_id
      and admission_enquiry_id = v_admission_id and status = 'active'
  ) then
    raise exception 'student record was not linked to the correct admissions enquiry';
  end if;

  -- Fee schedules, invoices and payments remain inside the prospect tenant.
  insert into public.fee_schedules (
    institution_id, name, billing_period, amount, currency_code, created_by
  ) values (
    v_institution_id, 'Sample tuition', '2026/2027 First Term', 100000, 'NGN', v_participant_id
  ) returning id into v_fee_schedule_id;

  insert into public.student_fee_invoices (
    institution_id, student_id, fee_schedule_id, description,
    amount_due, currency_code, due_date, created_by
  ) values (
    v_institution_id, v_student_id, v_fee_schedule_id, 'Sample tuition',
    100000, 'NGN', current_date + 14, v_participant_id
  ) returning id into v_invoice_id;

  insert into public.fee_payments (
    institution_id, invoice_id, amount, currency_code,
    payment_method, received_on, recorded_by
  ) values (
    v_institution_id, v_invoice_id, 40000, 'NGN',
    'bank_transfer', current_date, v_participant_id
  ) returning id into v_payment_id;

  if (select coalesce(sum(fp.amount), 0) from public.fee_payments fp
      where fp.invoice_id = v_invoice_id) <> 40000 then
    raise exception 'fee payment was not recorded against its invoice';
  end if;

  begin
    insert into public.fee_payments (
      institution_id, invoice_id, amount, currency_code,
      payment_method, received_on, recorded_by
    ) values (
      v_institution_id, v_invoice_id, 70000, 'NGN',
      'cash', current_date, v_participant_id
    );
    raise exception 'payment over the invoice balance was not rejected';
  exception when check_violation then
    null;
  end;

  select id into v_division_id from public.divisions
  where institution_id = v_institution_id order by name limit 1;

  select id into v_other_division_id from public.divisions
  where institution_id = v_institution_id and id <> v_division_id
  order by name limit 1;

  select id into v_campus_id from public.campuses
  where institution_id = v_institution_id and code = 'MAIN';

  insert into public.campuses (institution_id, name, code)
  values (v_institution_id, 'Satellite Campus', 'SATELLITE')
  returning id into v_other_campus_id;

  -- Verify real institution-role helpers enforce campus/division boundaries
  -- and refuse inactive or foreign scope identifiers.
  insert into public.user_profiles (auth_user_id, institution_id, display_name)
  values (v_scoped_user_id, v_institution_id, 'Scoped Principal')
  returning id into v_assignment_id;
  insert into public.role_assignments (
    institution_id, user_profile_id, role, campus_id, division_id
  ) values (
    v_institution_id, v_assignment_id, 'principal', v_campus_id, v_division_id
  );

  perform set_config('request.jwt.claim.sub', v_scoped_user_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_scoped_user_id, 'email', 'scoped.principal@cleverbright.test')::text, true);

  if not public.has_institution_scope(
    v_institution_id, v_campus_id, v_division_id, array['principal']::text[]
  ) then
    raise exception 'scoped institution role should allow its active campus and division';
  end if;
  if public.has_institution_scope(
    v_institution_id, v_other_campus_id, v_division_id, array['principal']::text[]
  ) then
    raise exception 'scoped institution role must not allow another campus';
  end if;
  if public.has_institution_scope(
    v_institution_id, v_campus_id, v_other_division_id, array['principal']::text[]
  ) then
    raise exception 'scoped institution role must not allow another division';
  end if;
  if public.has_institution_scope(
    v_institution_id, null, null, array['principal']::text[]
  ) then
    raise exception 'scoped institution role must not allow unscoped records';
  end if;
  if public.has_institution_scope(
    (select institution_id from public.demo_workspaces where id = v_second_workspace_id),
    v_campus_id, v_division_id, array['principal']::text[]
  ) then
    raise exception 'institution scope helper accepted a different tenant';
  end if;
  if public.has_institution_division_role(
    v_institution_id, v_division_id, array['principal']::text[]
  ) then
    raise exception 'campus-scoped principal must not escape campus scope into campus-less subjects';
  end if;
  if public.has_institution_global_role(
    v_institution_id, array['principal']::text[]
  ) then
    raise exception 'campus/division-scoped principal must not be treated as institution-global';
  end if;

  insert into public.user_profiles (auth_user_id, institution_id, display_name)
  values (v_division_user_id, v_institution_id, 'Division Principal')
  returning id into v_assignment_id;
  insert into public.role_assignments (
    institution_id, user_profile_id, role, campus_id, division_id
  ) values (
    v_institution_id, v_assignment_id, 'principal', null, v_division_id
  );

  perform set_config('request.jwt.claim.sub', v_division_user_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_division_user_id, 'email', 'division.principal@cleverbright.test')::text, true);
  if not public.has_institution_division_role(
    v_institution_id, v_division_id, array['principal']::text[]
  ) then
    raise exception 'division-only principal should access its assigned division';
  end if;
  if public.has_institution_division_role(
    v_institution_id, v_other_division_id, array['principal']::text[]
  ) then
    raise exception 'division-only principal must not access another division';
  end if;
  if public.has_institution_global_role(
    v_institution_id, array['principal']::text[]
  ) then
    raise exception 'division-only principal must not be treated as institution-global';
  end if;

  perform set_config('request.jwt.claim.sub', v_scoped_user_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_scoped_user_id, 'email', 'scoped.principal@cleverbright.test')::text, true);

  update public.campuses set status = 'inactive' where id = v_campus_id;
  if public.has_institution_scope(
    v_institution_id, v_campus_id, v_division_id, array['principal']::text[]
  ) then
    raise exception 'institution scope helper allowed an inactive campus';
  end if;
  update public.campuses set status = 'active' where id = v_campus_id;

  update public.divisions set status = 'inactive' where id = v_division_id;
  if public.has_institution_scope(
    v_institution_id, v_campus_id, v_division_id, array['principal']::text[]
  ) then
    raise exception 'institution scope helper allowed an inactive division';
  end if;
  if public.has_institution_division_role(
    v_institution_id, v_division_id, array['principal']::text[]
  ) then
    raise exception 'division role helper allowed an inactive division';
  end if;
  update public.divisions set status = 'active' where id = v_division_id;

  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_access_packages
  set campus_id = v_campus_id, division_id = v_division_id
  where id = v_package_id;
  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);

  if not public.has_demo_workspace_scope(
    v_institution_id, v_campus_id, v_division_id,
    array['school_administrator']::text[]
  ) then
    raise exception 'scoped demo package should allow its assigned campus and division';
  end if;
  if public.has_demo_workspace_scope(
    v_institution_id, v_other_campus_id, v_division_id,
    array['school_administrator']::text[]
  ) then
    raise exception 'scoped demo package must not allow another campus';
  end if;
  if public.has_demo_workspace_scope(
    v_institution_id, v_campus_id, v_other_division_id,
    array['school_administrator']::text[]
  ) then
    raise exception 'scoped demo package must not allow another division';
  end if;

  if public.has_demo_workspace_scope(
    v_institution_id, null, null,
    array['school_administrator']::text[]
  ) then
    raise exception 'scoped demo package must not access unassigned campus/division records';
  end if;

  -- A division-only package may access its assigned division at any campus,
  -- but must not access records with no division or another division.
  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_access_packages
  set campus_id = null, division_id = v_division_id
  where id = v_package_id;
  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);

  if not public.has_demo_workspace_scope(
    v_institution_id, null, v_division_id,
    array['school_administrator']::text[]
  ) then
    raise exception 'division-only package should allow its assigned division';
  end if;
  if public.has_demo_workspace_scope(
    v_institution_id, null, null,
    array['school_administrator']::text[]
  ) then
    raise exception 'division-only package must not access records with no division';
  end if;
  if public.has_demo_workspace_scope(
    v_institution_id, null, v_other_division_id,
    array['school_administrator']::text[]
  ) then
    raise exception 'division-only package must not access another division';
  end if;

  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_access_packages
  set campus_id = v_campus_id, division_id = v_division_id
  where id = v_package_id;
  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);

  if public.has_demo_workspace_division_scope(
    v_institution_id, v_division_id, array['school_administrator']::text[]
  ) then
    raise exception 'campus-scoped package must not access campus-less division subject records';
  end if;

  -- Remove the campus binding to model a genuinely division-only package.
  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_access_packages
  set campus_id = null, division_id = v_division_id
  where id = v_package_id;
  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);

  if not public.has_demo_workspace_division_scope(
    v_institution_id, null, array['school_administrator']::text[]
  ) then
    raise exception 'division-scoped package should retain access to school-wide subject catalogue entries';
  end if;

  if public.has_demo_workspace_division_scope(
    v_institution_id, v_other_division_id, array['school_administrator']::text[]
  ) then
    raise exception 'shared subject catalogue access must not bypass a specific division restriction';
  end if;

  -- Restore the original campus-and-division package scope for renewal tests.
  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_access_packages
  set campus_id = v_campus_id, division_id = v_division_id
  where id = v_package_id;
  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);

  insert into public.academic_years (
    institution_id, name, starts_on, ends_on, status
  ) values (
    v_institution_id, '2026/2027 Test Year', date '2026-09-01', date '2027-07-31', 'active'
  ) returning id into v_academic_year_id;

  insert into public.terms (
    institution_id, academic_year_id, name, starts_on, ends_on
  ) values (
    v_institution_id, v_academic_year_id, 'First Term',
    date '2026-09-01', date '2026-12-18'
  ) returning id into v_term_id;

  insert into public.school_classes (
    institution_id, campus_id, division_id, academic_year_id, name, code, capacity
  ) values (
    v_institution_id, v_campus_id, v_division_id, v_academic_year_id,
    'Primary Test Class', 'PT-01', 30
  ) returning id into v_class_id;

  insert into public.subjects (
    institution_id, division_id, name, code
  ) values (
    v_institution_id, v_division_id, 'Test Mathematics', 'T-MATH'
  ) returning id into v_subject_id;

  insert into public.class_subjects (
    institution_id, class_id, subject_id, term_id
  ) values (
    v_institution_id, v_class_id, v_subject_id, v_term_id
  ) returning id into v_assignment_id;

  if not exists (
    select 1 from public.class_subjects
    where id = v_assignment_id and institution_id = v_institution_id
  ) then
    raise exception 'academic subject assignment was not stored';
  end if;

  if (select count(*) from public.school_classes
      where institution_id = v_institution_id and division_id = v_division_id) <> 1 then
    raise exception 'class was not scoped to its school division';
  end if;

  insert into public.school_staff (
    institution_id, campus_id, division_id, staff_number, display_name
  ) values (
    v_institution_id, v_campus_id, v_division_id, 'TCH-001', 'Sample Teacher One'
  ) returning id into v_staff_id;

  insert into public.school_staff (
    institution_id, campus_id, division_id, staff_number, display_name
  ) values (
    v_institution_id, v_campus_id, v_division_id, 'TCH-002', 'Sample Teacher Two'
  ) returning id into v_second_staff_id;

  insert into public.timetable_entries (
    institution_id, class_subject_id, teacher_id, day_of_week,
    starts_at, ends_at, room
  ) values (
    v_institution_id, v_assignment_id, v_staff_id, 1,
    time '09:00', time '10:00', 'Room A'
  ) returning id into v_timetable_id;

  if not exists (
    select 1 from public.timetable_entries
    where id = v_timetable_id and teacher_id = v_staff_id and status = 'active'
  ) then
    raise exception 'timetable period or teacher assignment was not stored';
  end if;

  insert into public.school_classes (
    institution_id, campus_id, division_id, academic_year_id, name, code
  ) values (
    v_institution_id, v_campus_id, v_division_id, v_academic_year_id,
    'Primary Second Test Class', 'PT-02'
  ) returning id into v_second_class_id;

  insert into public.class_subjects (
    institution_id, class_id, subject_id, term_id
  ) values (
    v_institution_id, v_second_class_id, v_subject_id, v_term_id
  ) returning id into v_second_assignment_id;

  begin
    insert into public.timetable_entries (
      institution_id, class_subject_id, teacher_id, day_of_week,
      starts_at, ends_at
    ) values (
      v_institution_id, v_second_assignment_id, v_staff_id, 1,
      time '09:30', time '10:30'
    );
    raise exception 'teacher timetable overlap was not rejected';
  exception when sqlstate '23P01' then
    null;
  end;

  begin
    insert into public.timetable_entries (
      institution_id, class_subject_id, teacher_id, day_of_week,
      starts_at, ends_at
    ) values (
      v_institution_id, v_assignment_id, v_second_staff_id, 1,
      time '09:30', time '10:30'
    );
    raise exception 'class timetable overlap was not rejected';
  exception when sqlstate '23P01' then
    null;
  end;

  v_session_id := public.start_demo_session(v_workspace_id, 'school-platform');

  -- A different authenticated user must not record telemetry or terminate
  -- another participant's session, even when they know its UUID.
  perform set_config('request.jwt.claim.sub', v_other_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_other_participant_id, 'email', 'outsider@other.test')::text, true);
  begin
    perform public.record_demo_heartbeat(v_session_id, 'unauthorised');
    raise exception 'another user was allowed to heartbeat a participant session';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.record_demo_page_view(v_session_id, 'unauthorised');
    raise exception 'another user was allowed to record a participant page view';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.end_demo_session(v_session_id);
    raise exception 'another user was allowed to end a participant session';
  exception when insufficient_privilege then
    null;
  end;

  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);
  perform public.record_demo_page_view(v_session_id, '/demo/' || v_workspace_id::text || '/admissions');
  perform public.record_demo_heartbeat(v_session_id, '/demo/' || v_workspace_id::text || '/admissions');
  perform public.end_demo_session(v_session_id);

  if not exists (
    select 1 from public.demo_usage_events due
    where due.session_id = v_session_id and due.event_type = 'page_viewed'
  ) then
    raise exception 'module page view was not recorded';
  end if;

  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);

  if (select count(*) from public.list_demo_access_packages()) <> 2 then
    raise exception 'owner package inventory should show both prospect packages';
  end if;

  v_new_package_id := public.renew_demo_access_package(
    v_package_id, repeat('c', 64), 'Renewed preview', now() + interval '21 days', 5, 2
  );

  -- Renewal must preserve the trusted role and campus/division scope.
  if not exists (
    select 1 from public.demo_access_packages dap
    where dap.id = v_new_package_id
      and dap.campus_id = v_campus_id
      and dap.division_id = v_division_id
      and dap.demo_role = 'school_administrator'
  ) then
    raise exception 'package renewal did not preserve its role and campus/division scope';
  end if;

  v_teacher_renewed_package_id := public.renew_demo_access_package(
    v_second_package_id, repeat('e', 64), 'Teacher renewal', now() + interval '21 days', 3, 1
  );
  if (select dap.demo_role from public.demo_access_packages dap
      where dap.id = v_teacher_renewed_package_id) <> 'teacher' then
    raise exception 'package renewal did not preserve its owner-assigned role';
  end if;

  if not exists (select 1 from public.demo_access_packages where id = v_package_id and revoked_at is not null) then
    raise exception 'previous code was not revoked during renewal';
  end if;
  if not exists (
    select 1 from public.demo_account_links dal
    join public.demo_participants dp on dp.id = dal.participant_id
    where dal.package_id = v_new_package_id
      and dp.auth_user_id = v_participant_id
      and dp.demo_workspace_id = v_workspace_id
      and dp.status = 'active'
  ) then
    raise exception 'active participant was not carried into renewed package';
  end if;

  -- The owner can move an exact expiry later or earlier, and both records stay synchronised.
  perform public.set_demo_access_expiry(v_new_package_id, now() + interval '30 days');
  if (select dap.expires_at <> dw.expires_at
      from public.demo_access_packages dap
      join public.demo_workspaces dw on dw.id = dap.demo_workspace_id
      where dap.id = v_new_package_id) then
    raise exception 'owner expiry extension did not synchronise package and workspace';
  end if;

  perform public.set_demo_access_expiry(v_new_package_id, now() - interval '1 minute');
  if not exists (
    select 1 from public.demo_access_packages dap
    join public.demo_workspaces dw on dw.id = dap.demo_workspace_id
    where dap.id = v_new_package_id
      and dap.expires_at <= now()
      and dap.expires_at = dw.expires_at
  ) then
    raise exception 'owner expiry reduction did not synchronise immediate expiry';
  end if;

  perform public.set_demo_access_expiry(v_new_package_id, now() + interval '21 days');
  if not exists (
    select 1 from public.demo_workspaces dw
    where dw.id = v_workspace_id and dw.status = 'active'
      and dw.expires_at > now()
  ) then
    raise exception 'owner could not restore a non-revoked expired workspace';
  end if;

  -- A session opened under a renewed package must lose all telemetry
  -- privileges immediately when that package is revoked.
  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);
  v_revoked_session_id := public.start_demo_session(v_workspace_id, 'school-platform');

  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  -- Workspace expiry must immediately disable existing-session telemetry and new sessions.
  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_workspaces
  set starts_at = now() - interval '2 minutes',
      expires_at = now() - interval '1 minute'
  where id = v_workspace_id;

  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);
  begin
    perform public.record_demo_heartbeat(v_revoked_session_id, 'after-workspace-expiry');
    raise exception 'expired workspace retained heartbeat access';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.record_demo_page_view(v_revoked_session_id, 'after-workspace-expiry');
    raise exception 'expired workspace retained page-view access';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.start_demo_session(v_workspace_id, 'school-platform');
    raise exception 'expired workspace allowed a new session';
  exception when insufficient_privilege then
    null;
  end;

  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_workspaces
  set starts_at = now() - interval '1 minute',
      expires_at = now() + interval '21 days'
  where id = v_workspace_id;

  -- Expiry must immediately disable existing-session telemetry and new sessions.
  update public.demo_access_packages
  set starts_at = now() - interval '2 minutes',
      expires_at = now() - interval '1 minute'
  where id = v_new_package_id;

  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);
  begin
    perform public.record_demo_heartbeat(v_revoked_session_id, 'after-expiry');
    raise exception 'expired package retained heartbeat access';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.record_demo_page_view(v_revoked_session_id, 'after-expiry');
    raise exception 'expired package retained page-view access';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.start_demo_session(v_workspace_id, 'school-platform');
    raise exception 'expired package allowed a new session';
  exception when insufficient_privilege then
    null;
  end;

  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);
  update public.demo_access_packages
  set starts_at = now() - interval '1 minute',
      expires_at = now() + interval '21 days'
  where id = v_new_package_id;

  perform public.revoke_demo_access_package(v_new_package_id);

  perform set_config('request.jwt.claim.sub', v_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_participant_id, 'email', 'admin@prospect.test')::text, true);
  begin
    perform public.record_demo_heartbeat(v_revoked_session_id, 'after-revocation');
    raise exception 'revoked package retained heartbeat access';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.record_demo_page_view(v_revoked_session_id, 'after-revocation');
    raise exception 'revoked package retained page-view access';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.start_demo_session(v_workspace_id, 'school-platform');
    raise exception 'revoked package allowed a new session';
  exception when insufficient_privilege then
    null;
  end;

  if (select status from public.demo_workspaces where id = v_workspace_id) <> 'revoked' then
    raise exception 'workspace should be revoked after its final package is revoked';
  end if;
  if (select status from public.demo_participants where auth_user_id = v_participant_id and demo_workspace_id = v_workspace_id) <> 'revoked' then
    raise exception 'participant should lose access after final package revocation';
  end if;

  -- Non-owner participants must not reach owner-only package inventory or lifecycle RPCs.
  perform set_config('request.jwt.claim.sub', v_other_participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_other_participant_id, 'email', 'outsider@other.test')::text, true);

  begin
    perform public.list_demo_access_packages();
    raise exception 'non-owner was allowed to list owner package inventory';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.provision_demo_workspace(
      v_prospect_id, 'unauthorised-provision', repeat('f', 64),
      'Unauthorised package', now() + interval '7 days', 1, 1
    );
    raise exception 'non-owner was allowed to provision a demo workspace';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.renew_demo_access_package(
      v_package_id, repeat('d', 64), 'Unauthorised renewal',
      now() + interval '7 days', 1, 1
    );
    raise exception 'non-owner was allowed to renew a demo package';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.revoke_demo_access_package(v_package_id);
    raise exception 'non-owner was allowed to revoke a demo package';
  exception when insufficient_privilege then
    null;
  end;
  begin
    perform public.set_demo_access_expiry(v_teacher_renewed_package_id, now() + interval '30 days');
    raise exception 'non-owner was allowed to change demo expiry';
  exception when insufficient_privilege then
    null;
  end;

  perform set_config('request.jwt.claim.sub', v_owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_owner_id, 'email', 'owner@cleverbright.test')::text, true);

  if has_table_privilege('authenticated', 'public.demo_access_packages', 'SELECT') then
    raise exception 'authenticated users must not have direct access to access-code hashes';
  end if;
  if has_table_privilege('authenticated', 'public.demo_sessions', 'SELECT') then
    raise exception 'authenticated users must not have direct access to session records';
  end if;
  if has_table_privilege('authenticated', 'public.demo_participants', 'SELECT') then
    raise exception 'authenticated users must not have direct access to participant internals';
  end if;
  if not has_function_privilege('anon', 'public.request_demo_enrollment(text,text,text,text,text)', 'EXECUTE') then
    raise exception 'anon users must be able to request code-gated email verification';
  end if;
  if has_function_privilege('authenticated', 'public.redeem_demo_access_code(text,text,text)', 'EXECUTE') then
    raise exception 'legacy immediate redemption must be disabled';
  end if;
  if has_function_privilege('anon', 'public.complete_demo_enrollment(text)', 'EXECUTE') then
    raise exception 'anon users must not be able to complete demo enrolment';
  end if;

  -- Profile and role tables expose only approved directory columns to browser users.
  if has_table_privilege('authenticated', 'public.user_profiles', 'SELECT') then
    raise exception 'authenticated users must not have unrestricted profile table SELECT';
  end if;
  if has_table_privilege('authenticated', 'public.role_assignments', 'SELECT') then
    raise exception 'authenticated users must not have unrestricted role assignment table SELECT';
  end if;
  if not has_column_privilege('authenticated', 'public.user_profiles', 'display_name', 'SELECT') then
    raise exception 'approved profile directory display_name column must remain readable';
  end if;
  if has_column_privilege('authenticated', 'public.user_profiles', 'auth_user_id', 'SELECT') then
    raise exception 'profile auth_user_id must not be directly readable by authenticated users';
  end if;
  if has_column_privilege('authenticated', 'public.user_profiles', 'phone', 'SELECT') then
    raise exception 'profile phone must not be directly readable by authenticated users';
  end if;
  if has_column_privilege('authenticated', 'public.role_assignments', 'role', 'SELECT') then
    raise exception 'role assignments must not be directly readable by authenticated users';
  end if;
  if not has_function_privilege('authenticated', 'public.get_my_institution_profiles()', 'EXECUTE') then
    raise exception 'authenticated portal users must be able to call the self profile RPC';
  end if;
  if has_function_privilege('anon', 'public.get_my_institution_profiles()', 'EXECUTE') then
    raise exception 'anonymous users must not be able to call the self profile RPC';
  end if;
  if not has_function_privilege('authenticated', 'public.get_my_institution_roles()', 'EXECUTE') then
    raise exception 'authenticated portal users must be able to call the self role RPC';
  end if;
  if has_function_privilege('anon', 'public.get_my_institution_roles()', 'EXECUTE') then
    raise exception 'anonymous users must not be able to call the self role RPC';
  end if;
end;
$$;
