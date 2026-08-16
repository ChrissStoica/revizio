-- M8 Provider Trust
-- Evidence-based reviews after completed ServiceRequest only.
-- One review per request. Provider cannot write/edit reviews.
-- Verification foundation: verification_status on provider_profiles;
-- only service_role / superuser can set verified|rejected (no fake badge).
-- Marketplace aggregates via recreate of M7 discovery RPCs (additive columns).
-- No review ranking. No fake ratings.

-- ---------------------------------------------------------------------------
-- provider_profiles.verification_status (foundation; no self-verify)
-- ---------------------------------------------------------------------------
alter table public.provider_profiles
  add column if not exists verification_status text not null default 'unverified'
    check (verification_status in ('unverified', 'pending', 'verified', 'rejected'));

create or replace function public.enforce_provider_verification_authority()
returns trigger
language plpgsql
as $$
declare
  jwt_role text := coalesce(auth.role(), '');
begin
  if tg_op = 'INSERT' then
    if new.verification_status is distinct from 'unverified'
       and jwt_role is distinct from 'service_role' then
      new.verification_status := 'unverified';
    end if;
    return new;
  end if;

  if new.verification_status is not distinct from old.verification_status then
    return new;
  end if;

  -- service_role / bypass may set any status
  if jwt_role = 'service_role' then
    return new;
  end if;

  -- Provider may request review: unverified → pending only
  if old.verification_status = 'unverified'
     and new.verification_status = 'pending'
     and new.company_id = public.get_my_company_id() then
    return new;
  end if;

  -- Provider may withdraw pending → unverified
  if old.verification_status = 'pending'
     and new.verification_status = 'unverified'
     and new.company_id = public.get_my_company_id() then
    return new;
  end if;

  raise exception
    'Only Revizio admin (service_role) can set verification_status to %',
    new.verification_status;
end;
$$;

drop trigger if exists provider_profiles_verification_authority
  on public.provider_profiles;
create trigger provider_profiles_verification_authority
before insert or update on public.provider_profiles
for each row execute function public.enforce_provider_verification_authority();

-- ---------------------------------------------------------------------------
-- provider_certifications (self-declared claims; not verification badges)
-- ---------------------------------------------------------------------------
create table if not exists public.provider_certifications (
  id uuid primary key default gen_random_uuid(),
  provider_company_id uuid not null
    references public.companies (id) on delete cascade,
  title text not null,
  issuer text not null default '',
  identifier text not null default '',
  issued_on date null,
  expires_on date null,
  status text not null default 'claimed'
    check (status in ('claimed', 'expired')),
  notes text not null default '',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint provider_certifications_title_len
    check (char_length(trim(title)) between 1 and 200)
);

create index if not exists provider_certifications_company_idx
  on public.provider_certifications (provider_company_id);

drop trigger if exists provider_certifications_set_updated_at
  on public.provider_certifications;
create trigger provider_certifications_set_updated_at
before update on public.provider_certifications
for each row execute function public.set_updated_at();

alter table public.provider_certifications enable row level security;

drop policy if exists provider_certifications_select_own
  on public.provider_certifications;
create policy provider_certifications_select_own
  on public.provider_certifications for select to authenticated
  using (provider_company_id = public.get_my_company_id());

drop policy if exists provider_certifications_insert_own
  on public.provider_certifications;
create policy provider_certifications_insert_own
  on public.provider_certifications for insert to authenticated
  with check (
    provider_company_id = public.get_my_company_id()
    and status = 'claimed'
  );

drop policy if exists provider_certifications_update_own
  on public.provider_certifications;
create policy provider_certifications_update_own
  on public.provider_certifications for update to authenticated
  using (provider_company_id = public.get_my_company_id())
  with check (
    provider_company_id = public.get_my_company_id()
    and status in ('claimed', 'expired')
  );

drop policy if exists provider_certifications_delete_own
  on public.provider_certifications;
create policy provider_certifications_delete_own
  on public.provider_certifications for delete to authenticated
  using (provider_company_id = public.get_my_company_id());

