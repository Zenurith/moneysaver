-- Progress of a debt since it was added, and bills that have ended.
begin;

-- A repeating bill without a due date has ended. It keeps its payments, and a
-- new due date starts it again.
alter table public.bills drop constraint bills_check;

-- What was paid on a debt from a day on, also before the balance was updated.
create function public.debt_paid_since(p_debt_id uuid, p_from date) returns bigint
language sql stable security invoker set search_path = '' as $$
  select coalesce(sum(t.amount), 0)::bigint
    from public.debt_payments p
    join public.transactions t on t.id = p.transaction_id
    where p.debt_id = p_debt_id and t.date >= p_from;
$$;

-- What was owed when the debt was added, and the user's own day then. Users
-- cannot set these themselves.
alter table public.debts
  add column started_owed bigint,
  add column started_on date;
-- Earlier balances were not kept, so this adds the payments made before the
-- last one. It is exact for a debt whose balance was never updated.
update public.debts d set started_on = least(d.entered_on, d.created_at::date);
update public.debts d set started_owed = d.owed_amount + coalesce((
  select sum(t.amount)
    from public.debt_payments p
    join public.transactions t on t.id = p.transaction_id
    where p.debt_id = d.id and p.created_at <= d.owed_set_at and t.date >= d.started_on
), 0);
alter table public.debts
  alter column started_owed set not null,
  alter column started_on set not null;

-- A new amount already includes every payment and all interest so far.
create or replace function public.stamp_debt_owed() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  new.owed_set_at := clock_timestamp();
  new.interest_before := 0;
  new.rate_set_on := null;
  if tg_op = 'INSERT' then
    new.started_owed := new.owed_amount;
    new.started_on := new.entered_on;
  elsif new.entered_on <= old.started_on then
    -- On the day the debt was added it corrects the first amount. Payments made
    -- by then are already taken off it, but still count as progress.
    new.started_on := new.entered_on;
    new.started_owed := new.owed_amount
      + public.debt_paid_since(new.id, new.entered_on);
  end if;
  return new;
end;
$$;

drop function public.debt_balances();
create function public.debt_balances()
returns table (
  id uuid, name text, kind text, owed bigint, owed_amount bigint, owed_set_at timestamptz,
  interest_rate int, monthly_payment bigint, bill_id uuid, interest bigint, entered_on date,
  started_owed bigint, paid_total bigint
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
    started_owed := debt.started_owed;
    paid_total := public.debt_paid_since(debt.id, debt.started_on);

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

revoke execute on function public.debt_balances(), public.debt_paid_since(uuid, date)
  from public, anon, authenticated;
grant execute on function public.debt_balances(), public.debt_paid_since(uuid, date)
  to authenticated;

commit;
