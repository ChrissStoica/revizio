-- POST-V2 stabilization (additive #15)
-- Fixes confirmed production blockers from audit:
-- 1) Gate get_marketplace_provider_detail with marketplace entitlement
-- 2) Scope sync_expired_service_contracts to caller's party contracts
-- 3) Revoke ensure_notification_preferences(uuid) from authenticated
-- 4) GRANT admin_set_company_plan to service_role
-- 5) Restrict entitlement helpers to own company (or internal use)
-- 6) Atomic complete_service_inspection + one-open-inspection uniqueness
-- 7) get_related_company_summaries for safe display names
-- 8) accept_service_request: require schedule success; block second accepted on same inspection
-- Does NOT rewrite historical migrations #1–#14.

-- ---------------------------------------------------------------------------
-- Marketplace detail entitlement gate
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
  agg record;
begin
  if my_company is null then
    raise exception 'Not authenticated / missing company';
  end if;
  if not public.company_has_entitlement(my_company, 'can_use_marketplace') then
    raise exception 'Marketplace requires a plan upgrade';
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

-- ---------------------------------------------------------------------------
-- Contract expiry sync — only contracts where caller is a party
-- ---------------------------------------------------------------------------
create or replace function public.sync_expired_service_contracts()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  n integer;
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;

  update public.service_contracts
  set
    status = 'expired',
    updated_at = timezone('utc', now())
  where status = 'active'
    and end_date is not null
    and end_date < (timezone('utc', now()))::date
    and (
      beneficiary_company_id = cid
      or provider_company_id = cid
    );
  get diagnostics n = row_count;
  return n;
end;
$$;

-- ---------------------------------------------------------------------------
-- Notification prefs: no cross-company ensure for authenticated
-- ---------------------------------------------------------------------------
revoke all on function public.ensure_notification_preferences(uuid) from public;
revoke all on function public.ensure_notification_preferences(uuid) from authenticated;
grant execute on function public.ensure_notification_preferences(uuid) to service_role;

-- ---------------------------------------------------------------------------
-- Monetization admin RPC executable by service_role
-- ---------------------------------------------------------------------------
grant execute on function public.admin_set_company_plan(uuid, text, text, text)
  to service_role;

-- ---------------------------------------------------------------------------
-- Entitlement helpers: authenticated may only query own company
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
  caller uuid := public.get_my_company_id();
begin
  -- service_role / no JWT: allow any company (ops / internal)
  if auth.role() is distinct from 'service_role' then
    if caller is null or caller is distinct from p_company_id then
      raise exception 'Not allowed to read entitlements for another company';
    end if;
  end if;

  select bp.entitlements into ents
  from public.company_subscriptions cs
  inner join public.billing_plans bp on bp.id = cs.plan_id
  where cs.company_id = p_company_id
    and cs.status in ('trial', 'active');

  if ents is null then
    select entitlements into ents
    from public.billing_plans where code = 'free';
  end if;

  return coalesce(ents, '{}'::jsonb);
end;
$$;

-- company_has_entitlement / company_entitlement_limit call get_company_entitlements
-- and inherit the own-company restriction for authenticated.

-- ---------------------------------------------------------------------------
-- Deduplicate open inspections (keep earliest), then unique partial index
-- ---------------------------------------------------------------------------
with ranked as (
  select
    id,
    row_number() over (
      partition by tracked_service_id
      order by created_at nulls last, id
    ) as rn
  from public.service_inspections
  where status in ('to_contact', 'contacted', 'scheduled')
)
update public.service_inspections s
set
  status = 'cancelled',
  notes = trim(both from coalesce(s.notes, '') || ' [post-v2: duplicate open cancelled]'),
  updated_at = timezone('utc', now())
from ranked r
where s.id = r.id
  and r.rn > 1;

create unique index if not exists service_inspections_one_open_per_tracked_service
  on public.service_inspections (tracked_service_id)
  where status in ('to_contact', 'contacted', 'scheduled');

