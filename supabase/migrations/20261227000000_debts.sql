-- Debts for the debt planner. A debt can be linked to the bill that pays it.
-- What is still owed is worked out from the bill's payments, so paying, undoing
-- and correcting a payment always count, and nothing stored can drift.
begin;

create table public.debts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 60),
  kind text not null check (kind in ('loan', 'card', 'instalments', 'person')),
  -- What was owed at owed_set_at. Payments recorded after that lower it.
  owed_amount bigint not null check (owed_amount between 0 and 100000000000),
  owed_set_at timestamptz not null default clock_timestamp(),
  -- Per year, in hundredths of a percent: 450 is 4.5%. Zero for a loan means the
  -- instalments already include the interest.
  interest_rate int not null check (interest_rate between 0 and 10000),
  -- Null when nothing regular is paid to a person.
  monthly_payment bigint check (monthly_payment between 1 and 100000000000),
  bill_id uuid,
  created_at timestamptz not null default now(),
  check (monthly_payment is not null or kind = 'person'),
  check (interest_rate = 0 or kind in ('loan', 'card')),
  -- One payment must not lower two debts.
  constraint debts_one_per_bill unique (bill_id),
  foreign key (bill_id, user_id)
    references public.bills (id, user_id) on delete set null (bill_id)
);
create index debts_by_user on public.debts (user_id);

alter table public.debts enable row level security;
create policy "Manage own debts" on public.debts
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
revoke all on public.debts from anon, authenticated;
grant select, delete,
  insert (id, name, kind, owed_amount, interest_rate, monthly_payment, bill_id),
  update (id, name, kind, owed_amount, interest_rate, monthly_payment, bill_id)
  on public.debts to authenticated;

-- A new amount already includes every payment made so far.
create function public.stamp_debt_owed() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  new.owed_set_at := clock_timestamp();
  return new;
end;
$$;
create trigger on_debt_owed_set
  before insert or update of owed_amount on public.debts
  for each row execute function public.stamp_debt_owed();

create function public.debt_balances()
returns table (
  id uuid, name text, kind text, owed bigint, owed_amount bigint, owed_set_at timestamptz,
  interest_rate int, monthly_payment bigint, bill_id uuid
)
language sql stable security invoker set search_path = '' as $$
  select d.id, d.name, d.kind, greatest(0, d.owed_amount - coalesce((
      select sum(t.amount)
      from public.bill_payments p
      join public.transactions t on t.id = p.transaction_id
      where p.bill_id = d.bill_id and p.created_at > d.owed_set_at
    ), 0))::bigint,
    d.owed_amount, d.owed_set_at, d.interest_rate, d.monthly_payment, d.bill_id
  from public.debts d
  where d.user_id = (select auth.uid())
  order by d.created_at, d.id;
$$;

-- Deleting a bill deletes its payments, so what is owed is kept first.
create function public.keep_debt_of_deleted_bill() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  update public.debts d set owed_amount = b.owed, bill_id = null
    from public.debt_balances() b
    where d.bill_id = old.id and b.id = d.id;
  return old;
end;
$$;
create trigger on_bill_deleted
  before delete on public.bills
  -- Not when the whole account is being deleted, because the debts go too.
  for each row when (pg_trigger_depth() = 0) execute function public.keep_debt_of_deleted_bill();

revoke execute on function
  public.debt_balances(), public.stamp_debt_owed(), public.keep_debt_of_deleted_bill()
  from public, anon, authenticated;
grant execute on function public.debt_balances() to authenticated;

commit;
