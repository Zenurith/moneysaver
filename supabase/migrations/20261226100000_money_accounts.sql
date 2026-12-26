-- Money accounts: where the user's money is, such as a bank, cash or e-wallet.
-- A transaction may belong to one. Moving money between two accounts is a
-- transfer, which is neither income nor spending.
begin;

create table public.money_accounts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 40),
  kind text not null check (kind in ('bank', 'cash', 'ewallet')),
  -- The balance when the account was added. Older transactions are not counted.
  opening_balance bigint not null check (opening_balance between 0 and 100000000000),
  created_at timestamptz not null default now(),
  unique (id, user_id)
);
create unique index money_accounts_unique_name
  on public.money_accounts (user_id, lower(btrim(name)));

-- Deleting an account keeps its transactions, without an account.
alter table public.transactions
  add column money_account_id uuid,
  add constraint transactions_money_account foreign key (money_account_id, user_id)
    references public.money_accounts (id, user_id) on delete set null (money_account_id);
create index transactions_by_money_account on public.transactions (money_account_id);

create table public.money_transfers (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- Null once that account is deleted, so the other balance does not change.
  from_account_id uuid,
  to_account_id uuid,
  amount bigint not null check (amount between 1 and 100000000000),
  date date not null,
  created_at timestamptz not null default now(),
  check (from_account_id <> to_account_id),
  foreign key (from_account_id, user_id)
    references public.money_accounts (id, user_id) on delete set null (from_account_id),
  foreign key (to_account_id, user_id)
    references public.money_accounts (id, user_id) on delete set null (to_account_id)
);
create index money_transfers_by_user
  on public.money_transfers (user_id, date desc, created_at desc);
create index money_transfers_by_from on public.money_transfers (from_account_id);
create index money_transfers_by_to on public.money_transfers (to_account_id);

alter table public.money_accounts enable row level security;
alter table public.money_transfers enable row level security;
create policy "Manage own money accounts" on public.money_accounts
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Manage own money transfers" on public.money_transfers
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

revoke all on public.money_accounts, public.money_transfers from anon, authenticated;
grant select, insert, update, delete
  on public.money_accounts, public.money_transfers to authenticated;

-- A transfer whose two accounts are both deleted no longer means anything.
create function public.delete_orphaned_transfers() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  delete from public.money_transfers
    where (from_account_id = old.id and to_account_id is null)
       or (to_account_id = old.id and from_account_id is null);
  return old;
end;
$$;
revoke execute on function public.delete_orphaned_transfers()
  from public, anon, authenticated;
create trigger on_money_account_deleted
  before delete on public.money_accounts
  for each row execute function public.delete_orphaned_transfers();

-- Balances are added up here, because the API returns at most 1,000 rows.
create function public.money_account_balances()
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
  )::bigint
  from public.money_accounts a
  where a.user_id = (select auth.uid())
  order by a.created_at, a.id;
$$;
revoke execute on function public.money_account_balances() from public, anon;
grant execute on function public.money_account_balances() to authenticated;

-- Paying a bill and buying a wishlist item can now name the account. It is
-- optional, so an app that does not send it yet keeps working. The rest of both
-- functions is unchanged.
drop function public.pay_bill(uuid, uuid, date, bigint, date);
create function public.pay_bill(
  p_payment_id uuid, p_bill_id uuid, p_due_date date, p_amount bigint, p_paid_on date,
  p_money_account_id uuid default null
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
    update public.transactions
      set amount = p_amount, date = p_paid_on, money_account_id = p_money_account_id
      where id = paid.transaction_id;
    return;
  end if;

  if bill.id is null or bill.due_date is distinct from p_due_date then
    raise exception 'bill already paid or changed' using errcode = 'MS001';
  end if;

  insert into public.transactions (category_id, type, amount, date, note, money_account_id)
    values (bill.category_id, 'expense', p_amount, p_paid_on, bill.name, p_money_account_id)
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

drop function public.buy_wishlist_item(uuid, uuid, uuid, bigint, date);
create function public.buy_wishlist_item(
  p_transaction_id uuid, p_item_id uuid, p_category_id uuid, p_amount bigint, p_bought_on date,
  p_money_account_id uuid default null
) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  item public.wishlist_items;
begin
  select * into item from public.wishlist_items where id = p_item_id for update;

  if item.status = 'bought' and item.transaction_id = p_transaction_id then
    update public.transactions
      set category_id = p_category_id, amount = p_amount, date = p_bought_on,
        money_account_id = p_money_account_id
      where id = p_transaction_id;
    return;
  end if;

  if item.id is null or item.status <> 'waiting' then
    raise exception 'item already decided or deleted' using errcode = 'MS003';
  end if;

  insert into public.transactions (id, category_id, type, amount, date, note, money_account_id)
    values (p_transaction_id, p_category_id, 'expense', p_amount, p_bought_on, item.name,
      p_money_account_id);
  update public.wishlist_items
    set status = 'bought', transaction_id = p_transaction_id
    where id = item.id;
end;
$$;

revoke execute on function
  public.pay_bill(uuid, uuid, date, bigint, date, uuid),
  public.buy_wishlist_item(uuid, uuid, uuid, bigint, date, uuid)
  from public, anon;
grant execute on function
  public.pay_bill(uuid, uuid, date, bigint, date, uuid),
  public.buy_wishlist_item(uuid, uuid, uuid, bigint, date, uuid)
  to authenticated;

commit;