-- ---------------------------------------------------------------------------
-- provider_reviews
-- ---------------------------------------------------------------------------
create table if not exists public.provider_reviews (
  id uuid primary key default gen_random_uuid(),
  service_request_id uuid not null
    references public.service_requests (id) on delete cascade,
  beneficiary_company_id uuid not null
    references public.companies (id) on delete cascade,
  provider_company_id uuid not null
    references public.companies (id) on delete cascade,
  overall_rating integer not null
    check (overall_rating between 1 and 5),
  comment_text text not null default ''
    check (char_length(comment_text) <= 2000),
  created_by uuid null
    references public.profiles (id) on delete set null,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint provider_reviews_no_self
    check (beneficiary_company_id <> provider_company_id),
  constraint provider_reviews_one_per_request
    unique (service_request_id)
);

create index if not exists provider_reviews_provider_idx
  on public.provider_reviews (provider_company_id);

create index if not exists provider_reviews_beneficiary_idx
  on public.provider_reviews (beneficiary_company_id);

create index if not exists provider_reviews_provider_created_idx
  on public.provider_reviews (provider_company_id, created_at desc);

drop trigger if exists provider_reviews_set_updated_at on public.provider_reviews;
create trigger provider_reviews_set_updated_at
before update on public.provider_reviews
for each row execute function public.set_updated_at();

-- Isolation: parties must match completed request
create or replace function public.enforce_provider_review_isolation()
returns trigger
language plpgsql
as $$
declare
  req record;
begin
  select * into req from public.service_requests where id = new.service_request_id;
  if not found then
    raise exception 'service_request % not found', new.service_request_id;
  end if;
  if req.status is distinct from 'completed' then
    raise exception 'service_request must be completed to review';
  end if;
  if new.beneficiary_company_id is distinct from req.beneficiary_company_id then
    raise exception 'beneficiary_company_id must match request';
  end if;
  if new.provider_company_id is distinct from req.provider_company_id then
    raise exception 'provider_company_id must match request';
  end if;
  if new.beneficiary_company_id = new.provider_company_id then
    raise exception 'self-review is not allowed';
  end if;
  return new;
end;
$$;

drop trigger if exists provider_reviews_isolation on public.provider_reviews;
create trigger provider_reviews_isolation
before insert or update on public.provider_reviews
for each row execute function public.enforce_provider_review_isolation();

alter table public.provider_reviews enable row level security;

-- Parties can read full review rows
drop policy if exists provider_reviews_select_parties on public.provider_reviews;
create policy provider_reviews_select_parties
  on public.provider_reviews for select to authenticated
  using (
    beneficiary_company_id = public.get_my_company_id()
    or provider_company_id = public.get_my_company_id()
  );

-- No direct insert/update/delete — RPCs only

-- ---------------------------------------------------------------------------
-- Aggregate helper (marketplace-safe)
-- ---------------------------------------------------------------------------
create or replace function public.get_provider_trust_aggregate(
  p_provider_company_id uuid
)
returns table (
  provider_company_id uuid,
  review_count bigint,
  average_rating numeric
)
language sql
stable
security definer
set search_path = public
as $$
  select
    p_provider_company_id,
    count(*)::bigint as review_count,
    case
      when count(*) = 0 then null
      else round(avg(overall_rating)::numeric, 2)
    end as average_rating
  from public.provider_reviews
  where provider_company_id = p_provider_company_id;
$$;

revoke all on function public.get_provider_trust_aggregate(uuid) from public;
grant execute on function public.get_provider_trust_aggregate(uuid) to authenticated;

