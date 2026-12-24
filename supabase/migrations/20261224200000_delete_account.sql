-- Lets signed-in users delete their own account. Deleting the user also
-- removes their profile, categories, transactions and budgets.
-- Runs with the owner's rights because users cannot change auth.users. It
-- takes no arguments, so it can only ever delete the caller.
create function public.delete_account() returns void
language sql security definer set search_path = '' as $$
  delete from auth.users where id = (select auth.uid());
$$;
revoke execute on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
