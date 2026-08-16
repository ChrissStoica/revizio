-- Company capabilities + locations foundation
-- Additive: no drops. Backfills default location and tracked_services.location_id.

-- ---------------------------------------------------------------------------
-- companies: provider / beneficiary capabilities
-- ---------------------------------------------------------------------------
alter table public.companies
  add column if not exists is_provider boolean not null default true;

alter table public.companies
  add column if not exists is_beneficiary boolean not null default false;

update public.companies
set
  is_provider = coalesce(is_provider, true),
  is_beneficiary = coalesce(is_beneficiary, false);

alter table public.companies
  drop constraint if exists companies_capabilities_check;

alter table public.companies
  add constraint companies_capabilities_check
  check (is_provider or is_beneficiary);

-- ---------------------------------------------------------------------------
-- locations
-- ---------------------------------------------------------------------------
create table if not exists public.locations (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  name text not null,
  address text not null default '',
  city text not null default '',
  notes text not null default '',
  is_default boolean not null default false,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  unique (company_id, name)
);

create index if not exists locations_company_id_idx
  on public.locations (company_id);

create unique index if not exists locations_one_default_per_company_idx
  on public.locations (company_id)
  where is_default;

drop trigger if exists locations_set_updated_at on public.locations;
create trigger locations_set_updated_at
before update on public.locations
for each row execute function public.set_updated_at();

create or replace function public.enforce_location_company_immutable()
returns trigger
language plpgsql
as $$
begin
  if tg_op = 'UPDATE' and new.company_id is distinct from old.company_id then
    raise exception 'locations.company_id cannot be changed';
  end if;
  return new;
end;
$$;

drop trigger if exists locations_enforce_company_immutable on public.locations;
create trigger locations_enforce_company_immutable
before update on public.locations
for each row execute function public.enforce_location_company_immutable();

alter table public.locations enable row level security;

drop policy if exists "locations_select_own_company" on public.locations;
create policy "locations_select_own_company"
  on public.locations for select to authenticated
  using (company_id = public.get_my_company_id());

drop policy if exists "locations_insert_own_company" on public.locations;
create policy "locations_insert_own_company"
  on public.locations for insert to authenticated
  with check (company_id = public.get_my_company_id());

drop policy if exists "locations_update_own_company" on public.locations;
create policy "locations_update_own_company"
  on public.locations for update to authenticated
  using (company_id = public.get_my_company_id())
  with check (company_id = public.get_my_company_id());

drop policy if exists "locations_delete_own_company" on public.locations;
create policy "locations_delete_own_company"
  on public.locations for delete to authenticated
  using (company_id = public.get_my_company_id());

-- ---------------------------------------------------------------------------
-- Backfill: one default location per company
-- ---------------------------------------------------------------------------
insert into public.locations (company_id, name, address, city, notes, is_default)
select
  c.id,
  'Locație principală',
  coalesce(c.address, ''),
  coalesce(c.city, ''),
  '',
  true
from public.companies c
where not exists (
  select 1 from public.locations l where l.company_id = c.id
);

-- ---------------------------------------------------------------------------
-- tracked_services.location_id
-- ---------------------------------------------------------------------------
alter table public.tracked_services
  add column if not exists location_id uuid
    references public.locations (id) on delete set null;

create index if not exists tracked_services_location_id_idx
  on public.tracked_services (location_id);

update public.tracked_services ts
set location_id = d.id
from public.locations d
where d.company_id = ts.company_id
  and d.is_default = true
  and ts.location_id is null;

create or replace function public.enforce_tracked_service_company_isolation()
returns trigger
language plpgsql
as $$
declare
  customer_company uuid;
  type_company uuid;
  location_company uuid;
begin
  select company_id into customer_company
  from public.customers where id = new.customer_id;

  if customer_company is null then
    raise exception 'customer % not found', new.customer_id;
  end if;

  if new.company_id is distinct from customer_company then
    raise exception 'tracked_services.company_id must match customers.company_id';
  end if;

  if new.service_type_id is not null then
    select company_id into type_company
    from public.service_types where id = new.service_type_id;

    if type_company is null then
      raise exception 'service_type % not found', new.service_type_id;
    end if;

    if new.company_id is distinct from type_company then
      raise exception 'tracked_services.company_id must match service_types.company_id';
    end if;
  end if;

  if new.location_id is not null then
    select company_id into location_company
    from public.locations where id = new.location_id;

    if location_company is null then
      raise exception 'location % not found', new.location_id;
    end if;

    if new.company_id is distinct from location_company then
      raise exception 'tracked_services.company_id must match locations.company_id';
    end if;
  end if;

  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Seed helper + onboarding: default location on company create
-- ---------------------------------------------------------------------------
create or replace function public.seed_default_location(p_company_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  existing_id uuid;
  new_id uuid;
  v_address text;
  v_city text;
begin
  if p_company_id is null then
    raise exception 'company id is required';
  end if;

  select id into existing_id
  from public.locations
  where company_id = p_company_id
  order by is_default desc, created_at
  limit 1;

  if existing_id is not null then
    return existing_id;
  end if;

  select coalesce(address, ''), coalesce(city, '')
  into v_address, v_city
  from public.companies
  where id = p_company_id;

  insert into public.locations (
    company_id, name, address, city, notes, is_default
  )
  values (
    p_company_id,
    'Locație principală',
    coalesce(v_address, ''),
    coalesce(v_city, ''),
    '',
    true
  )
  returning id into new_id;

  return new_id;
end;
$$;

revoke all on function public.seed_default_location(uuid) from public;

create or replace function public.create_company_and_admin_profile(
  p_user_id uuid,
  p_full_name text,
  p_company_name text
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  new_company_id uuid;
  existing_company_id uuid;
  clean_full_name text := trim(coalesce(p_full_name, ''));
  clean_company_name text := trim(coalesce(p_company_name, ''));
begin
  if p_user_id is null then
    raise exception 'user id is required';
  end if;

  select company_id into existing_company_id
  from public.profiles
  where id = p_user_id;

  if existing_company_id is not null then
    perform public.seed_default_location(existing_company_id);
    return existing_company_id;
  end if;

  if clean_company_name = '' then
    raise exception 'company name is required';
  end if;

  if clean_full_name = '' then
    raise exception 'full name is required';
  end if;

  insert into public.companies (name, is_provider, is_beneficiary)
  values (clean_company_name, true, false)
  returning id into new_company_id;

  insert into public.profiles (id, company_id, full_name, role)
  values (p_user_id, new_company_id, clean_full_name, 'admin');

  perform public.seed_default_service_types(new_company_id);
  perform public.seed_default_location(new_company_id);

  return new_company_id;
end;
$$;
