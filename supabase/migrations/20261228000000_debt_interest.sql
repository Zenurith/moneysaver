-- Adds estimated interest to what is owed. It is worked out from the amount the
-- user last entered every time the debts are read, never stored, so paying,
-- undoing and correcting a payment still always count.
begin;

-- Dropped first, because the result has a new column.
drop function public.debt_balances();
create function public.debt_balances()
returns table (
  id uuid, name text, kind text, owed bigint, owed_amount bigint, owed_set_at timestamptz,
  interest_rate int, monthly_payment bigint, bill_id uuid, interest bigint
)
language plpgsql stable security invoker set search_path = '' as $$
declare
  -- The most the table accepts, because deleting a bill stores what is owed.
  max_owed constant bigint := 100000000000;
  debt public.debts;
  first_day date;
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
    owed := debt.owed_amount;
    owed_amount := debt.owed_amount;
    owed_set_at := debt.owed_set_at;
    interest_rate := debt.interest_rate;
    monthly_payment := debt.monthly_payment;
    bill_id := debt.bill_id;
    interest := 0;

    first_day := debt.owed_set_at::date;
    from_day := first_day;
    months := 0;
    loop
      months := months + 1;
      -- Counted from the first day, so the 31st returns after a shorter month.
      next_day := case when debt.interest_rate = 0 then 'infinity'::date
        else (first_day + make_interval(months => months))::date end;
      -- Payments recorded since the amount was entered, on the day they were
      -- made. A day before that amount or after today is moved to fit.
      select coalesce(sum(t.amount), 0) into paid
        from public.bill_payments p
        join public.transactions t on t.id = p.transaction_id
        where p.bill_id = debt.bill_id and p.created_at > debt.owed_set_at
          and greatest(first_day, least(t.date, current_date)) >= from_day
          and greatest(first_day, least(t.date, current_date)) < next_day;
      owed := greatest(0, owed - paid);
      exit when next_day > current_date;
      -- A twelfth of the yearly rate, rounded like monthlyInterest() in the app.
      added := least(
        (owed * debt.interest_rate + 60000) / 120000,
        greatest(0, max_owed - owed)
      );
      owed := owed + added;
      interest := interest + added;
      from_day := next_day;
    end loop;
    return next;
  end loop;
end;
$$;

revoke execute on function public.debt_balances() from public, anon, authenticated;
grant execute on function public.debt_balances() to authenticated;

commit;
