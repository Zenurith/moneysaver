-- Totals per type and category for the month containing the given date.
-- Added up here because the API returns at most 1,000 rows per request.
create function public.monthly_totals(month date)
returns table (type text, category_id uuid, total bigint)
language sql stable security invoker set search_path = '' as $$
  select t.type, t.category_id, sum(t.amount)::bigint
  from public.transactions t
  where t.user_id = (select auth.uid())
    and t.date >= date_trunc('month', month::timestamp)::date
    and t.date < (date_trunc('month', month::timestamp) + interval '1 month')::date
  group by t.type, t.category_id;
$$;
revoke execute on function public.monthly_totals(date) from public, anon;
grant execute on function public.monthly_totals(date) to authenticated;
