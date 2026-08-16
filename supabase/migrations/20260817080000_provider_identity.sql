-- M4 Provider Identity
-- Additive. Company remains platform identity; profile is 1:1 extension.
-- ServiceType (company catalog) may be linked from provider_services — not a
-- global marketplace taxonomy (that stays for later milestones).
-- Profiles stay private (own-company RLS). Public discovery deferred to M7.

-- ---------------------------------------------------------------------------
-- provider_profiles (1:1 with companies)
-- ---------------------------------------------------------------------------
create table if not exists public.provider_profiles (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null unique
    references public.companies (id) on delete cascade,
  display_name text not null default '',
  description text not null default '',
  phone text not null default '',
  email text not null default '',
  website text not null default '',
  coverage_summary text not null default '',
  is_published boolean not null default false,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index if not exists provider_profiles_company_id_idx
  on public.provider_profiles (company_id);

create index if not exists provider_profiles_is_published_idx
  on public.provider_profiles (is_published)
  where is_published;

drop trigger if exists provider_profiles_set_updated_at on public.provider_profiles;
create trigger provider_profiles_set_updated_at
before update on public.provider_profiles
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- provider_services (offerings; optional link to company ServiceType)
-- ---------------------------------------------------------------------------
create table if not exists public.provider_services (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null
    references public.companies (id) on delete cascade,
  provider_profile_id uuid not null
    references public.provider_profiles (id) on delete cascade,
  service_type_id uuid null
    references public.service_types (id) on delete set null,
  title text not null,
  description text not null default '',
  active boolean not null default true,
  pricing_mode text not null default 'quote'
    check (pricing_mode in ('fixed', 'from', 'quote')),
  price_amount numeric(12, 2) null
    check (price_amount is null or price_amount >= 0),
  currency text not null default 'RON',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint provider_services_title_not_blank
    check (length(trim(title)) > 0),
  constraint provider_services_price_required_for_priced_modes
    check (
      pricing_mode = 'quote'
      or price_amount is not null
    )
);

create index if not exists provider_services_company_id_idx
  on public.provider_services (company_id);

create index if not exists provider_services_profile_id_idx
  on public.provider_services (provider_profile_id);

create index if not exists provider_services_service_type_id_idx
  on public.provider_services (service_type_id);

create unique index if not exists provider_services_profile_service_type_uidx
  on public.provider_services (provider_profile_id, service_type_id)
  where service_type_id is not null;

drop trigger if exists provider_services_set_updated_at on public.provider_services;
create trigger provider_services_set_updated_at
before update on public.provider_services
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- provider_coverage (simple city/county rows; no geospatial)
-- ---------------------------------------------------------------------------
create table if not exists public.provider_coverage (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null
    references public.companies (id) on delete cascade,
  provider_profile_id uuid not null
    references public.provider_profiles (id) on delete cascade,
  city text not null default '',
  county text not null default '',
  notes text not null default '',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint provider_coverage_area_not_blank
    check (length(trim(city)) > 0 or length(trim(county)) > 0)
);

create index if not exists provider_coverage_company_id_idx
  on public.provider_coverage (company_id);

create index if not exists provider_coverage_profile_id_idx
  on public.provider_coverage (provider_profile_id);

drop trigger if exists provider_coverage_set_updated_at on public.provider_coverage;
create trigger provider_coverage_set_updated_at
before update on public.provider_coverage
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Isolation triggers
-- ---------------------------------------------------------------------------
create or replace function public.enforce_provider_profile_company_immutable()
returns trigger
language plpgsql
as $$
begin
  if tg_op = 'UPDATE' and new.company_id is distinct from old.company_id then
    raise exception 'provider_profiles.company_id cannot be changed';
  end if;
  return new;
end;
$$;

drop trigger if exists provider_profiles_company_immutable on public.provider_profiles;
create trigger provider_profiles_company_immutable
before update on public.provider_profiles
for each row execute function public.enforce_provider_profile_company_immutable();

create or replace function public.enforce_provider_service_isolation()
returns trigger
language plpgsql
as $$
declare
  profile_company uuid;
  type_company uuid;
begin
  select company_id into profile_company
  from public.provider_profiles where id = new.provider_profile_id;

  if profile_company is null then
    raise exception 'provider_profile % not found', new.provider_profile_id;
  end if;
  if new.company_id is distinct from profile_company then
    raise exception 'provider_services.company_id must match provider_profiles.company_id';
  end if;

  if new.service_type_id is not null then
    select company_id into type_company
    from public.service_types where id = new.service_type_id;

    if type_company is null then
      raise exception 'service_type % not found', new.service_type_id;
    end if;
    if new.company_id is distinct from type_company then
      raise exception 'provider_services.company_id must match service_types.company_id';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists provider_services_isolation on public.provider_services;
create trigger provider_services_isolation
before insert or update on public.provider_services
for each row execute function public.enforce_provider_service_isolation();

create or replace function public.enforce_provider_coverage_isolation()
returns trigger
language plpgsql
as $$
declare
  profile_company uuid;
begin
  select company_id into profile_company
  from public.provider_profiles where id = new.provider_profile_id;

  if profile_company is null then
    raise exception 'provider_profile % not found', new.provider_profile_id;
  end if;
  if new.company_id is distinct from profile_company then
    raise exception 'provider_coverage.company_id must match provider_profiles.company_id';
  end if;
  return new;
end;
$$;

drop trigger if exists provider_coverage_isolation on public.provider_coverage;
create trigger provider_coverage_isolation
before insert or update on public.provider_coverage
for each row execute function public.enforce_provider_coverage_isolation();

-- Block publish when catalog is empty / company is not a provider.
create or replace function public.enforce_provider_profile_publish_ready()
returns trigger
language plpgsql
as $$
declare
  company_is_provider boolean;
  company_name text;
  active_services integer;
  usable_name text;
begin
  if new.is_published is not true then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.is_published is true and new.is_published is true then
    -- Already published; allow other field edits. Re-check still if unpublishing→publishing.
    null;
  end if;

  select c.is_provider, c.name into company_is_provider, company_name
  from public.companies c where c.id = new.company_id;

  if coalesce(company_is_provider, false) is not true then
    raise exception 'Only provider companies can publish a provider profile';
  end if;

  usable_name := nullif(trim(new.display_name), '');
  if usable_name is null then
    usable_name := nullif(trim(company_name), '');
  end if;
  if usable_name is null then
    raise exception 'Cannot publish: provider needs a display name or company name';
  end if;

  select count(*)::integer into active_services
  from public.provider_services ps
  where ps.provider_profile_id = new.id
    and ps.active = true;

  if coalesce(active_services, 0) < 1 then
    raise exception 'Cannot publish: add at least one active offered service';
  end if;

  return new;
end;
$$;

drop trigger if exists provider_profiles_publish_ready on public.provider_profiles;
create trigger provider_profiles_publish_ready
before insert or update on public.provider_profiles
for each row execute function public.enforce_provider_profile_publish_ready();

-- ---------------------------------------------------------------------------
-- RLS — private to owning company (no public marketplace read in M4)
-- ---------------------------------------------------------------------------
alter table public.provider_profiles enable row level security;
alter table public.provider_services enable row level security;
alter table public.provider_coverage enable row level security;

drop policy if exists provider_profiles_select_own_company on public.provider_profiles;
create policy provider_profiles_select_own_company
  on public.provider_profiles for select to authenticated
  using (company_id = public.get_my_company_id());

drop policy if exists provider_profiles_insert_own_company on public.provider_profiles;
create policy provider_profiles_insert_own_company
  on public.provider_profiles for insert to authenticated
  with check (company_id = public.get_my_company_id());

drop policy if exists provider_profiles_update_own_company on public.provider_profiles;
create policy provider_profiles_update_own_company
  on public.provider_profiles for update to authenticated
  using (company_id = public.get_my_company_id())
  with check (company_id = public.get_my_company_id());

drop policy if exists provider_profiles_delete_own_company on public.provider_profiles;
create policy provider_profiles_delete_own_company
  on public.provider_profiles for delete to authenticated
  using (company_id = public.get_my_company_id());

drop policy if exists provider_services_select_own_company on public.provider_services;
create policy provider_services_select_own_company
  on public.provider_services for select to authenticated
  using (company_id = public.get_my_company_id());

drop policy if exists provider_services_insert_own_company on public.provider_services;
create policy provider_services_insert_own_company
  on public.provider_services for insert to authenticated
  with check (company_id = public.get_my_company_id());

drop policy if exists provider_services_update_own_company on public.provider_services;
create policy provider_services_update_own_company
  on public.provider_services for update to authenticated
  using (company_id = public.get_my_company_id())
  with check (company_id = public.get_my_company_id());

drop policy if exists provider_services_delete_own_company on public.provider_services;
create policy provider_services_delete_own_company
  on public.provider_services for delete to authenticated
  using (company_id = public.get_my_company_id());

drop policy if exists provider_coverage_select_own_company on public.provider_coverage;
create policy provider_coverage_select_own_company
  on public.provider_coverage for select to authenticated
  using (company_id = public.get_my_company_id());

drop policy if exists provider_coverage_insert_own_company on public.provider_coverage;
create policy provider_coverage_insert_own_company
  on public.provider_coverage for insert to authenticated
  with check (company_id = public.get_my_company_id());

drop policy if exists provider_coverage_update_own_company on public.provider_coverage;
create policy provider_coverage_update_own_company
  on public.provider_coverage for update to authenticated
  using (company_id = public.get_my_company_id())
  with check (company_id = public.get_my_company_id());

drop policy if exists provider_coverage_delete_own_company on public.provider_coverage;
create policy provider_coverage_delete_own_company
  on public.provider_coverage for delete to authenticated
  using (company_id = public.get_my_company_id());

-- ---------------------------------------------------------------------------
-- Ensure profile on demand (own company only for authenticated)
-- ---------------------------------------------------------------------------
create or replace function public.ensure_provider_profile(
  p_company_id uuid
)
returns public.provider_profiles
language plpgsql
security definer
set search_path = public
as $$
declare
  row public.provider_profiles;
  company_is_provider boolean;
begin
  select is_provider into company_is_provider
  from public.companies where id = p_company_id;

  if company_is_provider is null then
    raise exception 'company % not found', p_company_id;
  end if;
  if company_is_provider is not true then
    raise exception 'company % is not a provider', p_company_id;
  end if;

  select * into row
  from public.provider_profiles
  where company_id = p_company_id
  limit 1;

  if found then
    return row;
  end if;

  insert into public.provider_profiles (company_id)
  values (p_company_id)
  on conflict (company_id) do nothing;

  select * into row
  from public.provider_profiles
  where company_id = p_company_id
  limit 1;

  return row;
end;
$$;

revoke all on function public.ensure_provider_profile(uuid) from public;
grant execute on function public.ensure_provider_profile(uuid)
  to service_role;

create or replace function public.ensure_my_provider_profile()
returns public.provider_profiles
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;
  return public.ensure_provider_profile(cid);
end;
$$;

revoke all on function public.ensure_my_provider_profile() from public;
grant execute on function public.ensure_my_provider_profile() to authenticated;
