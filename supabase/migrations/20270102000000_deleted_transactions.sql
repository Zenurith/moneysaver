-- Transactions the user deleted can be restored for 30 days.
begin;

-- Without foreign keys, because what a transaction was linked to may be deleted
-- too. Restoring looks up what is still there.
create table public.deleted_transactions (
  id uuid not null,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  deleted_at timestamptz not null default now(),
  type text not null,
  amount bigint not null,
  date date not null,
  note text not null,
  created_at timestamptz not null,
  category_id uuid not null,
  category_name text not null,
  category_icon text not null,
  category_color text not null,
  money_account_id uuid,
  import_id uuid,
  wishlist_item_id uuid,
  bill_payment_id uuid,
  bill_id uuid,
  debt_payment_id uuid,
  debt_id uuid,
  debt_from_bill boolean,
  debt_paid_at timestamptz,
  primary key (user_id, id)
);

alter table public.deleted_transactions enable row level security;
create policy "Manage own deleted transactions" on public.deleted_transactions
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
revoke all on public.deleted_transactions from anon, authenticated;
grant select, insert, delete on public.deleted_transactions to authenticated;

-- Restoring links the payment of a bill again, and keeps when a debt was paid,
-- so a balance entered since then is not lowered twice.
grant update (transaction_id) on public.bill_payments to authenticated;
grant insert (created_at) on public.debt_payments to authenticated;

-- Deletes a transaction, but keeps what is needed to restore it. Undoing a
-- payment or an import does not use this, so those cannot be restored.
create function public.delete_transaction(p_transaction_id uuid) returns void
language plpgsql security invoker set search_path = '' as $$
begin
  perform 1 from public.transactions where id = p_transaction_id for update;
  if not found then return; end if; -- Already deleted.
  insert into public.deleted_transactions (
    id, type, amount, date, note, created_at,
    category_id, category_name, category_icon, category_color,
    money_account_id, import_id, wishlist_item_id, bill_payment_id, bill_id,
    debt_payment_id, debt_id, debt_from_bill, debt_paid_at
  )
    select t.id, t.type, t.amount, t.date, t.note, t.created_at,
      c.id, c.name, c.icon, c.color,
      t.money_account_id, t.import_id, w.id, b.id, b.bill_id,
      d.id, d.debt_id, d.from_bill, d.created_at
    from public.transactions t
    join public.categories c on c.id = t.category_id
    left join public.wishlist_items w on w.transaction_id = t.id
    left join public.bill_payments b on b.transaction_id = t.id
    left join public.debt_payments d on d.transaction_id = t.id
    where t.id = p_transaction_id
    on conflict do nothing;
  delete from public.transactions where id = p_transaction_id;
end;
$$;

-- Brings a deleted transaction back with every link that still makes sense.
create function public.restore_transaction(p_transaction_id uuid) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  gone public.deleted_transactions;
  category uuid;
  payment uuid;
begin
  delete from public.deleted_transactions
    where id = p_transaction_id and user_id = (select auth.uid())
      and deleted_at > now() - interval '30 days'
    returning * into gone;
  if not found then
    -- A retry after a lost reply.
    if exists (select 1 from public.transactions where id = p_transaction_id) then
      return;
    end if;
    raise exception 'nothing to restore' using errcode = 'MS009';
  end if;

  select c.id into category from public.categories c
    where c.id = gone.category_id and c.type = gone.type;
  if category is null then
    insert into public.categories (name, type, icon, color)
      values (gone.category_name, gone.type, gone.category_icon, gone.category_color)
      on conflict (user_id, type, lower(btrim(name))) do nothing;
    select c.id into category from public.categories c
      where c.user_id = gone.user_id and c.type = gone.type
        and lower(btrim(c.name)) = lower(btrim(gone.category_name));
  end if;

  insert into public.transactions
      (id, type, category_id, amount, date, note, created_at, money_account_id, import_id)
    values (
      gone.id, gone.type, category, gone.amount, gone.date, gone.note, gone.created_at,
      (select m.id from public.money_accounts m where m.id = gone.money_account_id),
      (select i.id from public.transaction_imports i where i.id = gone.import_id)
    );
  update public.wishlist_items set transaction_id = gone.id
    where id = gone.wishlist_item_id and status = 'bought' and transaction_id is null;
  update public.bill_payments set transaction_id = gone.id
    where id = gone.bill_payment_id and transaction_id is null
    returning id into payment;

  -- Without its payment, a bill that still exists is due again, so then the
  -- debt was not paid either. A deleted bill keeps what it paid.
  if exists (select 1 from public.debts where id = gone.debt_id)
    and (payment is not null
      or not exists (select 1 from public.bills where id = gone.bill_id)) then
    insert into public.debt_payments
        (id, debt_id, transaction_id, from_bill, bill_payment_id, created_at)
      values (gone.debt_payment_id, gone.debt_id, gone.id, gone.debt_from_bill, payment,
        gone.debt_paid_at);
  end if;
end;
$$;

-- What can still be restored, the latest first. Erases what is older.
create function public.recently_deleted_transactions()
returns table (
  id uuid, type text, amount bigint, date date, note text,
  category_id uuid, category_name text, category_icon text, category_color text,
  days_left int
)
language plpgsql security invoker set search_path = '' as $$
#variable_conflict use_column
begin
  delete from public.deleted_transactions where deleted_at <= now() - interval '30 days';
  return query
    select d.id, d.type, d.amount, d.date, d.note,
      d.category_id, d.category_name, d.category_icon, d.category_color,
      ceil(extract(epoch from d.deleted_at + interval '30 days' - now()) / 86400)::int
    from public.deleted_transactions d
    where d.user_id = (select auth.uid())
    order by d.deleted_at desc, d.id
    limit 500;
end;
$$;

revoke execute on function public.delete_transaction(uuid), public.restore_transaction(uuid),
  public.recently_deleted_transactions() from public, anon, authenticated;
grant execute on function public.delete_transaction(uuid), public.restore_transaction(uuid),
  public.recently_deleted_transactions() to authenticated;

commit;
