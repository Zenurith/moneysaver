-- Limits how often each user can ask the financial helper for advice, because
-- all users share one Gemini allowance. Holds no financial data.
begin;

-- One row per user: the last day they asked, and how often that day.
create table public.advice_usage (
  user_id uuid primary key references auth.users (id) on delete cascade,
  day date not null,
  requests int not null check (requests > 0)
);

-- No policies and no grants: only the function below can reach it.
alter table public.advice_usage enable row level security;
revoke all on public.advice_usage from anon, authenticated;

-- Counts one request by the caller. Returns false, and counts nothing, once
-- they have made 10 on the same day, Malaysian time.
-- Runs with the owner's rights because users cannot change the table. It takes
-- no arguments, so it can only ever count for the caller.
create function public.count_advice_request() returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  today date := (now() at time zone 'Asia/Kuala_Lumpur')::date;
begin
  insert into public.advice_usage as usage (user_id, day, requests)
    values ((select auth.uid()), today, 1)
    on conflict (user_id) do update set
      day = today,
      requests = case when usage.day = today then usage.requests + 1 else 1 end
    where usage.day <> today or usage.requests < 10;
  return found;
end;
$$;
revoke execute on function public.count_advice_request() from public, anon;
grant execute on function public.count_advice_request() to authenticated;

commit;