-- Public-safe review list for marketplace (rating + comment only)
create or replace function public.list_provider_reviews_public(
  p_provider_company_id uuid,
  p_limit integer default 20
)
returns table (
  id uuid,
  overall_rating integer,
  comment_text text,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
declare
  lim integer := least(greatest(coalesce(p_limit, 20), 1), 50);
  published boolean;
begin
  select pp.is_published into published
  from public.provider_profiles pp
  where pp.company_id = p_provider_company_id;

  -- Own company may always list; others only if published
  if p_provider_company_id is distinct from public.get_my_company_id() then
    if published is not true then
      raise exception 'Provider reviews are not public';
    end if;
  end if;

  return query
  select r.id, r.overall_rating, r.comment_text, r.created_at
  from public.provider_reviews r
  where r.provider_company_id = p_provider_company_id
  order by r.created_at desc
  limit lim;
end;
$$;

revoke all on function public.list_provider_reviews_public(uuid, integer) from public;
grant execute on function public.list_provider_reviews_public(uuid, integer)
  to authenticated;

-- ---------------------------------------------------------------------------
-- create_provider_review (beneficiary)
-- ---------------------------------------------------------------------------
create or replace function public.create_provider_review(
  p_service_request_id uuid,
  p_overall_rating integer,
  p_comment_text text default ''
)
returns public.provider_reviews
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  uid uuid := auth.uid();
  req public.service_requests;
  row public.provider_reviews;
  comment_clean text := left(trim(coalesce(p_comment_text, '')), 2000);
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;
  if p_overall_rating is null or p_overall_rating < 1 or p_overall_rating > 5 then
    raise exception 'overall_rating must be between 1 and 5';
  end if;

  select * into req from public.service_requests where id = p_service_request_id;
  if not found then
    raise exception 'service_request not found';
  end if;
  if req.beneficiary_company_id is distinct from cid then
    raise exception 'Only the beneficiary can review this request';
  end if;
  if req.status is distinct from 'completed' then
    raise exception 'Request must be completed before review';
  end if;
  if req.provider_company_id = cid then
    raise exception 'self-review is not allowed';
  end if;

  insert into public.provider_reviews (
    service_request_id,
    beneficiary_company_id,
    provider_company_id,
    overall_rating,
    comment_text,
    created_by
  ) values (
    req.id,
    req.beneficiary_company_id,
    req.provider_company_id,
    p_overall_rating,
    comment_clean,
    uid
  )
  returning * into row;

  return row;
exception
  when unique_violation then
    raise exception 'A review already exists for this service request';
end;
$$;

revoke all on function public.create_provider_review(uuid, integer, text) from public;
grant execute on function public.create_provider_review(uuid, integer, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- update_provider_review (beneficiary, own review only; no delete)
-- ---------------------------------------------------------------------------
create or replace function public.update_provider_review(
  p_review_id uuid,
  p_overall_rating integer,
  p_comment_text text default ''
)
returns public.provider_reviews
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  row public.provider_reviews;
  comment_clean text := left(trim(coalesce(p_comment_text, '')), 2000);
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;
  if p_overall_rating is null or p_overall_rating < 1 or p_overall_rating > 5 then
    raise exception 'overall_rating must be between 1 and 5';
  end if;

  select * into row from public.provider_reviews where id = p_review_id for update;
  if not found then
    raise exception 'review not found';
  end if;
  if row.beneficiary_company_id is distinct from cid then
    raise exception 'Only the beneficiary can update this review';
  end if;

  update public.provider_reviews
  set
    overall_rating = p_overall_rating,
    comment_text = comment_clean,
    updated_at = timezone('utc', now())
  where id = p_review_id
  returning * into row;

  return row;
end;
$$;

revoke all on function public.update_provider_review(uuid, integer, text) from public;
grant execute on function public.update_provider_review(uuid, integer, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- Recreate marketplace RPCs with trust aggregates (return type change)
-- ---------------------------------------------------------------------------
drop function if exists public.search_marketplace_providers(text, text, text, integer);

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

revoke all on function public.search_marketplace_providers(text, text, text, integer)
  from public;
grant execute on function public.search_marketplace_providers(text, text, text, integer)
  to authenticated;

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
  agg record;
begin
  if my_company is null then
    raise exception 'Not authenticated / missing company';
  end if;
  if p_provider_company_id is null then
    raise exception 'provider company id required';
  end if;

  select * into agg from public.get_provider_trust_aggregate(p_provider_company_id);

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
    'verification_status', pp.verification_status,
    'review_count', coalesce(agg.review_count, 0),
    'average_rating', agg.average_rating,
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
