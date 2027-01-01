-- Authenticated regression coverage for finance, staff and academic scope.
-- Requires demo_access_integration.sql to have seeded the disposable tenant.
-- All fixture writes are rolled back; this test never targets a hosted database.

begin;

do $$
declare
  v_institution_id uuid;
  v_main_campus_id uuid;
  v_satellite_campus_id uuid;
  v_primary_division_id uuid;
  v_academic_year_id uuid;
  v_term_id uuid;
  v_finance_user_id uuid := '66666666-6666-4666-8666-666666666666';
  v_finance_profile_id uuid;
begin
  select up.institution_id into v_institution_id
  from public.user_profiles up
  where up.auth_user_id = '22222222-2222-4222-8222-222222222222'
    and up.display_name = 'Demo Administrator Profile'
  limit 1;

  if v_institution_id is null then
    raise exception 'base integration fixture institution not found';
  end if;

  select id into v_main_campus_id from public.campuses
  where institution_id = v_institution_id and code = 'MAIN';
  select id into v_satellite_campus_id from public.campuses
  where institution_id = v_institution_id and code = 'SATELLITE';
  select id into v_primary_division_id from public.divisions
  where institution_id = v_institution_id and code = 'PRIMARY';
  select id into v_academic_year_id from public.academic_years
  where institution_id = v_institution_id and name = '2026/2027 Test Year';
  select id into v_term_id from public.terms
  where institution_id = v_institution_id and name = 'First Term';

  if v_main_campus_id is null or v_satellite_campus_id is null
     or v_primary_division_id is null or v_academic_year_id is null or v_term_id is null then
    raise exception 'base integration fixture campus, division or academic calendar missing';
  end if;

  insert into auth.users (id, email, email_confirmed_at)
  values (v_finance_user_id, 'scoped.accountant@cleverbright.test', now());

  insert into public.user_profiles (auth_user_id, institution_id, display_name)
  values (v_finance_user_id, v_institution_id, 'Scoped Accountant')
  returning id into strict v_finance_profile_id;

  insert into public.role_assignments (
    institution_id, user_profile_id, role, campus_id, division_id
  ) values (
    v_institution_id, v_finance_profile_id, 'accountant',
    v_main_campus_id, v_primary_division_id
  );

  -- Finance fixtures: matching main-campus records, satellite records, and
  -- deliberately mismatched student/schedule references for negative tests.
  insert into public.students (
    id, institution_id, campus_id, division_id, first_name, last_name
  ) values
    ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', v_institution_id, v_main_campus_id, v_primary_division_id, 'Main', 'Learner'),
    ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', v_institution_id, v_satellite_campus_id, v_primary_division_id, 'Satellite', 'Learner'),
    ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3', v_institution_id, null, null, 'Unscoped', 'Learner');

  insert into public.fee_schedules (
    id, institution_id, campus_id, division_id, name, billing_period, amount, currency_code
  ) values
    ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1', v_institution_id, v_main_campus_id, v_primary_division_id, 'Main tuition', 'Test term', 1000, 'NGN'),
    ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2', v_institution_id, v_satellite_campus_id, v_primary_division_id, 'Satellite tuition', 'Test term', 1000, 'NGN');

  insert into public.student_fee_invoices (
    id, institution_id, student_id, fee_schedule_id, campus_id, division_id,
    description, amount_due, currency_code, due_date
  ) values
    ('cccccccc-cccc-4ccc-8ccc-ccccccccccc1', v_institution_id,
     'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
     v_main_campus_id, v_primary_division_id, 'Main invoice', 1000, 'NGN', current_date + 14),
    ('cccccccc-cccc-4ccc-8ccc-ccccccccccc2', v_institution_id,
     'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
     v_satellite_campus_id, v_primary_division_id, 'Satellite invoice', 1000, 'NGN', current_date + 14);

  insert into public.fee_payments (
    institution_id, invoice_id, amount, currency_code, payment_method, recorded_by
  ) values
    (v_institution_id, 'cccccccc-cccc-4ccc-8ccc-ccccccccccc1', 100, 'NGN', 'cash', v_finance_user_id),
    (v_institution_id, 'cccccccc-cccc-4ccc-8ccc-ccccccccccc2', 100, 'NGN', 'cash', v_finance_user_id);

  insert into public.school_staff (
    institution_id, campus_id, division_id, staff_number, display_name
  ) values
    (v_institution_id, v_main_campus_id, v_primary_division_id, 'RLS-MAIN-01', 'Main Campus Staff'),
    (v_institution_id, v_satellite_campus_id, v_primary_division_id, 'RLS-SAT-01', 'Satellite Campus Staff');

  insert into public.school_classes (
    institution_id, campus_id, division_id, academic_year_id, name, code
  ) values
    (v_institution_id, v_satellite_campus_id, v_primary_division_id,
     v_academic_year_id, 'Satellite RLS Class', 'RLS-SAT');

  -- The existing integration test already created a main-campus class,
  -- subject assignment and timetable entry.
