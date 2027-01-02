-- Checks that one user cannot reach another user's data. Run it in the SQL
-- Editor after all migrations. It uses two temporary users and undoes everything.
begin;

do $$
declare
  a uuid := gen_random_uuid();
  b uuid := gen_random_uuid();
  a_food uuid;
  b_food uuid;
  a_goal uuid := gen_random_uuid();
  b_goal uuid := gen_random_uuid();
  a_bill uuid := gen_random_uuid();
  b_bill uuid := gen_random_uuid();
  a_payment uuid := gen_random_uuid();
  a_wish uuid := gen_random_uuid();
  b_wish uuid := gen_random_uuid();
  a_purchase uuid := gen_random_uuid();
  a_bank uuid := gen_random_uuid();
  a_cash uuid := gen_random_uuid();
  b_bank uuid := gen_random_uuid();
  b_cash uuid := gen_random_uuid();
  a_correction uuid := gen_random_uuid();
  a_debt uuid := gen_random_uuid();
  b_debt uuid := gen_random_uuid();
  b_paid uuid := gen_random_uuid();
  a_import uuid := gen_random_uuid();
  b_import uuid := gen_random_uuid();
  b_deleted uuid := gen_random_uuid();
  a_income uuid;
  a_paid uuid;
  rows jsonb;
  sign_ins json;
  t text;
  n int;
  before int;
