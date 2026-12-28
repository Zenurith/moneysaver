-- Saving for a wishlist item with a goal of its own.
begin;

-- Target for the foreign key below.
alter table public.wishlist_items add unique (id, user_id);
-- Null for an ordinary goal. A goal outlives its item.
alter table public.savings_goals
  add column wishlist_item_id uuid unique,
  add foreign key (wishlist_item_id, user_id)
    references public.wishlist_items (id, user_id) on delete set null (wishlist_item_id);
grant insert (wishlist_item_id), update (wishlist_item_id)
  on public.savings_goals to authenticated;

-- The price of the item is always the target of its goal.
create function public.set_goal_target() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  if new.wishlist_item_id is null then return new; end if;
  -- Locked, so the item cannot be bought or skipped at the same moment.
  select i.price into new.target_amount from public.wishlist_items i
    where i.id = new.wishlist_item_id and i.user_id = new.user_id and i.status = 'waiting'
    for share;
  if not found then
    raise exception 'item already decided or deleted' using errcode = 'MS003';
  end if;
  return new;
end;
$$;
create trigger on_goal_target
  before insert or update of target_amount, wishlist_item_id on public.savings_goals
  for each row execute function public.set_goal_target();

-- A new price reaches the goal. Once the item is bought or skipped, a goal that
-- was not deleted is an ordinary one.
create function public.update_wish_goal() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  if new.status <> 'waiting' then
    update public.savings_goals set wishlist_item_id = null where wishlist_item_id = new.id;
  elsif new.price <> old.price then
    update public.savings_goals set target_amount = new.price where wishlist_item_id = new.id;
  end if;
  return null;
end;
$$;
create trigger on_wish_changed
  after update of price, status on public.wishlist_items
  for each row execute function public.update_wish_goal();

-- As before, but can also delete the goal of the item.
drop function public.buy_wishlist_item(uuid, uuid, uuid, bigint, date, uuid);
create function public.buy_wishlist_item(
  p_transaction_id uuid, p_item_id uuid, p_category_id uuid, p_amount bigint, p_bought_on date,
  p_money_account_id uuid default null, p_delete_goal boolean default false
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
  if p_delete_goal then
    delete from public.savings_goals where wishlist_item_id = item.id;
  end if;
  update public.wishlist_items
    set status = 'bought', transaction_id = p_transaction_id, bought_on = p_bought_on
    where id = item.id;
end;
$$;

-- Skips an item, and deletes its goal if asked. Safe to repeat.
create function public.skip_wishlist_item(p_item_id uuid, p_delete_goal boolean) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  current_status text;
begin
  select status into current_status from public.wishlist_items where id = p_item_id for update;
  if current_status = 'skipped' then return; end if;
  if current_status is distinct from 'waiting' then
    raise exception 'item already decided or deleted' using errcode = 'MS003';
  end if;
  if p_delete_goal then
    delete from public.savings_goals where wishlist_item_id = p_item_id;
  end if;
  update public.wishlist_items set status = 'skipped' where id = p_item_id;
end;
$$;

-- What was saved for each item before a day and is still there. Money saved
-- since then comes from the same income as the rest of the month.
create function public.wish_savings_before(p_day date)
returns table (wishlist_item_id uuid, saved bigint)
language sql stable security invoker set search_path = '' as $$
  select g.wishlist_item_id, greatest(0, least(g.saved_amount,
      sum(case e.type when 'deposit' then e.amount else -e.amount end)))::bigint
  from public.savings_goals g
  join public.savings_entries e on e.goal_id = g.id and e.date < p_day
  where g.wishlist_item_id is not null
  group by g.id;
$$;

revoke execute on function
  public.set_goal_target(), public.update_wish_goal(),
  public.buy_wishlist_item(uuid, uuid, uuid, bigint, date, uuid, boolean),
  public.skip_wishlist_item(uuid, boolean),
  public.wish_savings_before(date)
  from public, anon, authenticated;
grant execute on function
  public.buy_wishlist_item(uuid, uuid, uuid, bigint, date, uuid, boolean),
  public.skip_wishlist_item(uuid, boolean),
  public.wish_savings_before(date)
  to authenticated;

commit;
