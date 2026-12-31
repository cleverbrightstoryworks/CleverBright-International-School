-- Migration 0019: platform-owner exact demo expiry control.
-- One owner-selected expiry is applied atomically to both the package and its workspace.

create or replace function public.set_demo_access_expiry(
  p_package_id uuid,
  p_expires_at timestamptz
)
returns void
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  owner_id uuid;
  package_row public.demo_access_packages%rowtype;
  workspace_row public.demo_workspaces%rowtype;
  old_package_expiry timestamptz;
  old_workspace_expiry timestamptz;
begin
  select po.id into owner_id
  from public.platform_owners po
  where po.auth_user_id = (select auth.uid())
    and po.status = 'active'
  limit 1;

  if owner_id is null then
    raise exception 'not_authorized' using errcode = '42501';
  end if;

  if p_expires_at is null then
    raise exception 'invalid_expiry' using errcode = '22023';
  end if;

  select dap.* into package_row
  from public.demo_access_packages dap
  where dap.id = p_package_id
  for update;

  if not found then
    raise exception 'package_not_found' using errcode = 'P0002';
  end if;

  if package_row.revoked_at is not null then
    raise exception 'revoked_package_cannot_be_reactivated' using errcode = '42501';
  end if;

  select dw.* into workspace_row
  from public.demo_workspaces dw
  where dw.id = package_row.demo_workspace_id
  for update;

  if not found or workspace_row.status in ('revoked', 'archived') then
    raise exception 'workspace_unavailable' using errcode = '42501';
  end if;

  old_package_expiry := package_row.expires_at;
  old_workspace_expiry := workspace_row.expires_at;

  -- Keep the validity-window constraint intact when the owner moves expiry
  -- into the past (or before a scheduled start). A past expiry is an immediate
  -- end, so the corresponding start boundary must remain earlier than it.
  update public.demo_access_packages
  set expires_at = p_expires_at,
      starts_at = least(starts_at, p_expires_at - interval '1 microsecond')
  where id = package_row.id;

  update public.demo_workspaces
  set expires_at = p_expires_at,
      starts_at = least(starts_at, p_expires_at - interval '1 microsecond'),
      status = case
        when status = 'expired' and p_expires_at > now() then 'active'
        else status
      end
  where id = workspace_row.id;

  insert into public.platform_audit_events (
    actor_owner_id, action, target_type, target_id, metadata
  ) values (
    owner_id, 'demo.access_expiry_changed', 'demo_access_package', package_row.id,
    jsonb_build_object(
      'workspace_id', workspace_row.id,
      'previous_package_expiry', old_package_expiry,
      'previous_workspace_expiry', old_workspace_expiry,
      'new_expiry', p_expires_at,
      'immediate_expiry', p_expires_at <= now()
    )
  );
end;
$$;

revoke all on function public.set_demo_access_expiry(uuid, timestamptz) from public, anon;
grant execute on function public.set_demo_access_expiry(uuid, timestamptz) to authenticated;

comment on function public.set_demo_access_expiry(uuid, timestamptz) is
  'Platform-owner-only exact expiry control. Atomically sets both demo package and workspace expiry; past timestamps immediately block access, future timestamps extend or restore a non-revoked expired demo.';
