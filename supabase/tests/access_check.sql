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
  t text;
  n int;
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

  -- Act as user A.
  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', a::text, true);
  set local role authenticated;

  select count(*) into n from public.profiles;
  assert n = 1, 'A should see only their own profile';
  foreach t in array array['categories', 'transactions', 'budgets', 'savings_goals', 'savings_entries'] loop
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

  -- Act as a visitor who is not signed in.
  reset role;
  perform set_config('request.jwt.claims', '{"role": "anon"}', true);
  perform set_config('request.jwt.claim.sub', '', true);
  set local role anon;
  foreach t in array array['profiles', 'categories', 'transactions', 'budgets', 'savings_goals', 'savings_entries'] loop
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
    perform public.delete_account();
    raise exception 'visitors can call delete_account';
  exception when insufficient_privilege then null;
  end;
  reset role;

  -- A deletes their account. All of A's data goes, and B keeps theirs.
  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', a::text, true);
  set local role authenticated;
  perform public.delete_account();
  reset role;
  select count(*) into n from auth.users where id = a;
  assert n = 0, 'A could not delete their account';
  select count(*) into n from public.profiles where id = a;
  assert n = 0, 'deleted account left its profile behind';
  foreach t in array array['categories', 'transactions', 'budgets', 'savings_goals', 'savings_entries'] loop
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
