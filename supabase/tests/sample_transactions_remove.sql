-- Removes what sample_transactions_add.sql added. Replace YOUR_EMAIL below with
-- the same email first. It deletes only that user's transactions whose note
-- ends with [test], and the money account named "Test account [test]".
do $$
declare
  owner uuid;
begin
  select id into owner from auth.users where lower(email) = lower('YOUR_EMAIL');
  if owner is null then
    raise exception 'No user has this email. Replace YOUR_EMAIL in the script first.';
  end if;
  delete from public.transactions where user_id = owner and note like '%[test]';
  delete from public.money_accounts where user_id = owner and name = 'Test account [test]';
end;
$$;

select 'Removed the test transactions' as result;
