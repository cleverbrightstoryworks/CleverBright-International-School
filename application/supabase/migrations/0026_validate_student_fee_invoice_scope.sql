-- Migration 0026: bind fee invoices to the actual student and fee-schedule scope.
-- RLS checks invoice scope; these checks prevent a caller from declaring a
-- permitted scope while referencing a student or scoped fee schedule elsewhere.

create or replace function public.validate_student_fee_invoice_scope()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
set row_security = off
as $$
declare
  student_campus_id uuid;
  student_division_id uuid;
  schedule_campus_id uuid;
  schedule_division_id uuid;
begin
  select s.campus_id, s.division_id
    into student_campus_id, student_division_id
  from public.students s
  where s.institution_id = new.institution_id
    and s.id = new.student_id;

  if not found then
    raise exception 'invoice_student_not_found' using errcode = '23503';
  end if;

  if new.campus_id is distinct from student_campus_id
     or new.division_id is distinct from student_division_id then
    raise exception 'invoice_student_scope_mismatch' using errcode = '23514';
  end if;

  if new.fee_schedule_id is not null then
    select fs.campus_id, fs.division_id
      into schedule_campus_id, schedule_division_id
    from public.fee_schedules fs
    where fs.institution_id = new.institution_id
      and fs.id = new.fee_schedule_id;

    if not found then
      raise exception 'invoice_fee_schedule_not_found' using errcode = '23503';
    end if;

    if (schedule_campus_id is not null
        and schedule_campus_id is distinct from new.campus_id)
       or (schedule_division_id is not null
        and schedule_division_id is distinct from new.division_id) then
      raise exception 'invoice_fee_schedule_scope_mismatch' using errcode = '23514';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists student_fee_invoices_validate_scope on public.student_fee_invoices;
create trigger student_fee_invoices_validate_scope
before insert or update
on public.student_fee_invoices
for each row execute function public.validate_student_fee_invoice_scope();

revoke all on function public.validate_student_fee_invoice_scope() from public, anon, authenticated;
