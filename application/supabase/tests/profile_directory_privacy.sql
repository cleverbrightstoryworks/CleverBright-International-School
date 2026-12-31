-- Regression tests for the approved institution directory and self-only role boundary.
-- Run after demo_access_integration.sql, which creates the isolated fixtures.
-- This suite runs only against the disposable PostgreSQL service in CI.

begin;
select set_config('request.jwt.claim.sub', '22222222-2222-4222-8222-222222222222', true);
select set_config(
  'request.jwt.claims',
  '{"sub":"22222222-2222-4222-8222-222222222222","email":"admin@prospect.test"}',
  true
);
set local role authenticated;

do $$
declare
  v_institution_id uuid;
  v_visible_profiles integer;
  v_self_profiles integer;
  v_self_roles integer;
  v_phone text;
begin
  select institution_id into v_institution_id
  from public.get_my_institution_profiles()
  limit 1;

  if v_institution_id is null then
    raise exception 'authenticated member could not resolve their own institution';
  end if;

  -- The approved directory projection is institution-wide by design.
  select count(*) into v_visible_profiles
  from public.user_profiles
  where institution_id = v_institution_id;

  if v_visible_profiles < 2
    or not exists (
      select 1 from public.user_profiles
      where institution_id = v_institution_id
        and display_name = 'Demo Administrator Profile'
    )
    or not exists (
      select 1 from public.user_profiles
      where institution_id = v_institution_id
        and display_name = 'Unrelated Member Profile'
    ) then
    raise exception 'institution directory did not expose both approved fixture profiles; found % rows', v_visible_profiles;
  end if;

  -- Private contact data must not be selectable by an authenticated member.
  begin
    execute 'select phone from public.user_profiles limit 1' into v_phone;
    raise exception 'authenticated member unexpectedly selected private profile phone data';
  exception
    when insufficient_privilege then null;
  end;

  -- Role assignments are available only through the caller's self-scoped RPC.
  begin
    execute 'select count(*) from public.role_assignments';
    raise exception 'authenticated member unexpectedly selected role_assignments directly';
  exception
    when insufficient_privilege then null;
  end;

  select count(*) into v_self_profiles
  from public.get_my_institution_profiles();

  if v_self_profiles <> 1 then
    raise exception 'self-profile RPC returned % rows; expected exactly one', v_self_profiles;
  end if;

  select count(*) into v_self_roles
  from public.get_my_institution_roles();

  if v_self_roles <> 1 then
    raise exception 'self-role RPC returned % rows; expected exactly one', v_self_roles;
  end if;
end
$$;

rollback;

-- Anonymous callers must not execute either self-service lookup RPC.
begin;
set local role anon;

do $$
begin
  begin
    perform * from public.get_my_institution_profiles();
    raise exception 'anon unexpectedly executed get_my_institution_profiles';
  exception
    when insufficient_privilege then null;
  end;

  begin
    perform * from public.get_my_institution_roles();
    raise exception 'anon unexpectedly executed get_my_institution_roles';
  exception
    when insufficient_privilege then null;
  end;
end
$$;

rollback;
