-- Migration 0002: append-only audit trail for owner-managed prospect records.
-- The trigger records mutations inside PostgreSQL so audit events cannot be
-- skipped by omitting a separate application-level logging call.

create or replace function public.audit_prospect_changes()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
set row_security = off
as $$
declare
  actor_id uuid;
  subject_id uuid;
  action_name text;
  details jsonb;
begin
  select po.id into actor_id
  from public.platform_owners po
  where po.auth_user_id = (select auth.uid())
    and po.status = 'active'
  limit 1;

  if tg_op = 'INSERT' then
    subject_id := new.id;
    action_name := 'prospect.created';
    details := jsonb_build_object(
      'school_name', new.school_name,
      'status', new.status
    );
  elsif tg_op = 'UPDATE' then
    subject_id := new.id;
    action_name := 'prospect.updated';
    details := jsonb_build_object(
      'school_name', new.school_name,
      'status', new.status
    );
  elsif tg_op = 'DELETE' then
    subject_id := old.id;
    action_name := 'prospect.deleted';
    details := jsonb_build_object(
      'school_name', old.school_name,
      'status', old.status
    );
  else
    return null;
  end if;

  insert into public.platform_audit_events (
    actor_owner_id,
    action,
    target_type,
    target_id,
    metadata
  ) values (
    actor_id,
    action_name,
    'prospect',
    subject_id,
    details
  );

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

revoke all on function public.audit_prospect_changes() from public;

drop trigger if exists prospects_audit_changes on public.prospects;
create trigger prospects_audit_changes
after insert or update or delete on public.prospects
for each row execute function public.audit_prospect_changes();

comment on function public.audit_prospect_changes() is
  'Writes an append-only audit event for each owner-managed prospect mutation.';
