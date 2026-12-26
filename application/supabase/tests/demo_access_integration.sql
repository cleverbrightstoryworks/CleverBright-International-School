-- Database integration test for migrations 0001–0007.
-- Runs against PostgreSQL with a minimal Supabase Auth compatibility schema.

do $$
declare
  owner_id uuid := '11111111-1111-4111-8111-111111111111';
  participant_id uuid := '22222222-2222-4222-8222-222222222222';
  other_participant_id uuid := '33333333-3333-4333-8333-333333333333';
  prospect_id uuid;
  second_prospect_id uuid;
  workspace_id uuid;
  second_workspace_id uuid;
  package_id uuid;
  new_package_id uuid;
  session_id uuid;
  participant_count integer;
  visible_count integer;
begin
  insert into auth.users (id, email, email_confirmed_at)
  values
    (owner_id, 'owner@cleverbright.test', now()),
    (participant_id, 'admin@prospect.test', now()),
    (other_participant_id, 'outsider@other.test', now());

  insert into public.platform_owners (auth_user_id) values (owner_id);
  insert into public.prospects (school_name) values ('Test Prospect Academy') returning id into prospect_id;
  insert into public.prospects (school_name) values ('Second Prospect School') returning id into second_prospect_id;

  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', owner_id, 'email', 'owner@cleverbright.test')::text, true);

  select provisioned.workspace_id, provisioned.package_id
  into workspace_id, package_id
  from public.provision_demo_workspace(
    prospect_id, 'test-prospect-academy', repeat('a', 64), 'Initial preview',
    now() + interval '14 days', 5, 2
  ) as provisioned;

  if (select count(*) from public.divisions where institution_id =
      (select institution_id from public.demo_workspaces where id = workspace_id)) <> 3 then
    raise exception 'expected nursery, primary and secondary divisions';
  end if;
  if (select count(*) from public.demo_workspace_applications where demo_workspace_id = workspace_id) <> 1 then
    raise exception 'school application was not attached to demo workspace';
  end if;

  select provisioned.workspace_id
  into second_workspace_id
  from public.provision_demo_workspace(
    second_prospect_id, 'second-prospect-school', repeat('d', 64), 'Second preview',
    now() + interval '14 days', 3, 1
  ) as provisioned;

  perform set_config('request.jwt.claim.sub', participant_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', participant_id, 'email', 'admin@prospect.test')::text, true);

  perform public.request_demo_enrollment(
    repeat('a', 64), 'admin@prospect.test', 'Demo Administrator',
    'school_administrator', repeat('b', 64)
  );
  perform public.complete_demo_enrollment(repeat('b', 64));

  select count(*) into visible_count from public.get_my_demo_workspaces();
  if visible_count <> 1 then
    raise exception 'participant must see only their own prospect workspace; saw %', visible_count;
  end if;

  session_id := public.start_demo_session(workspace_id, 'school-platform');
  perform public.record_demo_page_view(session_id, '/demo/' || workspace_id::text || '/admissions');
  perform public.record_demo_heartbeat(session_id, '/demo/' || workspace_id::text || '/admissions');
  perform public.end_demo_session(session_id);

  if not exists (select 1 from public.demo_usage_events where session_id = session_id and event_type = 'page_viewed') then
    raise exception 'module page view was not recorded';
  end if;

  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', owner_id, 'email', 'owner@cleverbright.test')::text, true);

  if (select count(*) from public.list_demo_access_packages()) <> 2 then
    raise exception 'owner package inventory should show both prospect packages';
  end if;

  new_package_id := public.renew_demo_access_package(
    package_id, repeat('c', 64), 'Renewed preview', now() + interval '21 days', 5, 2
  );

  if not exists (select 1 from public.demo_access_packages where id = package_id and revoked_at is not null) then
    raise exception 'previous code was not revoked during renewal';
  end if;
  if not exists (select 1 from public.demo_account_links where package_id = new_package_id and participant_id =
      (select id from public.demo_participants where auth_user_id = participant_id and demo_workspace_id = workspace_id)) then
    raise exception 'active participant was not carried into renewed package';
  end if;

  perform public.revoke_demo_access_package(new_package_id);

  if (select status from public.demo_workspaces where id = workspace_id) <> 'revoked' then
    raise exception 'workspace should be revoked after its final package is revoked';
  end if;
  if (select status from public.demo_participants where auth_user_id = participant_id and demo_workspace_id = workspace_id) <> 'revoked' then
    raise exception 'participant should lose access after final package revocation';
  end if;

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
  if has_function_privilege('anon', 'public.complete_demo_enrollment(text)', 'EXECUTE') then
    raise exception 'anon users must not be able to complete demo enrolment';
  end if;
end;
$$;
