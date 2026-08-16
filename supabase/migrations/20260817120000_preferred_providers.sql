-- M5 Preferred Providers
-- Additive bi-company relationship. No marketplace, no service requests.
--
-- ADR (ServiceType): beneficiary_service_type_id is the BENEFICIARY company's
-- tenant-local service_types row. Provider catalog IDs are never compared.
-- Provider eligibility is company.is_provider + existing provider_profiles row.
-- is_published is NOT required (readiness ≠ marketplace visibility).

-- ---------------------------------------------------------------------------
-- preferred_providers
-- ---------------------------------------------------------------------------
create table if not exists public.preferred_providers (
  id uuid primary key default gen_random_uuid(),
  beneficiary_company_id uuid not null
    references public.companies (id) on delete cascade,
  provider_company_id uuid not null
    references public.companies (id) on delete cascade,
  beneficiary_service_type_id uuid not null
    references public.service_types (id) on delete cascade,
  location_id uuid null
    references public.locations (id) on delete cascade,
  active boolean not null default true,
  notes text not null default '',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint preferred_providers_no_self
    check (beneficiary_company_id <> provider_company_id),
  constraint preferred_providers_scope_unique
    unique nulls not distinct (
      beneficiary_company_id,
      beneficiary_service_type_id,
      location_id
    )
);

create index if not exists preferred_providers_beneficiary_idx
  on public.preferred_providers (beneficiary_company_id);

create index if not exists preferred_providers_provider_idx
  on public.preferred_providers (provider_company_id);

create index if not exists preferred_providers_beneficiary_type_idx
  on public.preferred_providers (beneficiary_company_id, beneficiary_service_type_id);

create index if not exists preferred_providers_location_idx
  on public.preferred_providers (location_id);

drop trigger if exists preferred_providers_set_updated_at on public.preferred_providers;
create trigger preferred_providers_set_updated_at
before update on public.preferred_providers
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Isolation / eligibility
-- ---------------------------------------------------------------------------
create or replace function public.enforce_preferred_provider_rules()
returns trigger
language plpgsql
as $$
declare
  type_company uuid;
  location_company uuid;
  provider_is_provider boolean;
  provider_has_profile boolean;
begin
  if new.beneficiary_company_id = new.provider_company_id then
    raise exception 'A company cannot set itself as preferred provider';
  end if;

  select company_id into type_company
  from public.service_types
  where id = new.beneficiary_service_type_id;

  if type_company is null then
    raise exception 'service_type % not found', new.beneficiary_service_type_id;
  end if;
  if type_company is distinct from new.beneficiary_company_id then
    raise exception 'beneficiary_service_type_id must belong to beneficiary company';
  end if;

  if new.location_id is not null then
    select company_id into location_company
    from public.locations
    where id = new.location_id;

    if location_company is null then
      raise exception 'location % not found', new.location_id;
    end if;
    if location_company is distinct from new.beneficiary_company_id then
      raise exception 'location_id must belong to beneficiary company';
    end if;
  end if;

  select c.is_provider into provider_is_provider
  from public.companies c
  where c.id = new.provider_company_id;

  if provider_is_provider is null then
    raise exception 'provider company % not found', new.provider_company_id;
  end if;
  if provider_is_provider is not true then
    raise exception 'selected company is not a provider';
  end if;

  select exists(
    select 1 from public.provider_profiles p
    where p.company_id = new.provider_company_id
  ) into provider_has_profile;

  if not provider_has_profile then
    raise exception 'selected provider has no provider profile';
  end if;

  return new;
end;
$$;

drop trigger if exists preferred_providers_rules on public.preferred_providers;
create trigger preferred_providers_rules
before insert or update on public.preferred_providers
for each row execute function public.enforce_preferred_provider_rules();

-- ---------------------------------------------------------------------------
-- RLS — bi-company read; beneficiary-only write
-- ---------------------------------------------------------------------------
alter table public.preferred_providers enable row level security;

drop policy if exists preferred_providers_select_parties on public.preferred_providers;
create policy preferred_providers_select_parties
  on public.preferred_providers for select to authenticated
  using (
    beneficiary_company_id = public.get_my_company_id()
    or provider_company_id = public.get_my_company_id()
  );

