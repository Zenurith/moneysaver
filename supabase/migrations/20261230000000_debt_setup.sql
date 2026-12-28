-- Easier setup of debts: a debt and its new monthly bill are saved together,
-- and a linked monthly bill sets the monthly payment of its debt.
begin;

-- The payment stays in the debt as well, so it is still there once the bill is
-- unlinked, deleted or no longer monthly.
create function public.use_bill_amount() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  new.monthly_payment := coalesce(
    (select b.amount from public.bills b where b.id = new.bill_id and b.repeat = 'monthly'),
    new.monthly_payment
  );
  return new;
end;
$$;
create trigger on_debt_bill_set
  before insert or update of bill_id, monthly_payment on public.debts
  for each row when (new.bill_id is not null)
  execute function public.use_bill_amount();

create function public.pass_on_bill_amount() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  update public.debts set monthly_payment = new.amount where bill_id = new.id;
  return new;
end;
$$;
create trigger on_bill_amount_set
  after update of amount, repeat on public.bills
  for each row when (new.repeat = 'monthly')
  execute function public.pass_on_bill_amount();

update public.debts d set monthly_payment = b.amount
  from public.bills b
  where b.id = d.bill_id and b.repeat = 'monthly'
    and d.monthly_payment is distinct from b.amount;

-- Saves a debt with a new monthly bill, both or neither. With p_owed the debt is
-- added, and without it an existing one is changed. Repeating it with the same
-- ids replaces the first attempt.
create function public.save_debt_with_bill(
  p_debt_id uuid, p_bill_id uuid, p_name text, p_kind text, p_interest_rate int,
  p_monthly_payment bigint, p_category_id uuid, p_due_date date,
  p_owed bigint default null, p_today date default null
) returns void
language plpgsql security invoker set search_path = '' as $$
begin
  insert into public.bills (id, name, category_id, amount, repeat, due_date, due_day)
    values (p_bill_id, p_name, p_category_id, p_monthly_payment, 'monthly', p_due_date,
      extract(day from p_due_date)::int)
    on conflict (id) do update set name = excluded.name, category_id = excluded.category_id,
      amount = excluded.amount, due_date = excluded.due_date, due_day = excluded.due_day;

  if p_owed is null then
    update public.debts set name = p_name, interest_rate = p_interest_rate, bill_id = p_bill_id
      where id = p_debt_id;
    if not found then
      raise exception 'debt not found' using errcode = 'MS006';
    end if;
  else
    insert into public.debts (id, name, kind, owed_amount, entered_on, interest_rate,
        monthly_payment, bill_id)
      values (p_debt_id, p_name, p_kind, p_owed, coalesce(p_today, current_date),
        p_interest_rate, p_monthly_payment, p_bill_id)
      on conflict (id) do update set name = excluded.name, kind = excluded.kind,
        owed_amount = excluded.owed_amount, entered_on = excluded.entered_on,
        interest_rate = excluded.interest_rate, monthly_payment = excluded.monthly_payment,
        bill_id = excluded.bill_id;
  end if;
end;
$$;

-- Deletes a debt and its bill, and keeps the transactions of their payments.
create function public.delete_debt_with_bill(p_debt_id uuid) returns void
language plpgsql security invoker set search_path = '' as $$
begin
  delete from public.bills b using public.debts d where d.id = p_debt_id and b.id = d.bill_id;
  delete from public.debts where id = p_debt_id;
end;
$$;

revoke execute on function
  public.use_bill_amount(), public.pass_on_bill_amount(),
  public.save_debt_with_bill(uuid, uuid, text, text, int, bigint, uuid, date, bigint, date),
  public.delete_debt_with_bill(uuid)
  from public, anon, authenticated;
grant execute on function
  public.save_debt_with_bill(uuid, uuid, text, text, int, bigint, uuid, date, bigint, date),
  public.delete_debt_with_bill(uuid)
  to authenticated;

commit;
