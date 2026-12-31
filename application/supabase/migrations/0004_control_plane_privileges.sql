-- Migration 0004: explicitly close default table grants for the control plane.
-- RLS is not a substitute for SQL privileges. This migration removes direct
-- access to credential/session internals and grants only the owner reads needed
-- by the current control-centre screens.

revoke all on table
  public.platform_owners,
  public.prospects,
  public.access_requests,
  public.demo_workspaces,
  public.demo_applications,
  public.demo_workspace_applications,
  public.demo_access_packages,
  public.demo_participants,
  public.demo_account_links,
  public.demo_sessions,
  public.demo_usage_events,
  public.platform_audit_events
from anon, authenticated;

-- The owner control centre uses the authenticated user's JWT. These grants are
-- safe only in combination with the owner-only RLS policies from migration 0001.
grant select on public.platform_owners to authenticated;
grant select, insert, update, delete on public.prospects to authenticated;
grant select on public.demo_workspaces to authenticated;
grant select on public.demo_usage_events to authenticated;
grant select on public.platform_audit_events to authenticated;

-- No direct browser table privileges for access-code hashes, participants,
-- account links, session records, access requests or application configuration.
-- Their trusted operations are exposed through narrowly scoped SECURITY DEFINER
-- RPCs that independently verify auth.uid() and owner/participant membership.

comment on table public.demo_access_packages is
  'Access-code hashes are server-only. Do not grant direct client table access.';
comment on table public.demo_participants is
  'Participant membership is server-only; use authenticated demo RPCs.';
comment on table public.demo_sessions is
  'Session records are server-only; use start, heartbeat and end RPCs.';
