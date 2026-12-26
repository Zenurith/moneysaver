-- Deleting an account now needs a password sign-in from the last 5 minutes, so
-- a stolen session alone is not enough. The app signs in with the password
-- just before it calls this. Refreshing a session does not renew that time.
create or replace function public.delete_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  -- Supabase signs "amr" into the session: how the user signed in, and when.
  if not exists (
    select 1
    from jsonb_array_elements(
      case jsonb_typeof(auth.jwt() -> 'amr') when 'array' then auth.jwt() -> 'amr' end
    ) as sign_in
    where sign_in ->> 'method' = 'password'
      and (sign_in ->> 'timestamp')::bigint > extract(epoch from now()) - 300
  ) then
    raise exception 'a recent password sign-in is needed' using errcode = 'MS004';
  end if;
  delete from auth.users where id = (select auth.uid());
end;
$$;
revoke execute on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
