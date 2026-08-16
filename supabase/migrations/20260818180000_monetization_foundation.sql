-- M10 Monetization foundation
-- Plans + company subscriptions + entitlements JSON.
-- Billing provider abstracted (manual until live checkout chosen).
-- Existing companies grandfathered on `legacy` (full access).
-- New companies without a row get `free` via ensure_my_company_subscription.
-- Proof gates: marketplace + contracts (+ soft location/service limits for free).
-- No live Stripe/LemonSqueezy checkout. No invoices/tax.

-- ---------------------------------------------------------------------------
-- billing_plans
-- ---------------------------------------------------------------------------
create table if not exists public.billing_plans (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null,
  description text not null default '',
  is_public boolean not null default true,
  sort_order integer not null default 0,
  entitlements jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

drop trigger if exists billing_plans_set_updated_at on public.billing_plans;
create trigger billing_plans_set_updated_at
before update on public.billing_plans
for each row execute function public.set_updated_at();

alter table public.billing_plans enable row level security;

drop policy if exists billing_plans_select_authenticated on public.billing_plans;
create policy billing_plans_select_authenticated
  on public.billing_plans for select to authenticated
  using (true);

-- no insert/update/delete for authenticated

-- ---------------------------------------------------------------------------
-- company_subscriptions (one current row per company)
-- ---------------------------------------------------------------------------
create table if not exists public.company_subscriptions (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null unique
    references public.companies (id) on delete cascade,
  plan_id uuid not null
    references public.billing_plans (id),
  status text not null default 'active'
    check (status in ('trial', 'active', 'past_due', 'cancelled', 'expired')),
  billing_provider text not null default 'manual'
    check (billing_provider in ('manual', 'stripe', 'lemonsqueezy', 'paddle', 'other')),
  trial_ends_at timestamptz null,
  current_period_start timestamptz null,
  current_period_end timestamptz null,
  cancel_at_period_end boolean not null default false,
  external_customer_id text null,
  external_subscription_id text null,
  notes text not null default '',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index if not exists company_subscriptions_plan_idx
  on public.company_subscriptions (plan_id);

create index if not exists company_subscriptions_status_idx
  on public.company_subscriptions (status);

drop trigger if exists company_subscriptions_set_updated_at
  on public.company_subscriptions;
create trigger company_subscriptions_set_updated_at
before update on public.company_subscriptions
for each row execute function public.set_updated_at();

alter table public.company_subscriptions enable row level security;

drop policy if exists company_subscriptions_select_own
  on public.company_subscriptions;
create policy company_subscriptions_select_own
  on public.company_subscriptions for select to authenticated
  using (company_id = public.get_my_company_id());

-- no client writes

-- ---------------------------------------------------------------------------
-- Seed plans
-- ---------------------------------------------------------------------------
insert into public.billing_plans (code, name, description, is_public, sort_order, entitlements)
values
  (
    'legacy',
    'Legacy V2',
    'Grandfathered full access for companies existing at M10 launch.',
    false,
    0,
    '{
      "can_use_marketplace": true,
      "can_use_contracts": true,
      "can_use_provider_profile": true,
      "max_locations": -1,
      "max_tracked_services": -1,
      "max_users": -1
    }'::jsonb
  ),
  (
    'free',
    'Free',
    'Core tracking included. Marketplace & contracts require upgrade.',
    true,
    10,
    '{
      "can_use_marketplace": false,
      "can_use_contracts": false,
      "can_use_provider_profile": true,
      "max_locations": 5,
      "max_tracked_services": 50,
      "max_users": 3
    }'::jsonb
  ),
  (
    'starter',
    'Starter',
    'For small firms starting provider/beneficiary workflows.',
    true,
    20,
    '{
      "can_use_marketplace": true,
      "can_use_contracts": true,
      "can_use_provider_profile": true,
      "max_locations": 15,
      "max_tracked_services": 200,
      "max_users": 5
    }'::jsonb
  ),
  (
    'pro',
    'Pro',
    'Full V2 workflows for growing providers and beneficiaries.',
    true,
    30,
    '{
      "can_use_marketplace": true,
      "can_use_contracts": true,
      "can_use_provider_profile": true,
      "max_locations": 50,
      "max_tracked_services": 1000,
      "max_users": 15
    }'::jsonb
  ),
  (
    'business',
    'Business',
    'Higher limits for multi-site operations.',
    true,
    40,
    '{
      "can_use_marketplace": true,
      "can_use_contracts": true,
      "can_use_provider_profile": true,
      "max_locations": -1,
      "max_tracked_services": -1,
      "max_users": -1
    }'::jsonb
  )
on conflict (code) do nothing;

