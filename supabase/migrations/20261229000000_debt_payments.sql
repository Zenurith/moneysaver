-- Payments that belong to a debt, whether they came through a bill or not.
-- Changing or deleting the bill no longer hides or erases them.
begin;

-- Targets for the foreign keys from debt_payments.
alter table public.debts add constraint debts_id_user unique (id, user_id);
alter table public.bill_payments add constraint bill_payments_id_user unique (id, user_id);

alter table public.debts
  -- The user's own day when they entered what is owed. Payments from before it
  -- are already part of that amount.
  add column entered_on date not null default current_date,
  -- Interest up to the last change of the rate, so a new rate leaves the months
  -- before it alone.
  add column interest_before bigint not null default 0,
  add column rate_set_on date;
update public.debts set entered_on = owed_set_at::date;
grant insert (entered_on), update (entered_on) on public.debts to authenticated;

create table public.debt_payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid(),
  debt_id uuid not null,
  -- Deleting the transaction deletes the payment.
  transaction_id uuid not null unique,
  from_bill boolean not null default false,
  -- Null for an extra payment, and once the bill is deleted.
  bill_payment_id uuid,
  created_at timestamptz not null default clock_timestamp(),
  foreign key (debt_id, user_id)
    references public.debts (id, user_id) on delete cascade,
  foreign key (transaction_id, user_id)
    references public.transactions (id, user_id) on delete cascade,
  foreign key (bill_payment_id, user_id)
    references public.bill_payments (id, user_id) on delete set null (bill_payment_id)
);
create index debt_payments_by_debt on public.debt_payments (debt_id, created_at desc);
create index debt_payments_by_bill_payment on public.debt_payments (bill_payment_id);

alter table public.debt_payments enable row level security;
create policy "Manage own debt payments" on public.debt_payments
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
revoke all on public.debt_payments from anon, authenticated;
grant select, delete,
  insert (id, user_id, debt_id, transaction_id, from_bill, bill_payment_id)
  on public.debt_payments to authenticated;

-- The payments made so far through the bill of a debt.
insert into public.debt_payments
    (user_id, debt_id, transaction_id, from_bill, bill_payment_id, created_at)
  select p.user_id, d.id, p.transaction_id, true, p.id, p.created_at
  from public.bill_payments p
  join public.debts d on d.bill_id = p.bill_id
  where p.transaction_id is not null and p.created_at > d.created_at;

-- Paying a bill also records the payment for the debt it pays.
create function public.record_debt_bill_payment() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  insert into public.debt_payments
      (user_id, debt_id, transaction_id, from_bill, bill_payment_id)
    select new.user_id, d.id, new.transaction_id, true, new.id
    from public.debts d where d.bill_id = new.bill_id;
  return new;
end;
$$;
create trigger on_bill_paid
  after insert on public.bill_payments
  for each row when (new.transaction_id is not null)
  execute function public.record_debt_bill_payment();

-- Payments now outlive the bill, so there is nothing left to rescue.
drop trigger on_bill_deleted on public.bills;
drop function public.keep_debt_of_deleted_bill();

drop function public.debt_balances();
create function public.debt_balances()
returns table (
  id uuid, name text, kind text, owed bigint, owed_amount bigint, owed_set_at timestamptz,
  interest_rate int, monthly_payment bigint, bill_id uuid, interest bigint, entered_on date
)
language plpgsql stable security invoker set search_path = '' as $$
declare
  -- The most the table accepts.
  max_owed constant bigint := 100000000000;
  debt public.debts;
  from_day date;
  next_day date;
  months int;
  paid bigint;
  added bigint;