-- ---------------------------------------------------------------------------
-- Atomic complete inspection + create next due
-- ---------------------------------------------------------------------------
create or replace function public.complete_service_inspection(
  p_inspection_id uuid,
  p_completed_date date,
  p_notes text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  insp public.service_inspections;
  svc public.tracked_services;
  next_insp public.service_inspections;
  next_due date;
  months integer;
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;
  if p_inspection_id is null or p_completed_date is null then
    raise exception 'inspection id and completed_date are required';
  end if;

  select * into insp
  from public.service_inspections
  where id = p_inspection_id
  for update;

  if not found then
    raise exception 'inspection not found';
  end if;
  if insp.company_id is distinct from cid then
    raise exception 'inspection not in your company';
  end if;
  if insp.status = 'completed' then
    raise exception 'inspection already completed';
  end if;
  if insp.status = 'cancelled' then
    raise exception 'cannot complete a cancelled inspection';
  end if;

  select * into svc
  from public.tracked_services
  where id = insp.tracked_service_id
    and company_id = cid
  for update;

  if not found then
    raise exception 'tracked service not found';
  end if;

  update public.service_inspections
  set
    status = 'completed',
    completed_date = p_completed_date,
    notes = case
      when p_notes is null or trim(p_notes) = '' then notes
      else trim(p_notes)
    end,
    updated_at = timezone('utc', now())
  where id = insp.id
  returning * into insp;

  -- If an open next already exists (race / prior partial), reuse it.
  select * into next_insp
  from public.service_inspections
  where tracked_service_id = svc.id
    and status in ('to_contact', 'contacted', 'scheduled')
  order by created_at nulls last, id
  limit 1;

  if not found then
    months := greatest(coalesce(svc.recurrence_months, 12), 1);
    next_due := (p_completed_date + (months || ' months')::interval)::date;

    insert into public.service_inspections (
      company_id,
      tracked_service_id,
      due_date,
      status
    ) values (
      cid,
      svc.id,
      next_due,
      'to_contact'
    )
    returning * into next_insp;
  end if;

  return jsonb_build_object(
    'completed', to_jsonb(insp),
    'next', to_jsonb(next_insp)
  );
end;
$$;

revoke all on function public.complete_service_inspection(uuid, date, text) from public;
grant execute on function public.complete_service_inspection(uuid, date, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- Safe counterparty display names (related companies only)
-- ---------------------------------------------------------------------------
create or replace function public.get_related_company_summaries(
  p_company_ids uuid[]
)
returns table (
  company_id uuid,
  display_name text
)
language plpgsql
stable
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
    coalesce(
      nullif(trim(pp.display_name), ''),
      nullif(trim(c.name), ''),
      'Firmă'
    ) as display_name
  from public.companies c
  left join public.provider_profiles pp on pp.company_id = c.id
  where c.id = any(p_company_ids)
    and c.id <> my_company
    and (
      exists (
        select 1 from public.preferred_providers pref
        where (pref.beneficiary_company_id = my_company and pref.provider_company_id = c.id)
           or (pref.provider_company_id = my_company and pref.beneficiary_company_id = c.id)
      )
      or exists (
        select 1 from public.service_requests sr
        where (sr.beneficiary_company_id = my_company and sr.provider_company_id = c.id)
           or (sr.provider_company_id = my_company and sr.beneficiary_company_id = c.id)
      )
      or exists (
        select 1 from public.service_contracts sc
        where (sc.beneficiary_company_id = my_company and sc.provider_company_id = c.id)
           or (sc.provider_company_id = my_company and sc.beneficiary_company_id = c.id)
      )
      or exists (
        select 1 from public.provider_reviews pr
        where (pr.beneficiary_company_id = my_company and pr.provider_company_id = c.id)
           or (pr.provider_company_id = my_company and pr.beneficiary_company_id = c.id)
      )
    );
end;
$$;

revoke all on function public.get_related_company_summaries(uuid[]) from public;
grant execute on function public.get_related_company_summaries(uuid[])
  to authenticated;

-- ---------------------------------------------------------------------------
-- accept_service_request: schedule must apply; one accepted per inspection
-- ---------------------------------------------------------------------------
create or replace function public._schedule_inspection_for_request(
  p_inspection_id uuid,
  p_beneficiary_company_id uuid,
  p_scheduled_at timestamptz
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  n integer;
begin
  update public.service_inspections
  set
    scheduled_date = p_scheduled_at,
    status = 'scheduled',
    updated_at = timezone('utc', now())
  where id = p_inspection_id
    and company_id = p_beneficiary_company_id
    and status in ('to_contact', 'contacted', 'scheduled');
  get diagnostics n = row_count;
  return n > 0;
end;
$$;

create or replace function public.accept_service_request(
  p_request_id uuid,
  p_provider_message text default ''
)
returns public.service_requests
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  row public.service_requests;
  schedule_at timestamptz;
  scheduled boolean;
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;

  select * into row from public.service_requests where id = p_request_id for update;
  if not found then
    raise exception 'service request not found';
  end if;

  if row.status = 'sent' then
    if row.provider_company_id is distinct from cid then
      raise exception 'Only the provider can accept a sent request';
    end if;
    schedule_at := row.requested_at;
  elsif row.status = 'reschedule_proposed' then
    if row.beneficiary_company_id is distinct from cid then
      raise exception 'Only the beneficiary can accept a proposed reschedule';
    end if;
    schedule_at := row.proposed_at;
    if schedule_at is null then
      raise exception 'proposed_at is required to accept reschedule';
    end if;
  else
    raise exception 'Request cannot be accepted from status %', row.status;
  end if;

  if exists (
    select 1
    from public.service_requests other
    where other.service_inspection_id = row.service_inspection_id
      and other.id <> row.id
      and other.status = 'accepted'
  ) then
    raise exception 'Another provider is already accepted for this inspection';
  end if;

  scheduled := public._schedule_inspection_for_request(
    row.service_inspection_id,
    row.beneficiary_company_id,
    schedule_at
  );
  if not scheduled then
    raise exception 'Cannot schedule inspection (missing or already completed/cancelled)';
  end if;

  update public.service_requests
  set
    status = 'accepted',
    provider_message = case
      when row.provider_company_id = cid
        then coalesce(nullif(trim(p_provider_message), ''), row.provider_message)
      else row.provider_message
    end,
    accepted_at = timezone('utc', now()),
    updated_at = timezone('utc', now())
  where id = row.id
  returning * into row;

  return row;
end;
$$;