drop policy if exists preferred_providers_insert_beneficiary on public.preferred_providers;
create policy preferred_providers_insert_beneficiary
  on public.preferred_providers for insert to authenticated
  with check (beneficiary_company_id = public.get_my_company_id());

drop policy if exists preferred_providers_update_beneficiary on public.preferred_providers;
create policy preferred_providers_update_beneficiary
  on public.preferred_providers for update to authenticated
  using (beneficiary_company_id = public.get_my_company_id())
  with check (beneficiary_company_id = public.get_my_company_id());

drop policy if exists preferred_providers_delete_beneficiary on public.preferred_providers;
create policy preferred_providers_delete_beneficiary
  on public.preferred_providers for delete to authenticated
  using (beneficiary_company_id = public.get_my_company_id());

-- ---------------------------------------------------------------------------
-- Controlled provider link search (minimal fields, not marketplace)
-- ---------------------------------------------------------------------------
create or replace function public.search_providers_for_link(
  p_query text,
  p_limit integer default 10
)
returns table (
  company_id uuid,
  display_name text,
  city text,
  coverage_summary text,
  cui text
)
language plpgsql
security definer
set search_path = public
as $$
declare
  q text := trim(coalesce(p_query, ''));
  lim integer := least(greatest(coalesce(p_limit, 10), 1), 25);
  my_company uuid := public.get_my_company_id();
begin
  if my_company is null then
    raise exception 'Not authenticated / missing company';
  end if;

  if length(q) < 2 then
    return;
  end if;

  return query
  select
    c.id as company_id,
    coalesce(nullif(trim(pp.display_name), ''), c.name) as display_name,
    coalesce(c.city, '') as city,
    coalesce(pp.coverage_summary, '') as coverage_summary,
    coalesce(c.cui, '') as cui
  from public.companies c
  inner join public.provider_profiles pp on pp.company_id = c.id
  where c.is_provider = true
    and c.id <> my_company
    and (
      c.name ilike '%' || q || '%'
      or coalesce(pp.display_name, '') ilike '%' || q || '%'
      or coalesce(c.cui, '') ilike '%' || q || '%'
    )
  order by display_name
  limit lim;
end;
$$;

revoke all on function public.search_providers_for_link(text, integer) from public;
grant execute on function public.search_providers_for_link(text, integer)
  to authenticated;

-- Minimal summaries for provider companies linked to the caller (or searched).
-- Only returns companies that appear in preferred_providers involving the caller,
-- OR that are eligible providers (same surface as search) when IDs are requested
-- by a beneficiary who already holds/creates a relationship.
create or replace function public.get_provider_link_summaries(
  p_company_ids uuid[]
)
returns table (
  company_id uuid,
  display_name text,
  city text,
  coverage_summary text,
  cui text
)
language plpgsql
security definer
set search_path = public
as $$
declare
  my_company uuid := public.get_my_company_id();
begin
  if my_company is null then
    raise exception 'Not authenticated / missing company';
  end if;

  if p_company_ids is null or cardinality(p_company_ids) = 0 then
    return;
  end if;

  return query
  select
    c.id as company_id,
    coalesce(nullif(trim(pp.display_name), ''), c.name) as display_name,
    coalesce(c.city, '') as city,
    coalesce(pp.coverage_summary, '') as coverage_summary,
    coalesce(c.cui, '') as cui
  from public.companies c
  inner join public.provider_profiles pp on pp.company_id = c.id
  where c.id = any(p_company_ids)
    and c.is_provider = true
    and exists (
      select 1
      from public.preferred_providers pref
      where (
        (pref.beneficiary_company_id = my_company
          and pref.provider_company_id = c.id)
        or (pref.provider_company_id = my_company
          and pref.beneficiary_company_id = c.id)
      )
    );
end;
$$;

revoke all on function public.get_provider_link_summaries(uuid[]) from public;
grant execute on function public.get_provider_link_summaries(uuid[])
  to authenticated;