-- Grandfather all existing companies onto legacy/active/manual
insert into public.company_subscriptions (
  company_id,
  plan_id,
  status,
  billing_provider,
  current_period_start,
  notes
)
select
  c.id,
  p.id,
  'active',
  'manual',
  timezone('utc', now()),
  'M10 grandfathered legacy plan'
from public.companies c
cross join public.billing_plans p
where p.code = 'legacy'
  and not exists (
    select 1 from public.company_subscriptions s where s.company_id = c.id
  );

-- ---------------------------------------------------------------------------
-- Entitlement helpers
-- ---------------------------------------------------------------------------
create or replace function public.get_company_entitlements(p_company_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  ents jsonb;
begin
  select bp.entitlements into ents
  from public.company_subscriptions cs
  inner join public.billing_plans bp on bp.id = cs.plan_id
  where cs.company_id = p_company_id
    and cs.status in ('trial', 'active');

  if ents is null then
    -- Safe fallback: free-like restrictions if no active sub
    select entitlements into ents
    from public.billing_plans where code = 'free';
  end if;

  return coalesce(ents, '{}'::jsonb);
end;
$$;

revoke all on function public.get_company_entitlements(uuid) from public;
grant execute on function public.get_company_entitlements(uuid) to authenticated;

create or replace function public.company_has_entitlement(
  p_company_id uuid,
  p_key text
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((public.get_company_entitlements(p_company_id) ->> p_key)::boolean, false);
$$;

revoke all on function public.company_has_entitlement(uuid, text) from public;
grant execute on function public.company_has_entitlement(uuid, text) to authenticated;

create or replace function public.company_entitlement_limit(
  p_company_id uuid,
  p_key text
)
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((public.get_company_entitlements(p_company_id) ->> p_key)::integer, 0);
$$;

revoke all on function public.company_entitlement_limit(uuid, text) from public;
grant execute on function public.company_entitlement_limit(uuid, text) to authenticated;

-- ---------------------------------------------------------------------------
-- ensure_my_company_subscription — free for new; no-op if exists
-- ---------------------------------------------------------------------------
create or replace function public.ensure_my_company_subscription()
returns public.company_subscriptions
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  row public.company_subscriptions;
  free_id uuid;
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;

  select * into row from public.company_subscriptions where company_id = cid;
  if found then
    return row;
  end if;

  select id into free_id from public.billing_plans where code = 'free';
  if free_id is null then
    raise exception 'free plan missing';
  end if;

  insert into public.company_subscriptions (
    company_id, plan_id, status, billing_provider, current_period_start, notes
  ) values (
    cid, free_id, 'active', 'manual', timezone('utc', now()), 'auto-provisioned free plan'
  )
  returning * into row;

  return row;
end;
$$;

revoke all on function public.ensure_my_company_subscription() from public;
grant execute on function public.ensure_my_company_subscription() to authenticated;

-- ---------------------------------------------------------------------------
-- admin_set_company_plan — service_role only
-- ---------------------------------------------------------------------------
create or replace function public.admin_set_company_plan(
  p_company_id uuid,
  p_plan_code text,
  p_status text default 'active',
  p_notes text default ''
)
returns public.company_subscriptions
language plpgsql
security definer
set search_path = public
as $$
declare
  plan_uuid uuid;
  row public.company_subscriptions;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'admin_set_company_plan requires service_role';
  end if;
  if p_status not in ('trial', 'active', 'past_due', 'cancelled', 'expired') then
    raise exception 'invalid status';
  end if;

  select id into plan_uuid from public.billing_plans where code = p_plan_code;
  if plan_uuid is null then
    raise exception 'unknown plan code %', p_plan_code;
  end if;

  insert into public.company_subscriptions (
    company_id, plan_id, status, billing_provider, current_period_start, notes
  ) values (
    p_company_id,
    plan_uuid,
    p_status,
    'manual',
    timezone('utc', now()),
    coalesce(p_notes, '')
  )
  on conflict (company_id) do update
  set
    plan_id = excluded.plan_id,
    status = excluded.status,
    billing_provider = 'manual',
    notes = excluded.notes,
    updated_at = timezone('utc', now()),
    external_customer_id = null,
    external_subscription_id = null
  returning * into row;

  return row;
end;
$$;

revoke all on function public.admin_set_company_plan(uuid, text, text, text) from public;
-- intentionally not granted to authenticated

-- ---------------------------------------------------------------------------
-- Usage helpers
-- ---------------------------------------------------------------------------
create or replace function public.get_my_usage_counts()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;
  return jsonb_build_object(
    'locations', (select count(*)::int from public.locations where company_id = cid),
    'tracked_services', (
      select count(*)::int from public.tracked_services where company_id = cid
    ),
    'users', (select count(*)::int from public.profiles where company_id = cid)
  );
end;
$$;

revoke all on function public.get_my_usage_counts() from public;
grant execute on function public.get_my_usage_counts() to authenticated;

-- ---------------------------------------------------------------------------
-- Soft limit enforcement on locations / tracked_services
-- ---------------------------------------------------------------------------
create or replace function public.enforce_company_usage_limits()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  lim integer;
  used integer;
  key text;
begin
  if tg_table_name = 'locations' then
    key := 'max_locations';
    lim := public.company_entitlement_limit(new.company_id, key);
    if lim >= 0 then
      select count(*) into used from public.locations where company_id = new.company_id;
      if tg_op = 'INSERT' and used >= lim then
        raise exception 'Plan limit reached for locations (%). Upgrade required.', lim;
      end if;
    end if;
  elsif tg_table_name = 'tracked_services' then
    key := 'max_tracked_services';
    lim := public.company_entitlement_limit(new.company_id, key);
    if lim >= 0 then
      select count(*) into used from public.tracked_services where company_id = new.company_id;
      if tg_op = 'INSERT' and used >= lim then
        raise exception 'Plan limit reached for tracked services (%). Upgrade required.', lim;
      end if;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists locations_enforce_usage_limits on public.locations;
create trigger locations_enforce_usage_limits
before insert on public.locations
for each row execute function public.enforce_company_usage_limits();

drop trigger if exists tracked_services_enforce_usage_limits
  on public.tracked_services;
create trigger tracked_services_enforce_usage_limits
before insert on public.tracked_services
for each row execute function public.enforce_company_usage_limits();

-- ---------------------------------------------------------------------------
-- Gate marketplace search + contract create (recreate with entitlement checks)
-- ---------------------------------------------------------------------------
create or replace function public.search_marketplace_providers(
  p_service_query text default null,
  p_city text default null,
  p_provider_name text default null,
  p_limit integer default 20
)
returns table (
  company_id uuid,
  display_name text,
  description text,
  coverage_summary text,
  company_city text,
  matched_offering_id uuid,
  matched_offering_title text,
  matched_offering_description text,
  matched_pricing_mode text,
  matched_price_amount numeric,
  matched_currency text,
  coverage_labels text,
  coverage_unspecified boolean,
  review_count bigint,
  average_rating numeric
)
language plpgsql
security definer
set search_path = public
as $$
declare
  my_company uuid := public.get_my_company_id();
  svc text := public.normalize_marketplace_text(trim(coalesce(p_service_query, '')));
  city_q text := public.normalize_marketplace_text(trim(coalesce(p_city, '')));
  name_q text := public.normalize_marketplace_text(trim(coalesce(p_provider_name, '')));
  lim integer := least(greatest(coalesce(p_limit, 20), 1), 40);
begin
  if my_company is null then
    raise exception 'Not authenticated / missing company';
  end if;
  if not public.company_has_entitlement(my_company, 'can_use_marketplace') then
    raise exception 'Marketplace requires a plan upgrade';
  end if;

  return query
  with eligible as (
    select
      c.id as company_id,
      coalesce(nullif(trim(pp.display_name), ''), c.name) as display_name,
      coalesce(pp.description, '') as description,
      coalesce(pp.coverage_summary, '') as coverage_summary,
      coalesce(c.city, '') as company_city,
      pp.id as profile_id,
      (
        not exists (
          select 1 from public.provider_coverage pc0
          where pc0.provider_profile_id = pp.id
        )
        and nullif(trim(coalesce(pp.coverage_summary, '')), '') is null
        and nullif(trim(coalesce(c.city, '')), '') is null
      ) as coverage_unspecified
    from public.companies c
    inner join public.provider_profiles pp on pp.company_id = c.id
    where c.is_provider = true
      and pp.is_published = true
      and c.id <> my_company
      and exists (
        select 1
        from public.provider_services ps
        where ps.provider_profile_id = pp.id
          and ps.active = true
      )
      and (
        name_q = ''
        or public.normalize_marketplace_text(c.name) like '%' || name_q || '%'
        or public.normalize_marketplace_text(pp.display_name) like '%' || name_q || '%'
      )
      and (
        city_q = ''
        or exists (
          select 1
          from public.provider_coverage pc
          where pc.provider_profile_id = pp.id
            and (
              public.normalize_marketplace_text(pc.city) like '%' || city_q || '%'
              or public.normalize_marketplace_text(pc.county) like '%' || city_q || '%'
            )
        )
        or public.normalize_marketplace_text(pp.coverage_summary)
             like '%' || city_q || '%'
        or public.normalize_marketplace_text(c.city) like '%' || city_q || '%'
      )
  ),
  ranked_offerings as (
    select
      e.*,
      ps.id as offering_id,
      ps.title as offering_title,
      coalesce(ps.description, '') as offering_description,
      ps.pricing_mode as offering_pricing_mode,
      ps.price_amount as offering_price_amount,
      coalesce(ps.currency, 'RON') as offering_currency,
      row_number() over (
        partition by e.company_id
        order by
          case
            when svc <> ''
              and public.normalize_marketplace_text(ps.title) like '%' || svc || '%'
              then 0
            when svc <> ''
              and public.normalize_marketplace_text(ps.description) like '%' || svc || '%'
              then 1
            else 2
          end,
          ps.title
      ) as rn
    from eligible e
    inner join public.provider_services ps
      on ps.provider_profile_id = e.profile_id
     and ps.active = true
    where
      svc = ''
      or public.normalize_marketplace_text(ps.title) like '%' || svc || '%'
      or public.normalize_marketplace_text(ps.description) like '%' || svc || '%'
  )
  select
    r.company_id,
    r.display_name,
    r.description,
    r.coverage_summary,
    r.company_city,
    r.offering_id,
    r.offering_title,
    r.offering_description,
    r.offering_pricing_mode,
    r.offering_price_amount,
    r.offering_currency,
    coalesce((
      select string_agg(
        nullif(trim(both ', ' from concat_ws(', ', nullif(trim(pc.city), ''), nullif(trim(pc.county), ''))), ''),
        ' · '
        order by pc.city, pc.county
      )
      from public.provider_coverage pc
      where pc.provider_profile_id = r.profile_id
    ), '') as coverage_labels,
    r.coverage_unspecified,
    coalesce(agg.review_count, 0)::bigint as review_count,
    agg.average_rating
  from ranked_offerings r
  left join lateral (
    select * from public.get_provider_trust_aggregate(r.company_id)
  ) agg on true
  where r.rn = 1
  order by r.display_name
  limit lim;
end;
$$;

create or replace function public.create_service_contract(
  p_provider_company_id uuid,
  p_title text,
  p_start_date date,
  p_end_date date default null,
  p_location_id uuid default null,
  p_beneficiary_service_type_id uuid default null,
  p_tracked_service_id uuid default null,
  p_reference_code text default '',
  p_renewal_mode text default 'none',
  p_renewal_months integer default null,
  p_notes text default '',
  p_activate boolean default false
)
returns public.service_contracts
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  uid uuid := auth.uid();
  is_ben boolean;
  row public.service_contracts;
  mode text := coalesce(nullif(trim(p_renewal_mode), ''), 'none');
  initial_status text := case when p_activate then 'active' else 'draft' end;
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;
  if not public.company_has_entitlement(cid, 'can_use_contracts') then
    raise exception 'Contracts require a plan upgrade';
  end if;
  select is_beneficiary into is_ben from public.companies where id = cid;
  if is_ben is not true then
    raise exception 'Only beneficiary companies can create contracts';
  end if;
  if p_provider_company_id = cid then
    raise exception 'Cannot create a contract with your own company';
  end if;
  if p_title is null or trim(p_title) = '' then
    raise exception 'title is required';
  end if;
  if p_start_date is null then
    raise exception 'start_date is required';
  end if;
  if p_end_date is not null and p_end_date < p_start_date then
    raise exception 'end_date must be on or after start_date';
  end if;
  if mode not in ('none', 'manual', 'automatic') then
    raise exception 'invalid renewal_mode';
  end if;
  if mode = 'automatic' and (p_renewal_months is null or p_renewal_months <= 0) then
    raise exception 'automatic renewal requires renewal_months > 0';
  end if;

  insert into public.service_contracts (
    beneficiary_company_id,
    provider_company_id,
    location_id,
    beneficiary_service_type_id,
    tracked_service_id,
    reference_code,
    title,
    start_date,
    end_date,
    renewal_mode,
    renewal_months,
    status,
    notes,
    created_by,
    activated_at
  ) values (
    cid,
    p_provider_company_id,
    p_location_id,
    p_beneficiary_service_type_id,
    p_tracked_service_id,
    coalesce(p_reference_code, ''),
    trim(p_title),
    p_start_date,
    p_end_date,
    mode,
    case when mode = 'automatic' then p_renewal_months else null end,
    initial_status,
    coalesce(p_notes, ''),
    uid,
    case when p_activate then timezone('utc', now()) else null end
  )
  returning * into row;

  return row;
exception
  when unique_violation then
    raise exception 'An active or draft contract already exists for this scope';
end;
$$;
