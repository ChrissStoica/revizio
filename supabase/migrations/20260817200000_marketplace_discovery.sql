-- M7 Marketplace discovery
-- Explicit published-provider search for beneficiaries.
-- Does NOT weaken private own-company RLS on provider_* tables.
-- Discovery is via SECURITY DEFINER RPCs that return only marketplace-safe fields.
--
-- ADR: tenant-local service_type_id is NEVER compared across companies.
-- Matching uses normalized offering title / description text.
-- Coverage: when city filter is set, match coverage city/county, coverage_summary,
-- or company city. Providers with no matching geo signal are excluded.
-- When city filter is empty, providers without coverage rows are included
-- (coverage unspecified) — documented product choice.

-- ---------------------------------------------------------------------------
-- Text normalize for RO-ish search (diacritics → ascii, lower)
-- ---------------------------------------------------------------------------
create or replace function public.normalize_marketplace_text(p_input text)
returns text
language sql
immutable
as $$
  select lower(
    translate(
      coalesce(p_input, ''),
      'ăâîșțĂÂÎȘȚáàäéèëíìóòöúùüÿçÁÀÄÉÈËÍÌÓÒÖÚÙÜŸÇ',
      'aaistaaaiiaaaeeeiiiooouuuycaaaeeeiiiooouuuyc'
    )
  );
$$;

revoke all on function public.normalize_marketplace_text(text) from public;
grant execute on function public.normalize_marketplace_text(text) to authenticated;

-- Helpful index for published discovery (readiness already partial-indexed in M4)
create index if not exists provider_services_active_company_idx
  on public.provider_services (company_id)
  where active = true;

create index if not exists provider_coverage_city_norm_idx
  on public.provider_coverage (provider_profile_id);

-- ---------------------------------------------------------------------------
-- search_marketplace_providers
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
  coverage_unspecified boolean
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
    r.coverage_unspecified
  from ranked_offerings r
  where r.rn = 1
  order by r.display_name
  limit lim;
end;
$$;

revoke all on function public.search_marketplace_providers(text, text, text, integer)
  from public;
grant execute on function public.search_marketplace_providers(text, text, text, integer)
  to authenticated;

-- ---------------------------------------------------------------------------
-- get_marketplace_provider_detail — published only, safe fields
-- ---------------------------------------------------------------------------
create or replace function public.get_marketplace_provider_detail(
  p_provider_company_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  my_company uuid := public.get_my_company_id();
  result jsonb;
begin
  if my_company is null then
    raise exception 'Not authenticated / missing company';
  end if;
  if p_provider_company_id is null then
    raise exception 'provider company id required';
  end if;

  select jsonb_build_object(
    'company_id', c.id,
    'display_name', coalesce(nullif(trim(pp.display_name), ''), c.name),
    'description', coalesce(pp.description, ''),
    'phone', coalesce(pp.phone, ''),
    'email', coalesce(pp.email, ''),
    'website', coalesce(pp.website, ''),
    'coverage_summary', coalesce(pp.coverage_summary, ''),
    'company_city', coalesce(c.city, ''),
    'is_published', pp.is_published,
    'offerings', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', ps.id,
          'title', ps.title,
          'description', coalesce(ps.description, ''),
          'pricing_mode', ps.pricing_mode,
          'price_amount', ps.price_amount,
          'currency', coalesce(ps.currency, 'RON')
        )
        order by ps.title
      )
      from public.provider_services ps
      where ps.provider_profile_id = pp.id
        and ps.active = true
    ), '[]'::jsonb),
    'coverage', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'city', coalesce(pc.city, ''),
          'county', coalesce(pc.county, ''),
          'notes', coalesce(pc.notes, '')
        )
        order by pc.city, pc.county
      )
      from public.provider_coverage pc
      where pc.provider_profile_id = pp.id
    ), '[]'::jsonb)
  )
  into result
  from public.companies c
  inner join public.provider_profiles pp on pp.company_id = c.id
  where c.id = p_provider_company_id
    and c.is_provider = true
    and pp.is_published = true
    and exists (
      select 1 from public.provider_services ps
      where ps.provider_profile_id = pp.id and ps.active = true
    );

  if result is null then
    raise exception 'Published provider not found';
  end if;

  return result;
end;
$$;

revoke all on function public.get_marketplace_provider_detail(uuid) from public;
grant execute on function public.get_marketplace_provider_detail(uuid)
  to authenticated;