begin
  insert into auth.users (id, email, raw_user_meta_data) values
    (a, a || '@example.com', '{"name": "A", "currency": "MYR"}'),
    (b, b || '@example.com', '{"name": "B", "currency": "bad"}');
  select id into a_food from public.categories where user_id = a and name = 'Food';
  select id into b_food from public.categories where user_id = b and name = 'Food';
  assert a_food is not null and b_food is not null, 'default categories missing';
  insert into public.transactions (user_id, category_id, type, amount, date)
    values (b, b_food, 'expense', 1550, '2026-12-24');
  insert into public.budgets (user_id, category_id, period, limit_amount)
    values (b, b_food, '2026-12', 50000);

  insert into public.savings_goals (id, user_id, name, target_amount)
    values (b_goal, b, 'Trip', 100000);
  insert into public.savings_entries (user_id, goal_id, type, amount, date)
    values (b, b_goal, 'deposit', 5000, '2026-12-24');
  insert into public.bills (id, user_id, name, category_id, amount, repeat, due_date, due_day)
    values (b_bill, b, 'Rent', b_food, 100, 'monthly', '2026-12-31', 31);
  insert into public.bill_payments (id, user_id, bill_id, due_date)
    values (gen_random_uuid(), b, b_bill, '2026-11-30');
  insert into public.wishlist_items (id, user_id, name, price, kind, added_on, wait_days)
    values (b_wish, b, 'Camera', 100, 'want', '2026-12-24', 7);
  update public.savings_goals set wishlist_item_id = b_wish where id = b_goal;
  insert into public.money_accounts (id, user_id, name, kind, opening_balance) values
    (b_bank, b, 'Bank', 'bank', 7000), (b_cash, b, 'Cash', 'cash', 0);
  insert into public.money_transfers (user_id, from_account_id, to_account_id, amount, date)
    values (b, b_bank, b_cash, 500, '2026-12-24');
  insert into public.money_corrections (id, user_id, money_account_id, amount, date)
    values (gen_random_uuid(), b, b_bank, -5, '2026-12-24');
  insert into public.debts (id, user_id, name, kind, owed_amount, interest_rate, monthly_payment, bill_id)
    values (b_debt, b, 'Car', 'loan', 9000, 450, 100, b_bill);
  insert into public.transactions (id, user_id, category_id, type, amount, date)
    values (b_paid, b, b_food, 'expense', 10, current_date);
  insert into public.debt_payments (id, user_id, debt_id, transaction_id)
    values (b_paid, b, b_debt, b_paid);
  insert into public.advice_usage (user_id, day, requests) values (b, '2026-12-24', 3);
  insert into public.transaction_imports (id, user_id, file_name) values (b_import, b, 'b.csv');
  update public.transactions set import_id = b_import where user_id = b and amount = 1550;
  insert into public.deleted_transactions (id, user_id, type, amount, date, note, created_at,
      category_id, category_name, category_icon, category_color)
    values (b_deleted, b, 'expense', 1, '2026-12-24', '', now(), b_food, 'Food', 'x', 'x');

  -- Act as user A.
  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', a::text, true);
  set local role authenticated;

  select count(*) into n from public.profiles;
  assert n = 1, 'A should see only their own profile';
  foreach t in array array['categories', 'transactions', 'budgets', 'savings_goals',
    'savings_entries', 'bills', 'bill_payments', 'wishlist_items', 'money_accounts',
    'money_transfers', 'money_corrections', 'debts', 'debt_payments', 'transaction_imports',
    'deleted_transactions'] loop
    execute format('select count(*) from public.%I where user_id <> $1', t) into n using a;
    assert n = 0, 'A can read B''s ' || t;
    execute format('delete from public.%I where user_id = $1', t) using b;
    get diagnostics n = row_count;
    assert n = 0, 'A can delete B''s ' || t;
  end loop;
  update public.transactions set amount = 1;
  get diagnostics n = row_count;
  assert n = 0, 'A can change B''s transactions';
  update public.profiles set name = 'Changed' where id = b;
  get diagnostics n = row_count;
  assert n = 0, 'A can change B''s profile';

  -- A can use their own data, and the owner is filled in automatically.
  insert into public.transactions (category_id, type, amount, date)
    values (a_food, 'expense', 100, '2026-12-24');
  select sum(total) into n from public.monthly_totals('2026-12-31');
  assert n = 100, 'monthly totals include another user or miss own data';

  begin
    insert into public.transactions (user_id, category_id, type, amount, date)
      values (b, b_food, 'expense', 100, '2026-12-24');
    raise exception 'A can add transactions for B';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.transactions (category_id, type, amount, date)
      values (b_food, 'expense', 100, '2026-12-24');
    raise exception 'A can use B''s category';
  exception when foreign_key_violation then null;
  end;
  begin
    update public.transactions set user_id = b;
    raise exception 'A can give a transaction to B';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.profiles set currency = 'USD';
    raise exception 'currency can be changed';
  exception when insufficient_privilege then null;
  end;

  -- Savings: the total follows the entries and cannot be set or overdrawn.
  insert into public.savings_goals (id, name, target_amount) values (a_goal, 'Laptop', 300000);
  insert into public.savings_entries (goal_id, type, amount, date) values
    (a_goal, 'deposit', 1000, '2026-12-24'),
    (a_goal, 'withdrawal', 400, '2026-12-24');
  select saved_amount into n from public.savings_goals where id = a_goal;
  assert n = 600, 'the amount saved does not match the entries';
  begin
    insert into public.savings_entries (goal_id, type, amount, date)
      values (a_goal, 'withdrawal', 601, '2026-12-24');
    raise exception 'A can take out more than is saved';
  exception when check_violation then null;
  end;
  begin
    update public.savings_goals set saved_amount = 999999 where id = a_goal;
    raise exception 'A can set the amount saved';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.savings_entries (goal_id, type, amount, date)
      values (b_goal, 'withdrawal', 100, '2026-12-24');
    raise exception 'A can use B''s savings goal';
  exception when foreign_key_violation then null;
  end;

  -- Bills: paying adds a transaction once and moves the due date.
  insert into public.bills (id, name, category_id, amount, repeat, due_date, due_day)
    values (a_bill, 'Phone', a_food, 5000, 'monthly', '2026-12-31', 31);
  perform public.pay_bill(a_payment, a_bill, '2026-12-31', 5100, '2026-12-24');
  perform public.pay_bill(a_payment, a_bill, '2026-12-31', 5200, '2026-12-24');
  select count(*) into n from public.transactions where note = 'Phone' and amount = 5200;
  assert n = 1, 'retrying a payment should keep exactly one transaction';
  select count(*) into n from public.bills where id = a_bill and due_date = '2027-01-31';
  assert n = 1, 'paying a bill did not move its due date';
  begin
    perform public.pay_bill(gen_random_uuid(), a_bill, '2026-12-31', 5000, '2026-12-24');
    raise exception 'a bill can be paid twice';
  exception when sqlstate 'MS001' then null;
  end;
  begin
    perform public.pay_bill(gen_random_uuid(), b_bill, '2026-12-31', 100, '2026-12-24');
    raise exception 'A can pay B''s bill';
  exception when sqlstate 'MS001' then null;
  end;

  -- Wishlist: buying adds one transaction, and only while undecided.
  insert into public.wishlist_items (id, name, price, kind, added_on, wait_days)
    values (a_wish, 'Chair', 9000, 'want', '2026-12-17', 7);
  perform public.buy_wishlist_item(a_purchase, a_wish, a_food, 8000, '2026-12-24');
  select count(*) into n from public.wishlist_items where id = a_wish and bought_on = '2026-12-24';
  assert n = 1, 'buying does not keep the day';
  perform public.buy_wishlist_item(a_purchase, a_wish, a_food, 8500, '2026-12-23');
  select count(*) into n from public.transactions where note = 'Chair' and amount = 8500;
  assert n = 1, 'retrying a purchase should keep exactly one transaction';
  begin
    perform public.buy_wishlist_item(gen_random_uuid(), a_wish, a_food, 8000, '2026-12-24');
    raise exception 'a wishlist item can be bought twice';
  exception when sqlstate 'MS003' then null;
  end;
  begin
    perform public.buy_wishlist_item(gen_random_uuid(), b_wish, a_food, 100, '2026-12-24');
    raise exception 'A can buy B''s wishlist item';
  exception when sqlstate 'MS003' then null;
  end;
  -- Whether it was worth it: only for what was bought, and only the user's own.
  begin
    update public.wishlist_items set status = 'waiting', transaction_id = null, worth = 'yes'
      where id = a_wish;
    raise exception 'something that was not bought can be worth it';
  exception when check_violation then null;
  end;
  update public.wishlist_items set mood = 'bored', worth = 'no' where id = a_wish;
  select count(*) into n from public.wishlist_items
    where id = a_wish and bought_on = '2026-12-23' and worth = 'no' and mood = 'bored';
  assert n = 1, 'the day it was bought or the answer is wrong';
  update public.wishlist_items set mood = 'sad' where id = b_wish;
  get diagnostics n = row_count;
  assert n = 0, 'A can change B''s wishlist';
  update public.wishlist_items set worth = null where id = a_wish;
  delete from public.transactions where id = a_purchase;
  select count(*) into n from public.wishlist_items
    where id = a_wish and status = 'bought' and transaction_id is null and bought_on is not null;
  assert n = 1, 'deleting its transaction should keep a bought item';

  -- Money accounts: balances follow transactions, payments and transfers.
  insert into public.money_accounts (id, name, kind, opening_balance) values
    (a_bank, 'Bank', 'bank', 10000), (a_cash, 'Cash', 'cash', 0);
  insert into public.transactions (category_id, type, amount, date, money_account_id)
    values (a_food, 'expense', 1000, '2026-12-24', a_bank);
  insert into public.transactions (category_id, type, amount, date, money_account_id)
    select id, 'income', 300, '2026-12-24', a_bank from public.categories where name = 'Salary';
  insert into public.money_transfers (from_account_id, to_account_id, amount, date)
    values (a_bank, a_cash, 2000, '2026-12-24');
  select count(*) into n from public.money_account_balances();
  assert n = 2, 'balances include another user or miss an account';
  select balance into n from public.money_account_balances() where id = a_bank;
  assert n = 7300, 'the bank balance is wrong';
  select balance into n from public.money_account_balances() where id = a_cash;
  assert n = 2000, 'the cash balance is wrong';
  select sum(total) into n from public.monthly_totals('2026-12-01') where type = 'income';
  assert n = 300, 'a transfer counts as income';
  a_payment := gen_random_uuid();
  perform public.pay_bill(a_payment, a_bill, '2027-01-31', 100, '2026-12-24', a_cash);
  perform public.pay_bill(a_payment, a_bill, '2027-01-31', 100, '2026-12-24', a_bank);
  select balance into n from public.money_account_balances() where id = a_bank;
  assert n = 7200, 'retrying a payment did not move it to the chosen account';
  update public.wishlist_items set status = 'waiting' where id = a_wish;
  a_purchase := gen_random_uuid();
  perform public.buy_wishlist_item(a_purchase, a_wish, a_food, 50, '2026-12-24', a_bank);
  perform public.buy_wishlist_item(a_purchase, a_wish, a_food, 50, '2026-12-24', a_cash);
  select balance into n from public.money_account_balances() where id = a_cash;
  assert n = 1950, 'retrying a purchase did not move it to the chosen account';
  -- The history of an account ends with its balance, and months add up.
  insert into public.transactions (id, category_id, type, amount, date, money_account_id)
    values (a_correction, a_food, 'expense', 10, '2026-11-30', a_bank);
  select count(*) into n from public.money_account_history(a_bank, 0, 100);
  assert n = 5, 'the history misses a record';
  select h.balance into n from public.money_account_history(a_bank, 0, 1) h;
  assert n = 7190, 'the history does not end with the balance';
  select count(*) into n from public.money_account_history(a_bank, 0, 100) h
    where h.month_in = 300 and h.month_out = 3100 and h.month_end = 7190;
  assert n = 4, 'the totals of a month are wrong';
  select count(*) into n from public.money_account_history(a_bank, 4, 100) h
    where h.id = a_correction and h.amount = -10 and h.balance = 9990 and h.month_in = 0
      and h.month_out = 10 and h.month_end = 9990;
  assert n = 1, 'the oldest record is wrong';
  select count(*) into n from public.money_account_history(a_cash, 0, 100) h
    where h.kind = 'transfer' and h.amount = 2000 and h.other_account_id = a_bank;
  assert n = 1, 'a transfer is not in the history of the other account';
  select count(*) into n from public.money_account_history(b_bank, 0, 100);
  assert n = 0, 'A can read the history of B''s account';
  delete from public.transactions where id = a_correction;
  begin
    insert into public.transactions (category_id, type, amount, date, money_account_id)
      values (a_food, 'expense', 100, '2026-12-24', b_bank);
    raise exception 'A can spend from B''s money account';
  exception when foreign_key_violation then null;
  end;
  begin
    insert into public.money_transfers (from_account_id, to_account_id, amount, date)
      values (b_bank, a_cash, 100, '2026-12-24');
    raise exception 'A can move money out of B''s account';
  exception when foreign_key_violation then null;
  end;
  begin
    insert into public.money_transfers (from_account_id, to_account_id, amount, date)
      values (a_cash, a_cash, 100, '2026-12-24');
    raise exception 'money can be moved to the same account';
  exception when check_violation then null;
  end;
  -- Corrections: the balance ends up as given, however often it is retried.
  a_correction := gen_random_uuid();
  perform public.correct_money_balance(a_correction, a_cash, 1900, '2026-12-24');
  perform public.correct_money_balance(a_correction, a_cash, 1800, '2026-12-24');
  select balance into n from public.money_account_balances() where id = a_cash;
  assert n = 1800, 'a corrected balance does not match';
  perform public.correct_money_balance(gen_random_uuid(), a_cash, 1800, '2026-12-24');
  select sum(amount) into n from public.money_corrections;
  assert n = -150, 'the correction is wrong';
  select count(*) into n from public.money_corrections;
  assert n = 1, 'retrying or matching should not add a correction';
  begin
    perform public.correct_money_balance(gen_random_uuid(), b_bank, 1, '2026-12-24');
    raise exception 'A can correct B''s balance';
  exception when sqlstate 'MS005' then null;
  end;
  begin
    insert into public.money_corrections (id, money_account_id, amount, date)
      values (gen_random_uuid(), b_bank, 1, '2026-12-24');
    raise exception 'A can add a correction to B''s account';
  exception when foreign_key_violation then null;
  end;
  delete from public.money_corrections where id = a_correction;
  select balance into n from public.money_account_balances() where id = a_cash;
  assert n = 1950, 'deleting a correction does not undo it';
  select count(*) into before from public.transactions;
  delete from public.money_accounts where id = a_bank;
  select count(*) into n from public.transactions;
  assert n = before, 'deleting a money account deletes transactions';
  select balance into n from public.money_account_balances() where id = a_cash;
  assert n = 1950, 'deleting one account changes the balance of another';
  delete from public.money_accounts where id = a_cash;
  select count(*) into n from public.money_transfers;
  assert n = 0, 'a transfer is left without any account';
  -- So that deleting A below also covers these tables.
  insert into public.money_accounts (id, name, kind, opening_balance) values
    (a_bank, 'Bank', 'bank', 0), (a_cash, 'Cash', 'cash', 0);
  insert into public.money_transfers (from_account_id, to_account_id, amount, date)
    values (a_bank, a_cash, 1, '2026-12-24');
  update public.transactions set money_account_id = a_bank;
  perform public.correct_money_balance(gen_random_uuid(), a_cash, 7, '2026-12-24');

  -- Debts: paying the bill lowers what is owed, once, and undoing restores it.
  select b2.due_date::text into t from public.bills b2 where b2.id = a_bill;
  a_payment := gen_random_uuid();
  insert into public.debts (id, name, kind, owed_amount, interest_rate, monthly_payment, bill_id)
    values (a_debt, 'Loan', 'loan', 1000, 450, 100, a_bill);
  select owed into n from public.debt_balances();
  assert n = 1000, 'payments from before the debt was added count, or B''s debt is included';
  perform public.pay_bill(a_payment, a_bill, t::date, 300, current_date);
  perform public.pay_bill(a_payment, a_bill, t::date, 250, current_date);
  select owed into n from public.debt_balances();
  assert n = 750, 'paying the bill does not lower the debt';
  perform public.undo_bill_payment(a_payment);
  select owed into n from public.debt_balances();
  assert n = 1000, 'undoing a payment does not restore the debt';
  perform public.pay_bill(a_payment, a_bill, t::date, 250, current_date);
  update public.debts set name = 'Car loan' where id = a_debt;
  select owed into n from public.debt_balances();
  assert n = 750, 'renaming a debt changes what is owed';
  update public.debts set owed_amount = 760 where id = a_debt;
  select owed into n from public.debt_balances();
  assert n = 760, 'a corrected debt does not match';
  begin
    insert into public.debts (name, kind, owed_amount, interest_rate, monthly_payment, bill_id)
      values ('Other', 'card', 1, 0, 1, a_bill);
    raise exception 'one bill can pay two debts';
  exception when unique_violation then null;
  end;
  begin
    insert into public.debts (name, kind, owed_amount, interest_rate) values ('Card', 'card', 1, 0);
    raise exception 'only money owed to a person may have no payment';
  exception when check_violation then null;
  end;
  begin
    update public.debts set bill_id = b_bill where id = a_debt;
    raise exception 'A can link a debt to B''s bill';
  exception when foreign_key_violation or unique_violation then null;
  end;
  begin
    update public.debts set owed_set_at = now() where id = a_debt;
    raise exception 'A can change when the debt was set';
  exception when insufficient_privilege then null;
  end;
  select due_date::text into t from public.bills where id = a_bill;
  perform public.pay_bill(gen_random_uuid(), a_bill, t::date, 60, current_date);
  -- A bill paid before the balance was entered is already part of it.
  select due_date::text into t from public.bills where id = a_bill;
  perform public.pay_bill(gen_random_uuid(), a_bill, t::date, 40, current_date - 1);
  select owed into n from public.debt_balances();
  assert n = 700, 'a payment from before the balance lowers the debt';
  delete from public.bills where id = a_bill;
  select owed into n from public.debt_balances() where bill_id is null;
  assert n = 700, 'deleting a bill changes what is owed';
  select count(*) into n from public.debt_payments where from_bill and bill_payment_id is null;
  assert n = 3, 'deleting a bill deletes the payments of its debt';

  -- Extra payments: once, on the user's own debt, and not before the balance.
  a_payment := gen_random_uuid();
  perform public.pay_debt(a_payment, a_debt, a_food, 90, current_date);
  perform public.pay_debt(a_payment, a_debt, a_food, 100, current_date, a_bank);
  select owed into n from public.debt_balances();
  assert n = 600, 'an extra payment does not lower the debt once';
  select count(*) into n from public.transactions
    where note = 'Car loan' and amount = 100 and money_account_id = a_bank;
  assert n = 1, 'retrying an extra payment should keep exactly one transaction';
  begin
    perform public.pay_debt(gen_random_uuid(), a_debt, a_food, 1, current_date - 1);
    raise exception 'an extra payment can be older than the balance';
  exception when sqlstate 'MS007' then null;
  end;
  begin
    perform public.pay_debt(gen_random_uuid(), b_debt, a_food, 1, current_date);
    raise exception 'A can pay B''s debt';
  exception when sqlstate 'MS006' then null;
  end;
  begin
    perform public.pay_debt(gen_random_uuid(), a_debt, b_food, 1, current_date);
    raise exception 'A can pay with B''s category';
  exception when foreign_key_violation then null;
  end;
  begin
    insert into public.debt_payments (debt_id, transaction_id)
      select b_debt, id from public.transactions where note = 'Phone' limit 1;
    raise exception 'A can add a payment to B''s debt';
  exception when foreign_key_violation or unique_violation then null;
  end;
  perform public.undo_debt_payment(b_paid);
  perform public.undo_debt_payment(a_payment);
  select owed into n from public.debt_balances();
  assert n = 700, 'undoing an extra payment does not restore the debt';
  select count(*) into n from public.transactions where note = 'Car loan';
  assert n = 0, 'undoing an extra payment keeps its transaction';
  a_payment := gen_random_uuid();
  perform public.pay_debt(a_payment, a_debt, a_food, 5000, current_date);
  select owed into n from public.debt_balances();
  assert n = 0, 'paying too much does not end the debt';
  delete from public.transactions where note = 'Car loan';
  select owed into n from public.debt_balances();
  assert n = 700, 'deleting its transaction does not undo an extra payment';

  -- Through a bill, only its latest payment can be undone.
  insert into public.bills (id, name, category_id, amount, repeat, due_date, due_day)
    values (a_bill, 'Loan bill', a_food, 5000, 'monthly', '2026-12-31', 31);
  update public.debts set bill_id = a_bill where id = a_debt;
  perform public.pay_bill(gen_random_uuid(), a_bill, '2026-12-31', 10, current_date);
  perform public.pay_bill(gen_random_uuid(), a_bill, '2027-01-31', 20, current_date);
  begin
    perform public.undo_debt_payment(p.id) from public.debt_payments p
      join public.transactions x on x.id = p.transaction_id
      where x.note = 'Loan bill' and x.amount = 10;
    raise exception 'an older bill payment can be undone';
  exception when sqlstate 'MS002' then null;
  end;
  perform public.undo_debt_payment(p.id) from public.debt_payments p
    join public.transactions x on x.id = p.transaction_id
    where x.note = 'Loan bill' and x.amount = 20;
  select count(*) into n from public.bills where id = a_bill and due_date = '2027-01-31';
  assert n = 1, 'undoing a bill payment from its debt does not move the bill back';
  select owed into n from public.debt_balances();
  assert n = 690, 'undoing a bill payment from its debt does not restore the debt';

  -- Interest: 1% a month for two months, after payments made before it.
  update public.debts set owed_amount = 100000, interest_rate = 1200,
    entered_on = (current_date - interval '2 months 3 days')::date where id = a_debt;
  a_payment := gen_random_uuid();
  perform public.pay_debt(a_payment, a_debt, a_food, 5000, current_date);
  select owed into n from public.debt_balances();
  assert n = 97010, 'the day of a payment does not count for interest';
  perform public.pay_debt(a_payment, a_debt, a_food, 5000, current_date - 40);
  select owed into n from public.debt_balances();
  assert n = 96910, 'the estimated interest is wrong';
  select interest into n from public.debt_balances();
  assert n = 1910, 'the interest does not match what is owed';
  update public.debts set interest_rate = 2400 where id = a_debt;
  select owed into n from public.debt_balances();
  assert n = 96910, 'a new rate changes the interest of earlier months';
  perform public.undo_debt_payment(a_payment);
  select owed into n from public.debt_balances();
  assert n = 101910, 'a payment from before a new rate cannot be undone';
  update public.debts set owed_amount = 100, entered_on = current_date where id = a_debt;
  select owed into n from public.debt_balances();
  assert n = 100, 'entering a balance keeps earlier interest';
  begin
    update public.debts set interest_before = 0 where id = a_debt;
    raise exception 'A can change the interest so far';
  exception when insufficient_privilege then null;
  end;

  -- A linked monthly bill sets the payment, which stays without the bill.
  select monthly_payment into n from public.debts where id = a_debt;
  assert n = 5000, 'linking a bill does not set the monthly payment';
  update public.bills set amount = 6000 where id = a_bill;
  select monthly_payment into n from public.debts where id = a_debt;
  assert n = 6000, 'changing a bill does not change the monthly payment';
  update public.debts set monthly_payment = 1 where id = a_debt;
  select monthly_payment into n from public.debts where id = a_debt;
  assert n = 6000, 'the monthly payment differs from its bill';
  update public.bills set repeat = 'yearly', amount = 70000 where id = a_bill;
  select monthly_payment into n from public.debts where id = a_debt;
  assert n = 6000, 'a yearly bill sets the monthly payment';
  update public.debts set monthly_payment = 300 where id = a_debt;
  select monthly_payment into n from public.debts where id = a_debt;
  assert n = 300, 'the payment cannot be changed next to a yearly bill';
  update public.debts set bill_id = null where id = a_debt;

  -- A debt with a new bill: both or neither, once, and only the user's own.
  a_payment := gen_random_uuid();
  a_purchase := gen_random_uuid();
  perform public.save_debt_with_bill(a_payment, a_purchase, 'Sofa', 'instalments', 0, 200,
    a_food, '2027-01-31', 900, current_date);
  perform public.save_debt_with_bill(a_payment, a_purchase, 'Sofa', 'instalments', 0, 250,
    a_food, '2027-01-31', 1000, current_date);
  select count(*) into n from public.debts d join public.bills x on x.id = d.bill_id
    where d.name = 'Sofa' and d.owed_amount = 1000 and d.monthly_payment = 250
      and x.name = 'Sofa' and x.amount = 250 and x.repeat = 'monthly' and x.due_day = 31;
  assert n = 1, 'a debt and its new bill are not saved together once';
  select count(*) into before from public.bills;
  begin
    perform public.save_debt_with_bill(b_debt, gen_random_uuid(), 'X', 'loan', 0, 1,
      a_food, '2027-01-31');
    raise exception 'A can change B''s debt with a new bill';
  exception when sqlstate 'MS006' then null;
  end;
  begin
    perform public.save_debt_with_bill(gen_random_uuid(), b_bill, 'X', 'loan', 0, 1,
      a_food, '2027-01-31', 1, current_date);
    raise exception 'A can take over B''s bill';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.save_debt_with_bill(gen_random_uuid(), gen_random_uuid(), 'X', 'loan', 0, 1,
      b_food, '2027-01-31', 1, current_date);
    raise exception 'A can add a bill with B''s category';
  exception when foreign_key_violation then null;
  end;
  select count(*) into n from public.bills;
  assert n = before, 'a bill is left behind when its debt is not saved';
  perform public.delete_debt_with_bill(b_debt);
  perform public.delete_debt_with_bill(a_payment);
  select count(*) into n from public.debts where name = 'Sofa';
  assert n = 0, 'the debt is not deleted with its bill';
  select count(*) into n from public.bills;
  assert n = before - 1, 'only the bill of the deleted debt should go';
  perform public.save_debt_with_bill(a_debt, a_purchase, 'Car loan', 'loan', 2400, 80,
    a_food, '2027-02-28');
  select count(*) into n from public.debts
    where id = a_debt and bill_id = a_purchase and monthly_payment = 80 and owed_amount = 100;
  assert n = 1, 'a bill cannot be added to an existing debt';

  -- Progress: counts from the first amount, also after a new balance.
  a_payment := gen_random_uuid();
  insert into public.debts (id, name, kind, owed_amount, interest_rate, entered_on)
    values (a_payment, 'Ali', 'person', 1000, 0, current_date - 10);
  perform public.pay_debt(gen_random_uuid(), a_payment, a_food, 300, current_date);
  update public.debts set owed_amount = 600, entered_on = current_date where id = a_payment;
  select count(*) into n from public.debt_balances()
    where id = a_payment and owed = 600 and started_owed = 1000 and paid_total = 300;
  assert n = 1, 'a new balance changes the starting amount or what was paid';
  update public.debts set owed_amount = 500, entered_on = current_date - 10 where id = a_payment;
  select started_owed into n from public.debt_balances() where id = a_payment;
  assert n = 800, 'a correction on the first day does not change the starting amount';
  begin
    update public.debts set started_owed = 1 where id = a_payment;
    raise exception 'A can change the starting amount';
  exception when insufficient_privilege then null;
  end;
  select public.debt_paid_since(b_debt, '2000-01-01') into n;
  assert n = 0, 'A can read what B paid';

  -- An ended bill keeps its payments, and undoing the latest starts it again.
  insert into public.bills (id, name, category_id, amount, repeat, due_date, due_day)
    values (a_payment, 'Ends', a_food, 100, 'monthly', '2026-12-31', 31);
  a_correction := gen_random_uuid();
  perform public.pay_bill(a_correction, a_payment, '2026-12-31', 100, current_date);
  update public.bills set due_date = null where id = a_payment;
  select count(*) into n from public.bill_payments where bill_id = a_payment;
  assert n = 1, 'ending a bill deletes its payments';
  perform public.undo_bill_payment(a_correction);
  select count(*) into n from public.bills
    where id = a_payment and due_date = '2026-12-31' and repeat = 'monthly';
  assert n = 1, 'undoing the last payment does not start an ended bill again';
  update public.bills set due_date = null where id = b_bill;
  get diagnostics n = row_count;
  assert n = 0, 'A can end B''s bill';

  -- Imports: all rows or none, once, with new categories, and undone at once.
  select count(*) into before from public.transactions;
  rows := jsonb_build_array(
    jsonb_build_object('type', 'expense', 'category_id', a_food, 'amount', 100,
      'date', '2026-01-31', 'note', 'Import', 'money_account_id', a_cash),
    jsonb_build_object('type', 'expense', 'category_name', 'Pets', 'amount', 200,
      'date', '2026-02-01', 'note', 'Import'),
    jsonb_build_object('type', 'expense', 'category_name', ' pets', 'amount', 300,
      'date', '2026-02-01', 'note', 'Import'),
    jsonb_build_object('type', 'income', 'category_name', 'salary', 'amount', 400,
      'date', '2026-02-01', 'note', 'Import'));
  perform public.import_transactions(a_import, 'a.csv', rows - 0);
  perform public.import_transactions(a_import, 'a.csv', rows);
  select count(*) into n from public.transactions x join public.categories c on c.id = x.category_id
    where x.import_id = a_import and x.note = 'Import'
      and lower(c.name) = case x.amount when 100 then 'food' when 400 then 'salary' else 'pets' end;
  assert n = 4, 'an import is not saved once with the right categories';
  select count(*) into n from public.categories where lower(btrim(name)) in ('pets', 'salary');
  assert n = 2, 'an import adds a category that exists';
  begin
    perform public.import_transactions(gen_random_uuid(), 'bad.csv', rows || jsonb_build_array(
      jsonb_build_object('type', 'expense', 'category_id', b_food, 'amount', 1,
        'date', '2026-02-01', 'note', '')));
    raise exception 'A can import into B''s category';
  exception when foreign_key_violation then null;
  end;
  begin
    perform public.import_transactions(gen_random_uuid(), 'bad.csv', jsonb_build_array(
      jsonb_build_object('type', 'expense', 'category_id', a_food, 'amount', 1,
        'date', '2026-02-01', 'note', '', 'money_account_id', b_bank)));
    raise exception 'A can import into B''s money account';
  exception when foreign_key_violation then null;
  end;
  begin
    perform public.import_transactions(b_import, 'bad.csv', rows);
    raise exception 'A can take over B''s import';
  exception when unique_violation then null;
  end;
  begin
    perform public.import_transactions(gen_random_uuid(), 'none.csv', '[]');
    raise exception 'an import can be empty';
  exception when sqlstate 'MS008' then null;
  end;
  begin
    insert into public.transactions (category_id, type, amount, date, import_id)
      values (a_food, 'expense', 1, '2026-02-01', b_import);
    raise exception 'A can add to B''s import';
  exception when foreign_key_violation then null;
  end;
  select count(*) into n from public.transaction_imports;
  assert n = 1, 'a failed import leaves something behind';
  update public.transactions set note = 'Changed' where import_id = a_import and amount = 200;
  delete from public.transaction_imports where id = a_import;
  select count(*) into n from public.transactions;
  assert n = before, 'undoing an import does not delete exactly its transactions';
  -- So that deleting A below also covers imports.
  perform public.import_transactions(a_import, 'a.csv', rows);

  -- Deleted transactions: restored once, with the links that still exist.
  perform public.delete_transaction(id) from public.transactions where import_id = a_import;
  perform public.delete_transaction(id) from public.transactions where import_id = b_import;
  select count(*) into n from public.recently_deleted_transactions() where days_left = 30;
  assert n = 4, 'deleted transactions are not kept, or B''s are included';
  delete from public.categories where name = 'Pets';
  delete from public.money_accounts where id = a_cash;
  perform public.restore_transaction(d.id) from public.recently_deleted_transactions() d;
  select count(*) into n from public.transactions x join public.categories c on c.id = x.category_id
    where x.import_id = a_import and x.money_account_id is null
      and lower(c.name) = case x.amount when 100 then 'food' when 400 then 'salary' else 'pets' end;
  assert n = 4, 'transactions are not restored to the right category and import';
  select id into a_purchase from public.transactions where import_id = a_import limit 1;
  perform public.restore_transaction(a_purchase);
  begin
    perform public.restore_transaction(b_deleted);
    raise exception 'A can restore B''s transaction';
  exception when sqlstate 'MS009' then null;
  end;
  begin
    perform public.restore_transaction(gen_random_uuid());
    raise exception 'something that was never deleted can be restored';
  exception when sqlstate 'MS009' then null;
  end;

  -- A wishlist item is linked again.
  a_purchase := gen_random_uuid();
  update public.wishlist_items set status = 'waiting', transaction_id = null where id = a_wish;
  perform public.buy_wishlist_item(a_purchase, a_wish, a_food, 70, '2026-12-24');
  perform public.delete_transaction(a_purchase);
  perform public.restore_transaction(a_purchase);
  select count(*) into n from public.wishlist_items where id = a_wish and transaction_id = a_purchase;
  assert n = 1, 'restoring does not link the wishlist item';

  -- A bill that pays a debt is linked to both again.
  a_debt := gen_random_uuid();
  a_bill := gen_random_uuid();
  perform public.save_debt_with_bill(a_debt, a_bill, 'Phone plan', 'instalments', 0, 100,
    a_food, '2027-01-31', 1000, current_date);
  a_payment := gen_random_uuid();
  perform public.pay_bill(a_payment, a_bill, '2027-01-31', 100, current_date);
  select transaction_id into a_purchase from public.bill_payments where id = a_payment;
  perform public.delete_transaction(a_purchase);
  select owed into n from public.debt_balances() where id = a_debt;
  assert n = 1000, 'deleting a payment does not raise the debt';
  perform public.restore_transaction(a_purchase);
  select owed into n from public.debt_balances() where id = a_debt;
  assert n = 900, 'restoring a payment does not lower the debt';
  select count(*) into n from public.bill_payments where id = a_payment and transaction_id = a_purchase;
  assert n = 1, 'restoring does not link the payment of the bill';
  -- A balance entered meanwhile already includes the payment.
  perform public.delete_transaction(a_purchase);
  update public.debts set owed_amount = 850 where id = a_debt;
  perform public.restore_transaction(a_purchase);
  select owed into n from public.debt_balances() where id = a_debt;
  assert n = 850, 'a restored payment lowers a newer balance';
  -- Undone meanwhile, it comes back as an ordinary transaction.
  perform public.undo_bill_payment(a_payment);
  select count(*) into n from public.recently_deleted_transactions();
  assert n = 0, 'an undone payment can be restored';
  a_payment := gen_random_uuid();
  perform public.pay_bill(a_payment, a_bill, '2027-01-31', 100, current_date);
  select transaction_id into a_purchase from public.bill_payments where id = a_payment;
  perform public.delete_transaction(a_purchase);
  perform public.undo_bill_payment(a_payment);
  perform public.restore_transaction(a_purchase);
  select owed into n from public.debt_balances() where id = a_debt;
  assert n = 850, 'a payment that was undone still lowers the debt';
  -- A deleted bill keeps what it paid.
  a_payment := gen_random_uuid();
  perform public.pay_bill(a_payment, a_bill, '2027-01-31', 100, current_date);
  select transaction_id into a_purchase from public.bill_payments where id = a_payment;
  perform public.delete_transaction(a_purchase);
  delete from public.bills where id = a_bill;
  perform public.restore_transaction(a_purchase);
  select owed into n from public.debt_balances() where id = a_debt;
  assert n = 750, 'a payment of a deleted bill does not lower the debt again';
  -- An extra payment, and one of a debt that is gone.
  a_payment := gen_random_uuid();
  perform public.pay_debt(a_payment, a_debt, a_food, 50, current_date);
  select transaction_id into a_purchase from public.debt_payments where id = a_payment;
  perform public.delete_transaction(a_purchase);
  perform public.restore_transaction(a_purchase);
  select owed into n from public.debt_balances() where id = a_debt;
  assert n = 700, 'an extra payment is not restored';
  perform public.delete_transaction(a_purchase);
  delete from public.debts where id = a_debt;
  perform public.restore_transaction(a_purchase);
  select count(*) into n from public.transactions where id = a_purchase;
  assert n = 1, 'the payment of a deleted debt cannot be restored';

  -- A payment stays an expense, whether a bill, a debt or both are linked to it.
  select id into a_income from public.categories where name = 'Salary' and type = 'income';
  foreach t in array array['bill', 'debt', 'both', 'none'] loop
    a_bill := gen_random_uuid();
    a_debt := gen_random_uuid();
    a_payment := gen_random_uuid();
    a_paid := gen_random_uuid();
    if t = 'bill' then
      insert into public.bills (id, name, category_id, amount, repeat, due_date, due_day)
        values (a_bill, 'Water', a_food, 100, 'monthly', '2027-01-31', 31);
    elsif t = 'debt' then
      insert into public.debts (id, name, kind, owed_amount, interest_rate)
        values (a_debt, 'Siti', 'person', 1000, 0);
    elsif t = 'both' then
      perform public.save_debt_with_bill(a_debt, a_bill, 'Phone', 'instalments', 0, 100,
        a_food, '2027-01-31', 1000, current_date);
    end if;
    if t = 'none' then
      insert into public.transactions (id, category_id, type, amount, date)
        values (a_paid, a_food, 'expense', 100, current_date);
    elsif t = 'debt' then
      perform public.pay_debt(a_payment, a_debt, a_food, 100, current_date);
      select transaction_id into a_paid from public.debt_payments where id = a_payment;
    else
      perform public.pay_bill(a_payment, a_bill, '2027-01-31', 100, current_date);
      select transaction_id into a_paid from public.bill_payments where id = a_payment;
    end if;
    select count(*) into n from public.bill_payments where transaction_id = a_paid;
    assert n = case when t in ('bill', 'both') then 1 else 0 end, 'wrong bill link: ' || t;
    select count(*) into n from public.debt_payments where transaction_id = a_paid;
    assert n = case when t in ('debt', 'both') then 1 else 0 end, 'wrong debt link: ' || t;

    begin
      update public.transactions set type = 'income', category_id = a_income where id = a_paid;
      assert t = 'none', 'a payment can become income: ' || t;
    exception when sqlstate 'MS010' then
      assert t <> 'none', 'an ordinary transaction cannot change its type';
    end;
    select count(*) into n from public.transactions
      where id = a_paid and type = case when t = 'none' then 'income' else 'expense' end;
    assert n = 1, 'the type is wrong after the change: ' || t;
    if t in ('debt', 'both') then
      select owed into n from public.debt_balances() where id = a_debt;
      assert n = 900, 'a refused change of type changes the debt: ' || t;
    end if;

    -- The app always sends the type, also when something else changed.
    if t <> 'none' then
      update public.transactions
        set type = 'expense', category_id = a_food, amount = 150, note = 'Edited'
        where id = a_paid;
      select count(*) into n from public.transactions
        where id = a_paid and amount = 150 and note = 'Edited';
      assert n = 1, 'a payment can no longer be edited: ' || t;
    end if;
    if t in ('debt', 'both') then
      select owed into n from public.debt_balances() where id = a_debt;
      assert n = 850, 'editing a payment does not change the debt: ' || t;
    end if;
  end loop;
  -- One that became income before this was refused can be corrected.
  a_debt := gen_random_uuid();
  a_paid := gen_random_uuid();
  insert into public.debts (id, name, kind, owed_amount, interest_rate)
    values (a_debt, 'Mei', 'person', 1000, 0);
  insert into public.transactions (id, category_id, type, amount, date)
    values (a_paid, a_income, 'income', 100, current_date);
  insert into public.debt_payments (debt_id, transaction_id) values (a_debt, a_paid);
  update public.transactions set type = 'expense', category_id = a_food where id = a_paid;
  select count(*) into n from public.transactions where id = a_paid and type = 'expense';
  assert n = 1, 'a payment that is income cannot become an expense again';

  -- Saving for an item: the goal follows the price until the item is decided.
  a_wish := gen_random_uuid();
  insert into public.wishlist_items (id, name, price, kind, added_on, wait_days)
    values (a_wish, 'Bike', 9000, 'want', '2026-12-17', 7);
  insert into public.savings_goals (id, name, target_amount, wishlist_item_id)
    values (a_wish, 'Bike', 1, a_wish);
  select target_amount into n from public.savings_goals where id = a_wish;
  assert n = 9000, 'the target of a goal is not the price of its item';
  update public.wishlist_items set price = 8000 where id = a_wish;
  update public.savings_goals set name = 'New bike' where id = a_wish;
  select target_amount into n from public.savings_goals where id = a_wish;
  assert n = 8000, 'a new price does not change the goal';
  update public.savings_goals set target_amount = 1 where id = a_wish;
  select target_amount into n from public.savings_goals where id = a_wish;
  assert n = 8000, 'the target can differ from the price';
  insert into public.savings_entries (goal_id, type, amount, date) values
    (a_wish, 'deposit', 500, '2026-11-30'), (a_wish, 'deposit', 300, '2026-12-01');
  select sum(saved) into n from public.wish_savings_before('2026-12-01');
  assert n = 500, 'savings of this month count, or B''s are included';
  insert into public.savings_entries (goal_id, type, amount, date)
    values (a_wish, 'withdrawal', 600, '2026-12-02');
  select sum(saved) into n from public.wish_savings_before('2026-12-01');
  assert n = 200, 'money that was taken out still counts as saved';
  begin
    insert into public.savings_goals (name, target_amount, wishlist_item_id)
      values ('Second', 1, a_wish);
    raise exception 'an item can have two goals';
  exception when unique_violation then null;
  end;
  begin
    insert into public.savings_goals (name, target_amount, wishlist_item_id)
      values ('X', 1, b_wish);
    raise exception 'A can save for B''s item';
  exception when sqlstate 'MS003' or foreign_key_violation then null;
  end;
  begin
    perform public.skip_wishlist_item(b_wish, true);
    raise exception 'A can skip B''s item';
  exception when sqlstate 'MS003' then null;
  end;
  perform public.skip_wishlist_item(a_wish, false);
  perform public.skip_wishlist_item(a_wish, true);
  select count(*) into n from public.savings_goals
    where id = a_wish and wishlist_item_id is null and saved_amount = 200;
  assert n = 1, 'a goal that is kept should become an ordinary one';
  update public.savings_goals set target_amount = 1 where id = a_wish;
  begin
    update public.savings_goals set wishlist_item_id = a_wish where id = a_wish;
    raise exception 'a skipped item can get a goal';
  exception when sqlstate 'MS003' then null;
  end;
  begin
    perform public.buy_wishlist_item(gen_random_uuid(), a_wish, a_food, 1, '2026-12-24');
    raise exception 'a skipped item can be bought';
  exception when sqlstate 'MS003' then null;
  end;
  -- Deleted with the decision, or kept when only the item is deleted.
  foreach t in array array['buy', 'skip', 'delete', 'keep'] loop
    a_wish := gen_random_uuid();
    insert into public.wishlist_items (id, name, price, kind, added_on, wait_days)
      values (a_wish, t, 100, 'want', '2026-12-17', 7);
    insert into public.savings_goals (id, name, target_amount, wishlist_item_id)
      values (a_wish, t, 100, a_wish);
    insert into public.savings_entries (goal_id, type, amount, date)
      values (a_wish, 'deposit', 100, '2026-12-24');
    if t = 'buy' then
      perform public.buy_wishlist_item(gen_random_uuid(), a_wish, a_food, 100, '2026-12-24',
        p_delete_goal => true);
    elsif t = 'skip' then
      perform public.skip_wishlist_item(a_wish, true);
    elsif t = 'delete' then
      delete from public.wishlist_items where id = a_wish;
    end if;
    select count(*) into n from public.savings_goals where id = a_wish;
    assert n = case when t in ('buy', 'skip') then 0 else 1 end, 'wrong goal deleted: ' || t;
  end loop;
  -- The last one stays linked, so that deleting A below also covers that.
  select count(*) into n from public.savings_goals where wishlist_item_id is not null;
  assert n = 1, 'a goal is linked to an item that is gone';

  -- After 30 days it is gone.
  perform public.delete_transaction(a_purchase);
  reset role;
  update public.deleted_transactions set deleted_at = now() - interval '30 days'
    where id = a_purchase;
  set local role authenticated;
  begin
    perform public.restore_transaction(a_purchase);
    raise exception 'a transaction can be restored after 30 days';
  exception when sqlstate 'MS009' then null;
  end;
  perform public.recently_deleted_transactions();
  select count(*) into n from public.deleted_transactions;
  assert n = 0, 'old deleted transactions are not erased';
  -- So that deleting A below also covers this table.
  perform public.delete_transaction(id) from public.transactions where import_id = a_import;

  -- Advice: twenty requests a day, and only the function can reach the count.
  for i in 1..20 loop
    assert public.count_advice_request(), 'advice is refused too early';
  end loop;
  assert not public.count_advice_request(), 'the daily advice limit does not work';
  begin
    perform 1 from public.advice_usage;
    raise exception 'A can read advice usage';
  exception when insufficient_privilege then null;
  end;
  begin
    delete from public.advice_usage;
    raise exception 'A can reset the advice limit';
  exception when insufficient_privilege then null;
  end;
  reset role;
  select requests into n from public.advice_usage where user_id = a;
  assert n = 20, 'refused advice requests are counted';
  select requests into n from public.advice_usage where user_id = b;
  assert n = 3, 'A''s advice requests count for B';
  update public.advice_usage set day = day - 1 where user_id = a;
  set local role authenticated;
  assert public.count_advice_request(), 'the advice limit does not end the next day';

  -- Act as a visitor who is not signed in.
  reset role;
  perform set_config('request.jwt.claims', '{"role": "anon"}', true);
  perform set_config('request.jwt.claim.sub', '', true);
  set local role anon;
  foreach t in array array['profiles', 'categories', 'transactions', 'budgets', 'savings_goals',
    'savings_entries', 'bills', 'bill_payments', 'wishlist_items', 'money_accounts',
    'money_transfers', 'money_corrections', 'debts', 'debt_payments', 'transaction_imports',
    'deleted_transactions', 'advice_usage'] loop
    begin
      execute format('select 1 from public.%I', t);
      raise exception 'visitors can read %', t;
    exception when insufficient_privilege then null;
    end;
  end loop;
  begin
    perform public.monthly_totals('2026-12-01');
    raise exception 'visitors can read monthly totals';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.money_account_balances();
    raise exception 'visitors can read money account balances';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.money_account_history(b_bank, 0, 1);
    raise exception 'visitors can read the history of an account';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.debt_balances();
    raise exception 'visitors can read debts';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.debt_paid_since(b_debt, '2000-01-01');
    raise exception 'visitors can read what was paid';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.pay_debt(gen_random_uuid(), b_debt, b_food, 1, current_date);
    raise exception 'visitors can pay debts';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.undo_debt_payment(b_paid);
    raise exception 'visitors can undo debt payments';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.save_debt_with_bill(gen_random_uuid(), gen_random_uuid(), 'X', 'loan', 0, 1,
      b_food, '2027-01-31', 1, current_date);
    raise exception 'visitors can add debts';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.delete_debt_with_bill(b_debt);
    raise exception 'visitors can delete debts';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.import_transactions(gen_random_uuid(), 'a.csv', rows);
    raise exception 'visitors can import transactions';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.delete_transaction(b_paid);
    raise exception 'visitors can delete transactions';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.restore_transaction(b_deleted);
    raise exception 'visitors can restore transactions';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.recently_deleted_transactions();
    raise exception 'visitors can read deleted transactions';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.correct_money_balance(gen_random_uuid(), b_bank, 1, '2026-12-24');
    raise exception 'visitors can correct balances';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.delete_account();
    raise exception 'visitors can call delete_account';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.pay_bill(gen_random_uuid(), b_bill, '2026-12-31', 100, '2026-12-24');
    raise exception 'visitors can pay bills';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.undo_bill_payment(a_payment);
    raise exception 'visitors can undo payments';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.buy_wishlist_item(gen_random_uuid(), b_wish, b_food, 100, '2026-12-24');
    raise exception 'visitors can buy wishlist items';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.skip_wishlist_item(b_wish, true);
    raise exception 'visitors can skip wishlist items';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.wish_savings_before('2027-01-01');
    raise exception 'visitors can read savings';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.count_advice_request();
    raise exception 'visitors can ask for advice';
  exception when insufficient_privilege then null;
  end;
  reset role;

  -- Deleting an account needs a recent sign-in with the password.
  perform set_config('request.jwt.claim.sub', a::text, true);
  set local role authenticated;
  foreach sign_ins in array array[
    null,
    '[]',
    json_build_array(json_build_object('method', 'password',
      'timestamp', extract(epoch from now())::bigint - 301)),
    json_build_array(json_build_object('method', 'otp',
      'timestamp', extract(epoch from now())::bigint))
  ]::json[] loop
    perform set_config('request.jwt.claims',
      json_build_object('sub', a, 'role', 'authenticated', 'amr', sign_ins)::text, true);
    begin
      perform public.delete_account();
      raise exception 'an account can be deleted without a recent password sign-in';
    exception when sqlstate 'MS004' then null;
    end;
  end loop;

  -- A deletes their account. All of A's data goes, and B keeps theirs.
  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated', 'amr',
      json_build_array(json_build_object('method', 'password',
        'timestamp', extract(epoch from now())::bigint)))::text, true);
  perform public.delete_account();
  reset role;
  select count(*) into n from auth.users where id = a;
  assert n = 0, 'A could not delete their account';
  select count(*) into n from public.profiles where id = a;
  assert n = 0, 'deleted account left its profile behind';
  foreach t in array array['categories', 'transactions', 'budgets', 'savings_goals',
    'savings_entries', 'bills', 'bill_payments', 'wishlist_items', 'money_accounts',
    'money_transfers', 'money_corrections', 'debts', 'debt_payments', 'transaction_imports',
    'deleted_transactions', 'advice_usage'] loop
    execute format('select count(*) from public.%I where user_id = $1', t) into n using a;
    assert n = 0, 'deleted account left data behind in ' || t;
    execute format('select count(*) from public.%I where user_id = $1', t) into n using b;
    assert n > 0, 'deleting A removed B''s ' || t;
  end loop;
  select count(*) into n from auth.users where id = b;
  assert n = 1, 'deleting A removed B';
end;
$$;

rollback;

select 'PASS: users can only reach their own data' as result;
