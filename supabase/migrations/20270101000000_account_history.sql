-- The history of a money account, like a bank statement.
begin;

-- Everything that changed the balance, newest first, with the balance after it.
-- Records of the same day are in the order they were entered. Each row also has
-- the totals of its whole month, so they are right before all rows are loaded.
create function public.money_account_history(p_money_account_id uuid, p_offset int, p_limit int)
returns table (
  kind text, id uuid, amount bigint, date date, note text, category_id uuid,
  other_account_id uuid, balance bigint, month_in bigint, month_out bigint, month_end bigint
)
language sql stable security invoker set search_path = '' as $$
  with records as (
    select 'transaction' as kind, t.id, t.date, t.created_at, t.note, t.category_id,
      null::uuid as other_account_id,
      case t.type when 'income' then t.amount else -t.amount end as amount
    from public.transactions t where t.money_account_id = p_money_account_id
    union all
    select 'transfer', m.id, m.date, m.created_at, '', null, m.from_account_id, m.amount
    from public.money_transfers m where m.to_account_id = p_money_account_id
    union all
    select 'transfer', m.id, m.date, m.created_at, '', null, m.to_account_id, -m.amount
    from public.money_transfers m where m.from_account_id = p_money_account_id
    union all
    select 'correction', c.id, c.date, c.created_at, '', null, null, c.amount
    from public.money_corrections c where c.money_account_id = p_money_account_id
  )
  select r.kind, r.id, r.amount, r.date, r.note, r.category_id, r.other_account_id,
    (a.opening_balance + sum(r.amount) over (order by r.date, r.created_at, r.id))::bigint,
    (sum(greatest(r.amount, 0)) over (partition by date_trunc('month', r.date)))::bigint,
    (sum(greatest(-r.amount, 0)) over (partition by date_trunc('month', r.date)))::bigint,
    -- Includes the whole month, because its rows are equal in this order.
    (a.opening_balance + sum(r.amount) over (order by date_trunc('month', r.date)))::bigint
  from records r
  join public.money_accounts a
    on a.id = p_money_account_id and a.user_id = (select auth.uid())
  order by r.date desc, r.created_at desc, r.id desc
  offset p_offset limit p_limit;
$$;
revoke execute on function public.money_account_history(uuid, int, int) from public, anon;
grant execute on function public.money_account_history(uuid, int, int) to authenticated;

commit;
