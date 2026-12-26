-- Adds 10 test transactions to one user, for trying the CSV export. Replace
-- YOUR_EMAIL below with the email you sign in with, then run it in the SQL
-- Editor. Running it again replaces the earlier ones. To take them out, run
-- sample_transactions_remove.sql.
--
-- They use their own money account, so the balances of real accounts stay the
-- same. The Overview, budgets and reports do include them until removed.
do $$
declare
  owner uuid;
  account uuid;
  spending uuid;
  earning uuid;
  this_month date := date_trunc('month', current_date)::date;
begin
  select id into owner from auth.users where lower(email) = lower('YOUR_EMAIL');
  if owner is null then
    raise exception 'No user has this email. Replace YOUR_EMAIL in the script first.';
  end if;

  delete from public.transactions where user_id = owner and note like '%[test]';
  delete from public.money_accounts where user_id = owner and name = 'Test account [test]';

  select id into spending from public.categories
    where user_id = owner and type = 'expense' order by name = 'Food' desc, created_at limit 1;
  select id into earning from public.categories
    where user_id = owner and type = 'income' order by name = 'Salary' desc, created_at limit 1;
  if spending is null or earning is null then
    raise exception 'Add an expense and an income category in the app first.';
  end if;
  insert into public.money_accounts (user_id, name, kind, opening_balance)
    values (owner, 'Test account [test]', 'cash', 100000) returning id into account;

  insert into public.transactions
    (user_id, category_id, type, amount, date, note, money_account_id)
  values
    -- This month.
    (owner, earning, 'income', 250000, this_month, 'Salary [test]', account),
    (owner, spending, 'expense', 1550, current_date, 'Nasi lemak [test]', account),
    (owner, spending, 'expense', 5, current_date, 'Smallest amount [test]', account),
    (owner, spending, 'expense', 1200, current_date, 'No account [test]', null),
    -- Text that breaks a badly made CSV file.
    (owner, spending, 'expense', 800, current_date, 'Rice, egg, tea [test]', account),
    (owner, spending, 'expense', 900, current_date, 'The "big" one [test]', account),
    (owner, spending, 'expense', 700, current_date, E'Two\nlines [test]', account),
    (owner, spending, 'expense', 600, current_date, 'Kopi ☕ 咖啡 [test]', account),
    -- Must show as text in Excel, not run as a formula.
    (owner, spending, 'expense', 500, current_date, '=1+1 [test]', account),
    -- Last month, to try "One month".
    (owner, spending, 'expense', 2000, this_month - 1, 'Last month [test]', account);
end;
$$;

select 'Added 10 test transactions' as result;
