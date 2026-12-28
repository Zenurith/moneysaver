-- Wishlist: how the user felt when adding an item, and whether it was worth it.
begin;

alter table public.wishlist_items
  add column mood text
    check (mood in ('happy', 'excited', 'calm', 'bored', 'stressed', 'sad')),
  -- Null unless bought, or when nobody knows any more.
  add column bought_on date,
  add column worth text check (worth in ('yes', 'unsure', 'no')),
  add check (worth is null or status = 'bought');

update public.wishlist_items w set bought_on = t.date
  from public.transactions t where t.id = w.transaction_id;

-- As before, but also keeps the day, which outlasts the transaction.
create or replace function public.buy_wishlist_item(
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
    update public.wishlist_items set bought_on = p_bought_on where id = item.id;
    return;
  end if;

  if item.id is null or item.status <> 'waiting' then
    raise exception 'item already decided or deleted' using errcode = 'MS003';
  end if;

  insert into public.transactions (id, category_id, type, amount, date, note, money_account_id)
    values (p_transaction_id, p_category_id, 'expense', p_amount, p_bought_on, item.name,
      p_money_account_id);
  update public.wishlist_items
    set status = 'bought', transaction_id = p_transaction_id, bought_on = p_bought_on
    where id = item.id;
end;
$$;

commit;
