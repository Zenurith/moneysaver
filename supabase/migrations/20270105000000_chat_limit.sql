-- Raises the daily limit from 10 to 20, because the wishlist chat shares it with
-- "Can I afford it?". Changes no data, and the rules stay the same otherwise.
begin;

create or replace function public.count_advice_request() returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  today date := (now() at time zone 'Asia/Kuala_Lumpur')::date;
begin
  insert into public.advice_usage as usage (user_id, day, requests)
    values ((select auth.uid()), today, 1)
    on conflict (user_id) do update set
      day = today,
      requests = case when usage.day = today then usage.requests + 1 else 1 end
    where usage.day <> today or usage.requests < 20;
  return found;
end;
$$;

commit;
