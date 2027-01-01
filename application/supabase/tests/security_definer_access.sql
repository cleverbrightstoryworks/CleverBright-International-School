-- Regression checks for exposed SECURITY DEFINER functions and owner-only RPCs.
-- Run after demo_access_integration.sql in disposable CI PostgreSQL only.
-- This test creates no rows and never targets hosted Supabase.

begin;

-- Every exposed SECURITY DEFINER function must pin search_path and disable
-- row security explicitly because the function owner may bypass table RLS.
do $$
declare
  v_missing text[];
begin
  select array_agg(p.oid::regprocedure::text order by p.oid::regprocedure::text)
    into v_missing
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public'
    and p.prosecdef
    and (
      not exists (
        select 1 from unnest(coalesce(p.proconfig, array[]::text[])) setting
        where setting like 'search_path=%'
      )
      or not exists (
        select 1 from unnest(coalesce(p.proconfig, array[]::text[])) setting
        where setting = 'row_security=off'
      )
    );

  if v_missing is not null then
    raise exception 'SECURITY DEFINER functions missing hardened configuration: %', v_missing;
  end if;

  -- The prospect enrolment RPC is the sole intentionally anonymous entry point.
  if exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prosecdef
      and has_function_privilege('anon', p.oid, 'EXECUTE')
      and p.proname <> 'request_demo_enrollment'
  ) then
    raise exception 'unexpected anonymous EXECUTE on a SECURITY DEFINER function';
  end if;

  if not has_function_privilege(
    'anon',
    'public.request_demo_enrollment(text,text,text,text,text)'::regprocedure,
    'EXECUTE'
  ) then
    raise exception 'public prospect enrolment entry point is no longer executable by anon';
  end if;

  if has_function_privilege(
       'authenticated',
       'public.redeem_demo_access_code(text,text,text)'::regprocedure,
       'EXECUTE'
     ) then
    raise exception 'legacy demo redemption RPC must remain unavailable to authenticated clients';
  end if;

  if has_function_privilege('authenticated', 'public.audit_prospect_changes()'::regprocedure, 'EXECUTE')
     or has_function_privilege('authenticated', 'public.guard_fee_payment_balance()'::regprocedure, 'EXECUTE')
     or has_function_privilege('authenticated', 'public.preserve_demo_package_scope()'::regprocedure, 'EXECUTE')
     or has_function_privilege('authenticated', 'public.validate_timetable_entry()'::regprocedure, 'EXECUTE') then
    raise exception 'trigger-only SECURITY DEFINER function is directly executable by authenticated';
  end if;
end
$$;

-- Use a synthetic, non-owner identity. Owner-only functions are executable
-- by authenticated so the Control Centre can call them, but must reject this
-- identity before reading or mutating owner-controlled records.
select set_config('request.jwt.claim.sub', '77777777-7777-4777-8777-777777777777', true);
select set_config(
  'request.jwt.claims',
  '{"sub":"77777777-7777-4777-8777-777777777777","email":"not-owner@cleverbright.test"}',
  true
);
set local role authenticated;

do $$
begin
  begin
    perform * from public.provision_demo_workspace(
      null::uuid, 'not-owner-test', repeat('a',64), 'ACL test',
      now() + interval '1 day', 1, 1
    );
    raise exception 'non-owner executed base provision_demo_workspace';
  exception when insufficient_privilege then null;
  end;

  begin
    perform * from public.provision_demo_workspace(
      null::uuid, 'not-owner-test', repeat('a',64), 'ACL test',
      now() + interval '1 day', 1, 1, 'principal'
    );
    raise exception 'non-owner executed role-bound provision_demo_workspace';
  exception when insufficient_privilege then null;
  end;

  begin
    perform * from public.provision_demo_workspace(
      null::uuid, 'not-owner-test', repeat('a',64), 'ACL test',
      now() + interval '1 day', 1, 1, 'principal', null, null
    );
    raise exception 'non-owner executed scoped provision_demo_workspace';
  exception when insufficient_privilege then null;
  end;

  begin
    perform * from public.list_demo_access_packages();
    raise exception 'non-owner listed owner demo access packages';
  exception when insufficient_privilege then null;
  end;

  begin
    perform public.renew_demo_access_package(
      '88888888-8888-4888-8888-888888888888'::uuid,
      repeat('b',64), 'ACL test', now() + interval '1 day', 1, 1
    );
    raise exception 'non-owner renewed a demo access package';
  exception when insufficient_privilege then null;
  end;

  begin
    perform public.revoke_demo_access_package(
      '88888888-8888-4888-8888-888888888888'::uuid
    );
    raise exception 'non-owner revoked a demo access package';
  exception when insufficient_privilege then null;
  end;

  begin
    perform public.set_demo_access_expiry(
      '88888888-8888-4888-8888-888888888888'::uuid,
      now() + interval '1 day'
    );
    raise exception 'non-owner changed demo access expiry';
  exception when insufficient_privilege then null;
  end;
end
$$;

rollback;
