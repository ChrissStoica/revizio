-- Revizio initial schema: multi-tenant foundation + RLS
-- Apply via Supabase SQL editor or: supabase db push / migration up

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------------------
-- Helpers: updated_at
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- companies
-- ---------------------------------------------------------------------------
create table public.companies (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  cui text not null default '',
  phone text not null default '',
  email text not null default '',
  address text not null default '',
  city text not null default '',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create trigger companies_set_updated_at
before update on public.companies
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- profiles (1:1 with auth.users)
-- ---------------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  company_id uuid not null references public.companies (id) on delete restrict,
  full_name text not null default '',
  role text not null default 'operator'
    check (role in ('admin', 'technician', 'operator')),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index profiles_company_id_idx on public.profiles (company_id);

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

-- Current user's company (used by RLS). SECURITY DEFINER + fixed search_path.
-- Created after profiles so the SQL body validates.
create or replace function public.get_my_company_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select company_id
  from public.profiles
  where id = auth.uid()
$$;

revoke all on function public.get_my_company_id() from public;
grant execute on function public.get_my_company_id() to authenticated;

-- ---------------------------------------------------------------------------
-- customers
-- ---------------------------------------------------------------------------
create table public.customers (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  company_name text not null,
  contact_name text not null default '',
  phone text not null default '',
  email text not null default '',
  address text not null default '',
  city text not null default '',
  notes text not null default '',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index customers_company_id_idx on public.customers (company_id);

create trigger customers_set_updated_at
before update on public.customers
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- service_types
-- ---------------------------------------------------------------------------
create table public.service_types (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  name text not null,
  default_recurrence_months integer not null default 12
    check (default_recurrence_months > 0),
  default_notification_days integer not null default 30
    check (default_notification_days >= 0),
  active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  unique (company_id, name)
);

create index service_types_company_id_idx on public.service_types (company_id);

create trigger service_types_set_updated_at
before update on public.service_types
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- service_revisions
-- ---------------------------------------------------------------------------
create table public.service_revisions (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  customer_id uuid not null references public.customers (id) on delete cascade,
  service_type_id uuid not null references public.service_types (id) on delete restrict,
  title text not null,
  location text not null default '',
  last_inspection_date date not null,
  next_inspection_date date not null,
  recurrence_months integer not null default 12
    check (recurrence_months > 0),
  notes text not null default '',
  contacted boolean not null default false,
  operational_status text not null default 'scheduled'
    check (operational_status in ('scheduled', 'in_progress', 'completed', 'cancelled')),
  assigned_user_id uuid null references public.profiles (id) on delete set null,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index service_revisions_company_id_idx
  on public.service_revisions (company_id);
create index service_revisions_customer_id_idx
  on public.service_revisions (customer_id);
create index service_revisions_next_inspection_date_idx
  on public.service_revisions (next_inspection_date);
create index service_revisions_assigned_user_id_idx
  on public.service_revisions (assigned_user_id);

create trigger service_revisions_set_updated_at
before update on public.service_revisions
for each row execute function public.set_updated_at();

-- Keep company_id aligned with related customer / service_type / assignee.
create or replace function public.enforce_revision_company_isolation()
returns trigger
language plpgsql
as $$
declare
  customer_company uuid;
  type_company uuid;
  assignee_company uuid;
begin
  select company_id into customer_company
  from public.customers where id = new.customer_id;

  if customer_company is null then
    raise exception 'customer % not found', new.customer_id;
  end if;

  if new.company_id is distinct from customer_company then
    raise exception 'service_revisions.company_id must match customers.company_id';
  end if;

  select company_id into type_company
  from public.service_types where id = new.service_type_id;

  if type_company is null then
    raise exception 'service_type % not found', new.service_type_id;
  end if;

  if new.company_id is distinct from type_company then
    raise exception 'service_revisions.company_id must match service_types.company_id';
  end if;

  if new.assigned_user_id is not null then
    select company_id into assignee_company
    from public.profiles where id = new.assigned_user_id;

    if assignee_company is null then
      raise exception 'assigned user % not found', new.assigned_user_id;
    end if;

    if new.company_id is distinct from assignee_company then
      raise exception 'assigned_user_id must belong to the same company';
    end if;
  end if;

  return new;
end;
$$;

create trigger service_revisions_enforce_company
before insert or update on public.service_revisions
for each row execute function public.enforce_revision_company_isolation();

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.companies enable row level security;
alter table public.profiles enable row level security;
alter table public.customers enable row level security;
alter table public.service_types enable row level security;
alter table public.service_revisions enable row level security;

-- companies
create policy "companies_select_own"
  on public.companies for select to authenticated
  using (id = public.get_my_company_id());

create policy "companies_update_own"
  on public.companies for update to authenticated
  using (id = public.get_my_company_id())
  with check (id = public.get_my_company_id());

-- Allow creating a company during future onboarding (before profile exists).
create policy "companies_insert_authenticated"
  on public.companies for insert to authenticated
  with check (true);

-- profiles
create policy "profiles_select_same_company"
  on public.profiles for select to authenticated
  using (company_id = public.get_my_company_id());

create policy "profiles_insert_self"
  on public.profiles for insert to authenticated
  with check (id = auth.uid());

create policy "profiles_update_self"
  on public.profiles for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- customers
create policy "customers_select_own_company"
  on public.customers for select to authenticated
  using (company_id = public.get_my_company_id());

create policy "customers_insert_own_company"
  on public.customers for insert to authenticated
  with check (company_id = public.get_my_company_id());

create policy "customers_update_own_company"
  on public.customers for update to authenticated
  using (company_id = public.get_my_company_id())
  with check (company_id = public.get_my_company_id());

create policy "customers_delete_own_company"
  on public.customers for delete to authenticated
  using (company_id = public.get_my_company_id());

-- service_types
create policy "service_types_select_own_company"
  on public.service_types for select to authenticated
  using (company_id = public.get_my_company_id());

create policy "service_types_insert_own_company"
  on public.service_types for insert to authenticated
  with check (company_id = public.get_my_company_id());

create policy "service_types_update_own_company"
  on public.service_types for update to authenticated
  using (company_id = public.get_my_company_id())
  with check (company_id = public.get_my_company_id());

create policy "service_types_delete_own_company"
  on public.service_types for delete to authenticated
  using (company_id = public.get_my_company_id());

-- service_revisions
create policy "service_revisions_select_own_company"
  on public.service_revisions for select to authenticated
  using (company_id = public.get_my_company_id());

create policy "service_revisions_insert_own_company"
  on public.service_revisions for insert to authenticated
  with check (company_id = public.get_my_company_id());

create policy "service_revisions_update_own_company"
  on public.service_revisions for update to authenticated
  using (company_id = public.get_my_company_id())
  with check (company_id = public.get_my_company_id());

create policy "service_revisions_delete_own_company"
  on public.service_revisions for delete to authenticated
  using (company_id = public.get_my_company_id());