begin
  for debt in
    select d.* from public.debts d
    where d.user_id = (select auth.uid())
    order by d.created_at, d.id
  loop
    id := debt.id;
    name := debt.name;
    kind := debt.kind;
    owed := least(max_owed, debt.owed_amount + debt.interest_before);
    owed_amount := debt.owed_amount;
    owed_set_at := debt.owed_set_at;
    interest_rate := debt.interest_rate;
    monthly_payment := debt.monthly_payment;
    bill_id := debt.bill_id;
    interest := debt.interest_before;
    entered_on := debt.entered_on;

    from_day := debt.entered_on;
    months := 0;
    loop
      months := months + 1;
      -- Counted from the first day, so the 31st returns after a shorter month.
      next_day := case when debt.interest_rate = 0 then 'infinity'::date
        else (debt.entered_on + make_interval(months => months))::date end;
      -- Only payments recorded after the amount was entered, and made on that
      -- day or later. A day after today counts as today.
      select coalesce(sum(t.amount), 0) into paid
        from public.debt_payments p
        join public.transactions t on t.id = p.transaction_id
        where p.debt_id = debt.id and p.created_at > debt.owed_set_at
          and t.date >= debt.entered_on
          and greatest(debt.entered_on, least(t.date, current_date)) >= from_day
          and greatest(debt.entered_on, least(t.date, current_date)) < next_day;
      owed := greatest(0, owed - paid);
      exit when next_day > current_date;
      -- Months up to a change of the rate are in interest_before.
      if debt.rate_set_on is null or next_day > debt.rate_set_on then
        -- A twelfth of the yearly rate, rounded like monthlyInterest() in the app.
        added := least(
          (owed * debt.interest_rate + 60000) / 120000,
          greatest(0, max_owed - owed)
        );
        owed := owed + added;
        interest := interest + added;
      end if;
      from_day := next_day;
    end loop;
    return next;
  end loop;
end;
$$;

-- A new amount already includes every payment and all interest so far.
create or replace function public.stamp_debt_owed() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  new.owed_set_at := clock_timestamp();
  new.interest_before := 0;
  new.rate_set_on := null;
  return new;
end;
$$;

-- Keeps the interest so far when only the rate changes.
create function public.keep_debt_interest() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  new.interest_before := coalesce(
    (select b.interest from public.debt_balances() b where b.id = old.id),
    old.interest_before
  );
  new.rate_set_on := current_date;
  return new;
end;
$$;
-- Runs after on_debt_owed_set, because triggers run in order of their names.
create trigger on_debt_rate_set
  before update of interest_rate on public.debts
  for each row when (
    old.interest_rate <> new.interest_rate and old.owed_set_at = new.owed_set_at
  )
  execute function public.keep_debt_interest();

-- Pays a debt outside its bill: a transaction and the payment, in one step.
create function public.pay_debt(
  p_payment_id uuid, p_debt_id uuid, p_category_id uuid, p_amount bigint, p_paid_on date,
  p_money_account_id uuid default null
) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  debt public.debts;
  paid public.debt_payments;
  new_transaction uuid;
begin
  select * into debt from public.debts where id = p_debt_id for update;
  if debt.id is null then
    raise exception 'debt not found' using errcode = 'MS006';
  end if;
  if p_paid_on < debt.entered_on then
    raise exception 'paid before the balance was entered' using errcode = 'MS007';
  end if;

  -- A retry after a lost reply. Keep one payment, with the latest details.
  select * into paid from public.debt_payments where id = p_payment_id;
  if found then
    update public.transactions
      set category_id = p_category_id, amount = p_amount, date = p_paid_on,
        money_account_id = p_money_account_id
      where id = paid.transaction_id;
    return;
  end if;

  insert into public.transactions (category_id, type, amount, date, note, money_account_id)
    values (p_category_id, 'expense', p_amount, p_paid_on, debt.name, p_money_account_id)
    returning id into new_transaction;
  insert into public.debt_payments (id, debt_id, transaction_id)
    values (p_payment_id, debt.id, new_transaction);
end;
$$;

-- Removes a payment with its transaction. One made through a bill also brings
-- the bill's due date back, so there only the latest can be undone.
create function public.undo_debt_payment(p_payment_id uuid) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  paid public.debt_payments;
begin
  select * into paid from public.debt_payments where id = p_payment_id;
  if not found then return; end if; -- Already undone.
  if paid.bill_payment_id is null then
    delete from public.transactions where id = paid.transaction_id;
  else
    perform public.undo_bill_payment(paid.bill_payment_id);
  end if;
end;
$$;

revoke execute on function
  public.debt_balances(), public.record_debt_bill_payment(), public.keep_debt_interest(),
  public.pay_debt(uuid, uuid, uuid, bigint, date, uuid), public.undo_debt_payment(uuid)
  from public, anon, authenticated;
grant execute on function
  public.debt_balances(),
  public.pay_debt(uuid, uuid, uuid, bigint, date, uuid), public.undo_debt_payment(uuid)
  to authenticated;

commit;
