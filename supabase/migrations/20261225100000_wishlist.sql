-- Wishlist: things to wait for before deciding to buy or skip them. Buying one
-- adds a transaction in the same step, so the two can never disagree.
begin;

create table public.wishlist_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 60),
  price bigint not null check (price between 1 and 100000000000),
  reason text not null default '' check (char_length(reason) <= 200),
  kind text not null check (kind in ('need', 'want')),
  -- The wait is counted from the user's own calendar day, sent by the app.
  added_on date not null,
  wait_days int not null check (wait_days between 1 and 365),
  status text not null default 'waiting' check (status in ('waiting', 'bought', 'skipped')),
  -- Null unless bought, or if the user deletes the transaction themselves.
  transaction_id uuid,
  created_at timestamptz not null default now(),
  check (transaction_id is null or status = 'bought'),
  foreign key (transaction_id, user_id)
    references public.transactions (id, user_id) on delete set null (transaction_id)
);
create index wishlist_items_by_user on public.wishlist_items (user_id);
create index wishlist_items_by_transaction on public.wishlist_items (transaction_id);

alter table public.wishlist_items enable row level security;
create policy "Manage own wishlist items" on public.wishlist_items
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

revoke all on public.wishlist_items from anon, authenticated;
grant select, insert, update, delete on public.wishlist_items to authenticated;

-- Runs with the caller's own rights, so the access rules apply. The app chooses
-- p_transaction_id, so a retry after a lost reply is recognised. An item that
-- was already decided on elsewhere is refused with MS003.
create function public.buy_wishlist_item(
  p_transaction_id uuid, p_item_id uuid, p_category_id uuid, p_amount bigint, p_bought_on date
) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  item public.wishlist_items;
begin
  select * into item from public.wishlist_items where id = p_item_id for update;

  if item.status = 'bought' and item.transaction_id = p_transaction_id then
    update public.transactions
      set category_id = p_category_id, amount = p_amount, date = p_bought_on
      where id = p_transaction_id;
    return;
  end if;

  if item.id is null or item.status <> 'waiting' then
    raise exception 'item already decided or deleted' using errcode = 'MS003';
  end if;

  insert into public.transactions (id, category_id, type, amount, date, note)
    values (p_transaction_id, p_category_id, 'expense', p_amount, p_bought_on, item.name);
  update public.wishlist_items
    set status = 'bought', transaction_id = p_transaction_id
    where id = item.id;
end;
$$;

revoke execute on function
  public.buy_wishlist_item(uuid, uuid, uuid, bigint, date) from public, anon;
grant execute on function
  public.buy_wishlist_item(uuid, uuid, uuid, bigint, date) to authenticated;

commit;
