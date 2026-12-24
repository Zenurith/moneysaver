-- Bills and commitments. Paying one adds a transaction and moves the bill to
-- its next due date, all in one step, so the two can never disagree.
begin;

-- Target for the foreign key from bill_payments.
alter table public.transactions add constraint transactions_id_user unique (id, user_id);

create table public.bills (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 60),
  category_id uuid not null,
  type text not null default 'expense' check (type = 'expense'),
  amount bigint not null check (amount between 1 and 100000000000),
  repeat text not null check (repeat in ('none', 'weekly', 'monthly', 'yearly')),
  -- The next date to pay. Null once a bill that does not repeat is paid.
  due_date date,
  -- The day chosen by the user, so the 31st returns after a shorter month.
  due_day int not null check (due_day between 1 and 31),
  created_at timestamptz not null default now(),
  check (due_date is not null or repeat = 'none'),
  unique (id, user_id),
  -- A category used by a bill cannot be deleted.
  foreign key (category_id, user_id, type)
    references public.categories (id, user_id, type)
);
create index bills_by_user on public.bills (user_id, due_date);
create index bills_by_category on public.bills (category_id);

create table public.bill_payments (
  id uuid primary key,
  user_id uuid not null default auth.uid(),
  bill_id uuid not null,
  -- The due date this payment covered. Undoing it brings that date back.
  due_date date not null,
  -- Null if the user deletes the transaction themselves.
  transaction_id uuid,
  created_at timestamptz not null default clock_timestamp(),
  foreign key (bill_id, user_id)
    references public.bills (id, user_id) on delete cascade,
  foreign key (transaction_id, user_id)
    references public.transactions (id, user_id) on delete set null (transaction_id)
);
create index bill_payments_by_bill on public.bill_payments (bill_id, created_at desc);
create index bill_payments_by_transaction on public.bill_payments (transaction_id);

alter table public.bills enable row level security;
alter table public.bill_payments enable row level security;
create policy "Manage own bills" on public.bills
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Manage own bill payments" on public.bill_payments
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

revoke all on public.bills, public.bill_payments from anon, authenticated;
grant select, insert, update, delete on public.bills to authenticated;
grant select, insert, delete on public.bill_payments to authenticated;

-- Both functions run with the caller's own rights, so the access rules apply.
-- p_due_date is the date the user saw. If the bill has moved on since, it was
-- paid elsewhere and is refused with MS001.
create function public.pay_bill(
  p_payment_id uuid, p_bill_id uuid, p_due_date date, p_amount bigint, p_paid_on date
) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  bill public.bills;
  paid public.bill_payments;
  new_transaction uuid;
  next_month date;
  next_due date;
begin
  select * into bill from public.bills where id = p_bill_id for update;

  -- A retry after a lost reply. Keep one payment, with the latest details.
  select * into paid from public.bill_payments where id = p_payment_id;
  if found then
    update public.transactions set amount = p_amount, date = p_paid_on
      where id = paid.transaction_id;
    return;
  end if;

  if bill.id is null or bill.due_date is distinct from p_due_date then
    raise exception 'bill already paid or changed' using errcode = 'MS001';
  end if;

  insert into public.transactions (category_id, type, amount, date, note)
    values (bill.category_id, 'expense', p_amount, p_paid_on, bill.name)
    returning id into new_transaction;
  insert into public.bill_payments (id, bill_id, due_date, transaction_id)
    values (p_payment_id, bill.id, bill.due_date, new_transaction);

  if bill.repeat = 'weekly' then
    next_due := bill.due_date + 7;
  elsif bill.repeat in ('monthly', 'yearly') then
    next_month := date_trunc('month', bill.due_date::timestamp)
      + case bill.repeat when 'monthly' then interval '1 month' else interval '1 year' end;
    -- The chosen day, or the last day of a shorter month.
    next_due := least(
      next_month + bill.due_day - 1,
      (next_month + interval '1 month')::date - 1
    );
  end if;
  update public.bills set due_date = next_due where id = bill.id;
end;
$$;

-- Removes a bill's latest payment with its transaction. Only the latest, so
-- due dates always go back in order.
create function public.undo_bill_payment(p_payment_id uuid) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  paid public.bill_payments;
begin
  select * into paid from public.bill_payments where id = p_payment_id;
  if not found then return; end if; -- Already undone.
  perform 1 from public.bills where id = paid.bill_id for update;
  if exists (
    select 1 from public.bill_payments
    where bill_id = paid.bill_id and created_at > paid.created_at
  ) then
    raise exception 'not the latest payment' using errcode = 'MS002';
  end if;
  delete from public.bill_payments where id = paid.id;
  if not found then return; end if; -- Undone on another device meanwhile.
  delete from public.transactions where id = paid.transaction_id;
  update public.bills set due_date = paid.due_date where id = paid.bill_id;
end;
$$;

revoke execute on function
  public.pay_bill(uuid, uuid, date, bigint, date), public.undo_bill_payment(uuid)
  from public, anon;
grant execute on function
  public.pay_bill(uuid, uuid, date, bigint, date), public.undo_bill_payment(uuid)
  to authenticated;

commit;
