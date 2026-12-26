-- Corrections: the difference between the recorded balance of a money account
-- and what is really in it. Neither income nor spending.
begin;

create table public.money_corrections (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  money_account_id uuid not null,
  -- Positive when there was more than recorded, negative when there was less.
  amount bigint not null check (amount <> 0),
  date date not null,
  created_at timestamptz not null default now(),
  foreign key (money_account_id, user_id)
    references public.money_accounts (id, user_id) on delete cascade
);
create index money_corrections_by_user
  on public.money_corrections (user_id, date desc, created_at desc);
create index money_corrections_by_account on public.money_corrections (money_account_id);

alter table public.money_corrections enable row level security;
create policy "Manage own money corrections" on public.money_corrections
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
revoke all on public.money_corrections from anon, authenticated;
grant select, insert, delete on public.money_corrections to authenticated;

-- As before, with corrections added.
create or replace function public.money_account_balances()
returns table (id uuid, name text, kind text, opening_balance bigint, balance bigint)
language sql stable security invoker set search_path = '' as $$
  select a.id, a.name, a.kind, a.opening_balance, (
    a.opening_balance
    + coalesce((
        select sum(case t.type when 'income' then t.amount else -t.amount end)
        from public.transactions t where t.money_account_id = a.id
      ), 0)
    + coalesce((
        select sum(m.amount) from public.money_transfers m where m.to_account_id = a.id
      ), 0)
    - coalesce((
        select sum(m.amount) from public.money_transfers m where m.from_account_id = a.id
      ), 0)
    + coalesce((
        select sum(c.amount) from public.money_corrections c where c.money_account_id = a.id
      ), 0)
  )::bigint
  from public.money_accounts a
  where a.user_id = (select auth.uid())
  order by a.created_at, a.id;
$$;

-- Makes the balance p_balance. The difference is worked out here, because the
-- balance may have changed on another device. Repeating it with the same id
-- replaces the first attempt. A balance that already matches adds nothing.
create function public.correct_money_balance(
  p_correction_id uuid, p_money_account_id uuid, p_balance bigint, p_date date
) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  recorded bigint;
begin
  if p_balance is null or p_balance not between 0 and 100000000000 then
    raise exception 'balance out of range' using errcode = '23514';
  end if;
  -- One correction of an account at a time.
  perform 1 from public.money_accounts where id = p_money_account_id for update;
  if not found then
    raise exception 'money account is gone' using errcode = 'MS005';
  end if;
  delete from public.money_corrections where id = p_correction_id;
  select b.balance into recorded from public.money_account_balances() b
    where b.id = p_money_account_id;
  if p_balance <> recorded then
    insert into public.money_corrections (id, money_account_id, amount, date)
      values (p_correction_id, p_money_account_id, p_balance - recorded, p_date);
  end if;
end;
$$;
revoke execute on function public.correct_money_balance(uuid, uuid, bigint, date)
  from public, anon;
grant execute on function public.correct_money_balance(uuid, uuid, bigint, date)
  to authenticated;

commit;