end
$$;

-- A campus/division principal sees only matching staff, classes, assignments
-- and timetable rows; the shared subject catalogue remains unavailable to a
-- campus-bound principal by design.
select set_config('request.jwt.claim.sub', '44444444-4444-4444-8444-444444444444', true);
select set_config(
  'request.jwt.claims',
  '{"sub":"44444444-4444-4444-8444-444444444444","email":"scoped.principal@cleverbright.test"}',
  true
);
set local role authenticated;

do $$
begin
  if not exists (select 1 from public.school_staff where staff_number = 'TCH-001')
     or exists (select 1 from public.school_staff where staff_number = 'RLS-SAT-01') then
    raise exception 'staff RLS did not enforce campus/division scope';
  end if;

  if not exists (select 1 from public.school_classes where code = 'PT-01')
     or exists (select 1 from public.school_classes where code = 'RLS-SAT') then
    raise exception 'class RLS did not enforce campus/division scope';
  end if;

  if not exists (select 1 from public.class_subjects)
     or not exists (select 1 from public.timetable_entries)
     then
    raise exception 'scoped principal could not read in-scope academic assignments';
  end if;

  if exists (select 1 from public.subjects) then
    raise exception 'campus-bound principal unexpectedly accessed shared subject catalogue';
  end if;
end
$$;

reset role;

-- A scoped accountant can read only invoices/payments for the assigned campus
-- and division. The linked student and any scoped fee schedule must match.
select set_config('request.jwt.claim.sub', '66666666-6666-4666-8666-666666666666', true);
select set_config(
  'request.jwt.claims',
  '{"sub":"66666666-6666-4666-8666-666666666666","email":"scoped.accountant@cleverbright.test"}',
  true
);
set local role authenticated;

do $$
declare
  v_institution_id uuid;
  v_main_campus_id uuid;
  v_primary_division_id uuid;
