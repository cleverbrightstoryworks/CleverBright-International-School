-- Migration 0017: bind the role helper to the participant's own active package.
-- Migration 0016 hardened the scope/context helpers; this closes the matching
-- cross-workspace gap in has_demo_workspace_role itself.

create or replace function public.has_demo_workspace_role(
  requested_institution_id uuid,
  allowed_roles text[] default null
)
returns boolean
language sql stable security definer
set search_path = public, auth, pg_temp
set row_security = off
as $function$
  select exists (
    select 1
    from public.demo_participants dp
    join public.demo_workspaces dw
      on dw.id = dp.demo_workspace_id
    join public.institutions i
      on i.id = dw.institution_id
    join public.demo_account_links dal
      on dal.participant_id = dp.id
    join public.demo_access_packages dap
      on dap.id = dal.package_id
     and dap.demo_workspace_id = dw.id
     and dap.demo_role = dp.demo_role
     and dap.revoked_at is null
     and dap.starts_at <= now()
     and dap.expires_at > now()
    where dp.auth_user_id = (select auth.uid())
      and dp.demo_workspace_id is not null
      and dp.status = 'active'
      and dw.institution_id = requested_institution_id
      and dw.status = 'active'
      and dw.starts_at <= now()
      and dw.expires_at > now()
      and i.status = 'active'
      and (allowed_roles is null or dp.demo_role = any(allowed_roles))
  );
$function$;

revoke all on function public.has_demo_workspace_role(uuid, text[]) from public, anon;
grant execute on function public.has_demo_workspace_role(uuid, text[]) to authenticated;
