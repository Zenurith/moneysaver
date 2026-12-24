-- Savings goals, and the money added to or taken out of them.
-- saved_amount is kept up to date by a trigger. Users cannot set it, and it
-- can never go below zero, even when two devices take money out at once.
begin;

create table public.savings_goals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 60),
  target_amount bigint not null check (target_amount between 1 and 100000000000),
  target_date date,
  saved_amount bigint not null default 0
    constraint savings_not_negative check (saved_amount >= 0),
  created_at timestamptz not null default now(),
  -- Target for the foreign key below.
  unique (id, user_id)
);
create index savings_goals_by_user on public.savings_goals (user_id);

create table public.savings_entries (
  id uuid primary key default gen_random_uuid(),
  -- Tied to the user through the goal. A second link to auth.users could
  -- delete entries one by one before their goal and trip the check above.
  user_id uuid not null default auth.uid(),
  goal_id uuid not null,
  type text not null check (type in ('deposit', 'withdrawal')),
  amount bigint not null check (amount between 1 and 100000000000),
  date date not null,
  created_at timestamptz not null default now(),
  foreign key (goal_id, user_id)
    references public.savings_goals (id, user_id) on delete cascade
);
create index savings_entries_by_goal
  on public.savings_entries (goal_id, date desc, created_at desc);

alter table public.savings_goals enable row level security;
alter table public.savings_entries enable row level security;

create policy "Manage own savings goals" on public.savings_goals
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Manage own savings entries" on public.savings_entries
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

revoke all on public.savings_goals, public.savings_entries from anon, authenticated;
grant select, delete,
  insert (id, name, target_amount, target_date),
  update (id, name, target_amount, target_date)
  on public.savings_goals to authenticated;
grant select, insert, update, delete on public.savings_entries to authenticated;

-- Runs with the owner's rights because users cannot change saved_amount.
create function public.update_saved_amount() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  change bigint := 0;
begin
  if tg_op = 'UPDATE' and (new.goal_id, new.user_id) <> (old.goal_id, old.user_id) then
    raise exception 'an entry cannot move to another goal';
  end if;
  if tg_op <> 'DELETE' then
    change := change + case new.type when 'deposit' then new.amount else -new.amount end;
  end if;
  if tg_op <> 'INSERT' then
    change := change - case old.type when 'deposit' then old.amount else -old.amount end;
  end if;
  -- Matches nothing when the goal itself is being deleted.
  update public.savings_goals set saved_amount = saved_amount + change
    where id = coalesce(new.goal_id, old.goal_id)
      and user_id = coalesce(new.user_id, old.user_id);
  return null;
end;
$$;
revoke execute on function public.update_saved_amount() from public, anon, authenticated;

create trigger on_savings_entry_changed
  after insert or update or delete on public.savings_entries
  for each row execute function public.update_saved_amount();

commit;