begin
  select profiles.institution_id into v_institution_id
  from public.get_my_institution_profiles() profiles
  limit 1;

  select id into v_main_campus_id from public.campuses
  where institution_id = v_institution_id and code = 'MAIN';
  select id into v_primary_division_id from public.divisions
  where institution_id = v_institution_id and code = 'PRIMARY';

  if (select count(*) from public.student_fee_invoices) <> 1
     or not exists (
       select 1 from public.student_fee_invoices
       where id = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc1'
     )
     or exists (
       select 1 from public.student_fee_invoices
       where id = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc2'
     ) then
    raise exception 'invoice RLS did not isolate finance records by campus/division';
  end if;

  if (select count(*) from public.fee_payments) <> 1
     or not exists (
       select 1 from public.fee_payments
       where invoice_id = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc1'
     ) then
    raise exception 'payment RLS did not inherit the invoice scope';
  end if;

  -- RLS alone would accept these invoice scope fields. The trigger must reject
  -- a student from another (unscoped) boundary and a schedule from another campus.
  begin
    insert into public.student_fee_invoices (
      institution_id, student_id, fee_schedule_id, campus_id, division_id,
      description, amount_due, currency_code, due_date, created_by
    ) values (
      v_institution_id, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3',
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
      v_main_campus_id, v_primary_division_id,
      'Mismatched student test', 1000, 'NGN', current_date + 14, auth.uid()
    );
    raise exception 'invoice accepted a student outside its declared scope';
  exception when check_violation then
    null;
  end;

  begin
    insert into public.student_fee_invoices (
      institution_id, student_id, fee_schedule_id, campus_id, division_id,
      description, amount_due, currency_code, due_date, created_by
    ) values (
      v_institution_id, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
      v_main_campus_id, v_primary_division_id,
      'Mismatched schedule test', 1000, 'NGN', current_date + 14, auth.uid()
    );
    raise exception 'invoice accepted a fee schedule from another campus';
  exception when check_violation then
    null;
  end;

  -- A correctly scoped invoice remains writable by the authorised accountant.
  insert into public.student_fee_invoices (
    institution_id, student_id, fee_schedule_id, campus_id, division_id,
    description, amount_due, currency_code, due_date, created_by
  ) values (
    v_institution_id, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
    v_main_campus_id, v_primary_division_id,
    'Valid scoped invoice test', 1000, 'NGN', current_date + 14, auth.uid()
  );

  -- The principal role is not a finance-write role; it cannot create invoices.

end
$$;

-- Migration 0026 also rejects missing linked records before relying on
-- downstream foreign-key errors. Exercise both INSERT and UPDATE paths.
reset role;

do $invoice_scope_test$
declare
  v_institution_id uuid;
  v_main_campus_id uuid;
  v_primary_division_id uuid;
begin
  select institution_id into v_institution_id
  from public.user_profiles
  where display_name = 'Demo Administrator Profile'
  limit 1;

  select id into v_main_campus_id from public.campuses
  where institution_id = v_institution_id and code = 'MAIN';
  select id into v_primary_division_id from public.divisions
  where institution_id = v_institution_id and code = 'PRIMARY';

  begin
    insert into public.student_fee_invoices (
      institution_id, student_id, fee_schedule_id, campus_id, division_id,
      description, amount_due, currency_code, due_date
    ) values (
      v_institution_id, 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1', null,
      v_main_campus_id, v_primary_division_id,
      'Missing student test', 1000, 'NGN', current_date + 14
    );
    raise exception 'invoice accepted a missing student';
  exception when foreign_key_violation then
    if sqlerrm <> 'invoice_student_not_found' then raise; end if;
  end;

  begin
    insert into public.student_fee_invoices (
      institution_id, student_id, fee_schedule_id, campus_id, division_id,
      description, amount_due, currency_code, due_date
    ) values (
      v_institution_id, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
      'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee2',
      v_main_campus_id, v_primary_division_id,
      'Missing fee schedule test', 1000, 'NGN', current_date + 14
    );
    raise exception 'invoice accepted a missing fee schedule';
  exception when foreign_key_violation then
    if sqlerrm <> 'invoice_fee_schedule_not_found' then raise; end if;
  end;
end
$invoice_scope_test$;

-- Run the trigger-specific UPDATE assertion as the database test owner.
-- The accountant role intentionally lacks UPDATE privilege, so exercising the
-- trigger under that role would only test the GRANT boundary, not trigger logic.
reset role;

do $$
begin
  begin
    update public.student_fee_invoices
    set student_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2'
    where description = 'Valid scoped invoice test';
    raise exception 'invoice UPDATE accepted a student outside its declared scope';
  exception when check_violation then
    null;
  end;

  begin
    update public.student_fee_invoices
    set fee_schedule_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2'
    where description = 'Valid scoped invoice test';
    raise exception 'invoice UPDATE accepted a fee schedule outside its declared scope';
  exception when check_violation then
    null;
  end;
end
$$;

rollback;
