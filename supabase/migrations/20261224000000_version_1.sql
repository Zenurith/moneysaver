-- Money Saver version 1: tables, access rules and new-user setup.
-- Amounts are positive whole sen/cents. Every row belongs to one user.
begin;

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 80),
  currency text not null check (currency in ('EUR', 'GBP', 'MYR', 'SGD', 'USD')),
  created_at timestamptz not null default now()
);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 40),
  type text not null check (type in ('income', 'expense')),
  icon text not null default 'category',
  color text not null default '#4D8B70' check (color ~ '^#[0-9A-Fa-f]{6}$'),
  created_at timestamptz not null default now(),
  -- Targets for the foreign keys below.
  unique (id, user_id),
  unique (id, user_id, type)
);
create unique index categories_unique_name
  on public.categories (user_id, type, lower(btrim(name)));

create table public.transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  category_id uuid not null,
  type text not null check (type in ('income', 'expense')),
  amount bigint not null check (amount between 1 and 100000000000),
  date date not null,
  note text not null default '' check (char_length(note) <= 500),
  created_at timestamptz not null default now(),
  -- The category must be the same user's and the same type. A category that is
  -- in use cannot be deleted.
  foreign key (category_id, user_id, type)
    references public.categories (id, user_id, type)
);
create index transactions_by_date on public.transactions (user_id, date desc);
create index transactions_by_category on public.transactions (category_id);

create table public.budgets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- Null means a budget for all spending.
  category_id uuid,
  period text not null check (period ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),
  limit_amount bigint not null check (limit_amount between 1 and 100000000000),
  alert_threshold int not null default 80 check (alert_threshold between 1 and 100),
  created_at timestamptz not null default now(),
  foreign key (category_id, user_id)
    references public.categories (id, user_id) on delete cascade,
  unique nulls not distinct (user_id, period, category_id)
);
create index budgets_by_category on public.budgets (category_id);

-- Row Level Security: signed-in users reach only their own rows.
alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.transactions enable row level security;
alter table public.budgets enable row level security;

create policy "Read own profile" on public.profiles
  for select to authenticated using ((select auth.uid()) = id);
create policy "Update own profile" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id) with check ((select auth.uid()) = id);
create policy "Manage own categories" on public.categories
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Manage own transactions" on public.transactions
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Manage own budgets" on public.budgets
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- Visitors who are not signed in get nothing. Currency is fixed after sign-up,
-- because changing it would relabel existing amounts without converting them.
revoke all on public.profiles, public.categories, public.transactions, public.budgets
  from anon, authenticated;
grant select, update (name) on public.profiles to authenticated;
grant select, insert, update, delete
  on public.categories, public.transactions, public.budgets to authenticated;

-- Creates the profile and default categories with every new account.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, name, currency) values (
    new.id,
    coalesce(nullif(left(btrim(new.raw_user_meta_data ->> 'name'), 80), ''), 'Friend'),
    case when new.raw_user_meta_data ->> 'currency' in ('EUR', 'GBP', 'MYR', 'SGD', 'USD')
      then new.raw_user_meta_data ->> 'currency' else 'MYR' end
  );
  insert into public.categories (user_id, name, type, icon, color) values
    (new.id, 'Food', 'expense', 'food', '#D9824B'),
    (new.id, 'Transport', 'expense', 'transport', '#4C7FA6'),
    (new.id, 'Shopping', 'expense', 'shopping', '#A9628D'),
    (new.id, 'Bills', 'expense', 'bills', '#7A6BB0'),
    (new.id, 'Health', 'expense', 'health', '#C65B5B'),
    (new.id, 'Entertainment', 'expense', 'entertainment', '#C29A3A'),
    (new.id, 'Other', 'expense', 'category', '#728077'),
    (new.id, 'Salary', 'income', 'salary', '#34785B'),
    (new.id, 'Other', 'income', 'category', '#4D8B70');
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

commit;
