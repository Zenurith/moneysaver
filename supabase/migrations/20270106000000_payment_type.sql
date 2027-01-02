-- The payment of a bill or a debt stays an expense. As income it would still
-- lower the debt, while the money counts as received.
begin;

-- Refuses it with MS010. Changing income back to an expense is allowed, so a
-- payment that was changed before this can be corrected.
create function public.keep_payment_type() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  if exists (select 1 from public.bill_payments where transaction_id = old.id)
    or exists (select 1 from public.debt_payments where transaction_id = old.id) then
    raise exception 'a payment must stay an expense' using errcode = 'MS010';
  end if;
  return new;
end;
$$;
create trigger on_transaction_type_set
  before update on public.transactions
  for each row when (old.type = 'expense' and new.type = 'income')
  execute function public.keep_payment_type();

revoke execute on function public.keep_payment_type() from public, anon, authenticated;

commit;
