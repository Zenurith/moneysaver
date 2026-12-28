-- Importing transactions from a file: all of them or none, and undone at once.
begin;

create table public.transaction_imports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  file_name text not null check (char_length(file_name) between 1 and 200),
  created_at timestamptz not null default now(),
  unique (id, user_id)
);
create index transaction_imports_by_user on public.transaction_imports (user_id, created_at desc);

alter table public.transaction_imports enable row level security;
create policy "Manage own imports" on public.transaction_imports
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
revoke all on public.transaction_imports from anon, authenticated;
grant select, delete, insert (id, file_name) on public.transaction_imports to authenticated;

-- Null for a transaction that was not imported. Deleting an import deletes its
-- transactions, which is how it is undone.
alter table public.transactions
  add column import_id uuid,
  add constraint transactions_import foreign key (import_id, user_id)
    references public.transaction_imports (id, user_id) on delete cascade;
create index transactions_by_import on public.transactions (import_id);

-- Saves an import with its transactions. Each row has type, amount, date, note,
-- money_account_id and either category_id or the category_name of a category
-- that is added if it does not exist yet. Repeating it with the same id replaces
-- the first attempt, so a retry never adds the transactions twice.
create function public.import_transactions(p_import_id uuid, p_file_name text, p_rows jsonb)
returns void
language plpgsql security invoker set search_path = '' as $$
begin
  if jsonb_array_length(p_rows) not between 1 and 5000 then
    raise exception 'too many or no transactions' using errcode = 'MS008';
  end if;
  delete from public.transaction_imports where id = p_import_id;
  insert into public.transaction_imports (id, file_name) values (p_import_id, p_file_name);

  insert into public.categories (name, type)
    select distinct on (r.type, lower(btrim(r.category_name))) btrim(r.category_name), r.type
    from jsonb_to_recordset(p_rows) as r (type text, category_id uuid, category_name text)
    where r.category_id is null
    on conflict (user_id, type, lower(btrim(name))) do nothing;

  insert into public.transactions
      (type, category_id, amount, date, note, money_account_id, import_id)
    select r.type, coalesce(r.category_id, c.id), r.amount, r.date, r.note,
      r.money_account_id, p_import_id
    from jsonb_to_recordset(p_rows) as r (
      type text, category_id uuid, category_name text, amount bigint, date date, note text,
      money_account_id uuid
    )
    left join public.categories c on r.category_id is null and c.type = r.type
      and c.user_id = (select auth.uid())
      and lower(btrim(c.name)) = lower(btrim(r.category_name));
end;
$$;

revoke execute on function public.import_transactions(uuid, text, jsonb)
  from public, anon, authenticated;
grant execute on function public.import_transactions(uuid, text, jsonb) to authenticated;

commit;
