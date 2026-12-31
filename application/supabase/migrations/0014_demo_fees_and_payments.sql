-- Migration 0014: scoped fee schedules, student invoices, and payment ledger.
-- Demonstration records must use fictional learner data. No payment gateway is connected.

-- The composite tenant foreign key below needs a matching unique key.
-- Student IDs are globally unique, but PostgreSQL still requires the exact
-- referenced column set to be backed by a unique constraint.
alter table public.students
  add constraint students_institution_id_id_key unique (institution_id, id);

create table public.fee_schedules (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  campus_id uuid,
  division_id uuid,
  name text not null,
  billing_period text not null,
  amount numeric(12,2) not null check (amount > 0),
  currency_code text not null default 'NGN' check (currency_code ~ '^[A-Z]{3}$'),
  description text,
  status text not null default 'active' check (status in ('active','inactive','archived')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (institution_id, id),
  foreign key (institution_id, campus_id) references public.campuses(institution_id, id) on delete restrict,
  foreign key (institution_id, division_id) references public.divisions(institution_id, id) on delete restrict,
  check (length(trim(name)) between 2 and 120),
  check (length(trim(billing_period)) between 2 and 80),
  check (description is null or length(description) <= 1000)
);

create index fee_schedules_scope_status_idx
  on public.fee_schedules(institution_id, campus_id, division_id, status);

create trigger fee_schedules_set_updated_at
before update on public.fee_schedules
for each row execute function public.set_updated_at();

create table public.student_fee_invoices (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  student_id uuid not null,
  fee_schedule_id uuid,
  campus_id uuid,
  division_id uuid,
  invoice_number text not null default ('INV-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10))),
  description text not null,
  amount_due numeric(12,2) not null check (amount_due > 0),
  currency_code text not null check (currency_code ~ '^[A-Z]{3}$'),
  due_date date not null,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (institution_id, id),
  unique (institution_id, invoice_number),
  foreign key (institution_id, student_id) references public.students(institution_id, id) on delete restrict,
  foreign key (institution_id, fee_schedule_id) references public.fee_schedules(institution_id, id) on delete restrict,
  foreign key (institution_id, campus_id) references public.campuses(institution_id, id) on delete restrict,
  foreign key (institution_id, division_id) references public.divisions(institution_id, id) on delete restrict,
  check (length(trim(description)) between 2 and 180)
);

create index student_fee_invoices_student_idx
  on public.student_fee_invoices(institution_id, student_id, created_at desc);
create index student_fee_invoices_scope_due_idx
  on public.student_fee_invoices(institution_id, campus_id, division_id, due_date);

create table public.fee_payments (
  id uuid primary key default gen_random_uuid(),
  institution_id uuid not null references public.institutions(id) on delete cascade,
  invoice_id uuid not null,
  amount numeric(12,2) not null check (amount > 0),
  currency_code text not null check (currency_code ~ '^[A-Z]{3}$'),
  payment_method text not null check (payment_method in ('cash','bank_transfer','pos','cheque','other')),
  reference text,
  received_on date not null default current_date,
  notes text,
  recorded_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  foreign key (institution_id, invoice_id) references public.student_fee_invoices(institution_id, id) on delete restrict,
  check (reference is null or length(reference) <= 100),
  check (notes is null or length(notes) <= 500)
);

create index fee_payments_invoice_idx
  on public.fee_payments(institution_id, invoice_id, received_on desc);

-- Serialize payments per invoice and prevent overpayment even under concurrent requests.
create or replace function public.guard_fee_payment_balance()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
set row_security = off
as $$
declare
  invoice_row public.student_fee_invoices%rowtype;
  already_paid numeric(12,2);
begin
  select * into invoice_row
  from public.student_fee_invoices
  where id = new.invoice_id and institution_id = new.institution_id
  for update;
  if not found then
    raise exception 'invoice_not_found' using errcode = '23503';
  end if;
  if invoice_row.currency_code <> new.currency_code then
    raise exception 'payment_currency_mismatch' using errcode = '23514';
  end if;
  select coalesce(sum(fp.amount), 0) into already_paid
  from public.fee_payments fp
  where fp.invoice_id = new.invoice_id and fp.institution_id = new.institution_id;
  if already_paid + new.amount > invoice_row.amount_due then
    raise exception 'payment_exceeds_balance' using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger fee_payments_guard_balance
before insert on public.fee_payments
for each row execute function public.guard_fee_payment_balance();

revoke all on function public.guard_fee_payment_balance() from public, anon, authenticated;

alter table public.fee_schedules enable row level security;
alter table public.student_fee_invoices enable row level security;
alter table public.fee_payments enable row level security;

create policy fee_schedules_read on public.fee_schedules
for select to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','accountant']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','accountant']::text[])
);
create policy fee_schedules_insert on public.fee_schedules
for insert to authenticated
with check (
  created_by = (select auth.uid()) and (
    public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','accountant']::text[])
    or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','accountant']::text[])
  )
);
create policy fee_schedules_update on public.fee_schedules
for update to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','accountant']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','accountant']::text[])
)
with check (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','accountant']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','accountant']::text[])
);

create policy student_fee_invoices_read on public.student_fee_invoices
for select to authenticated
using (
  public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','accountant']::text[])
  or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','principal','accountant']::text[])
);
create policy student_fee_invoices_insert on public.student_fee_invoices
for insert to authenticated
with check (
  created_by = (select auth.uid()) and (
    public.has_institution_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','accountant']::text[])
    or public.has_demo_workspace_scope(institution_id,campus_id,division_id,array['proprietor','school_administrator','accountant']::text[])
  )
);

create policy fee_payments_read on public.fee_payments
for select to authenticated
using (
  exists (
    select 1 from public.student_fee_invoices invoice_row
    where invoice_row.id = fee_payments.invoice_id
      and invoice_row.institution_id = fee_payments.institution_id
      and (
        public.has_institution_scope(invoice_row.institution_id,invoice_row.campus_id,invoice_row.division_id,array['proprietor','school_administrator','principal','accountant']::text[])
        or public.has_demo_workspace_scope(invoice_row.institution_id,invoice_row.campus_id,invoice_row.division_id,array['proprietor','school_administrator','principal','accountant']::text[])
      )
  )
);
create policy fee_payments_insert on public.fee_payments
for insert to authenticated
with check (
  recorded_by = (select auth.uid()) and exists (
    select 1 from public.student_fee_invoices invoice_row
    where invoice_row.id = fee_payments.invoice_id
      and invoice_row.institution_id = fee_payments.institution_id
      and invoice_row.currency_code = fee_payments.currency_code
      and (
        public.has_institution_scope(invoice_row.institution_id,invoice_row.campus_id,invoice_row.division_id,array['proprietor','school_administrator','accountant']::text[])
        or public.has_demo_workspace_scope(invoice_row.institution_id,invoice_row.campus_id,invoice_row.division_id,array['proprietor','school_administrator','accountant']::text[])
      )
  )
);

grant select, insert, update on public.fee_schedules to authenticated;
grant select, insert on public.student_fee_invoices to authenticated;
grant select, insert on public.fee_payments to authenticated;
