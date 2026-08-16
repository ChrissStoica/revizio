-- M6 Service Requests
-- Cross-company coordination over beneficiary-owned TrackedService/ServiceInspection.
-- No marketplace. No Customer auto-create. No second scheduling engine.
--
-- ADR: accepted request sets ServiceInspection.scheduled_date + status=scheduled
-- on the BENEFICIARY-owned inspection. Duplicate active requests blocked per
-- (service_inspection_id, provider_company_id).

-- ---------------------------------------------------------------------------
-- service_requests
-- ---------------------------------------------------------------------------
create table if not exists public.service_requests (
  id uuid primary key default gen_random_uuid(),
  beneficiary_company_id uuid not null
    references public.companies (id) on delete cascade,
  provider_company_id uuid not null
    references public.companies (id) on delete cascade,
  tracked_service_id uuid not null
    references public.tracked_services (id) on delete cascade,
  service_inspection_id uuid not null
    references public.service_inspections (id) on delete cascade,
  location_id uuid null
    references public.locations (id) on delete set null,
  beneficiary_service_type_id uuid null
    references public.service_types (id) on delete set null,
  status text not null default 'sent'
    check (status in (
      'sent',
      'accepted',
      'rejected',
      'reschedule_proposed',
      'cancelled',
      'completed'
    )),
  requested_at timestamptz not null,
  proposed_at timestamptz null,
  beneficiary_message text not null default '',
  provider_message text not null default '',
  service_title text not null default '',
  created_by uuid null
    references public.profiles (id) on delete set null,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  accepted_at timestamptz null,
  rejected_at timestamptz null,
  cancelled_at timestamptz null,
  completed_at timestamptz null,
  constraint service_requests_no_self
    check (beneficiary_company_id <> provider_company_id)
);

create index if not exists service_requests_beneficiary_idx
  on public.service_requests (beneficiary_company_id);

create index if not exists service_requests_provider_idx
  on public.service_requests (provider_company_id);

create index if not exists service_requests_inspection_idx
  on public.service_requests (service_inspection_id);

create index if not exists service_requests_provider_status_idx
  on public.service_requests (provider_company_id, status);

create index if not exists service_requests_beneficiary_status_idx
  on public.service_requests (beneficiary_company_id, status);

-- One active request per inspection + provider
create unique index if not exists service_requests_active_unique_idx
  on public.service_requests (service_inspection_id, provider_company_id)
  where status in ('sent', 'reschedule_proposed', 'accepted');

drop trigger if exists service_requests_set_updated_at on public.service_requests;
create trigger service_requests_set_updated_at
before update on public.service_requests
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Isolation on insert (create path also goes through RPC)
-- ---------------------------------------------------------------------------
create or replace function public.enforce_service_request_isolation()
returns trigger
language plpgsql
as $$
declare
  service_company uuid;
  inspection_company uuid;
  inspection_service uuid;
  location_company uuid;
  type_company uuid;
  provider_ok boolean;
  has_profile boolean;
begin
  if new.beneficiary_company_id = new.provider_company_id then
    raise exception 'service_requests cannot target the same company';
  end if;

  select company_id into service_company
  from public.tracked_services where id = new.tracked_service_id;
  if service_company is null then
    raise exception 'tracked_service % not found', new.tracked_service_id;
  end if;
  if service_company is distinct from new.beneficiary_company_id then
    raise exception 'tracked_service must belong to beneficiary company';
  end if;

  select company_id, tracked_service_id into inspection_company, inspection_service
  from public.service_inspections where id = new.service_inspection_id;
  if inspection_company is null then
    raise exception 'service_inspection % not found', new.service_inspection_id;
  end if;
  if inspection_company is distinct from new.beneficiary_company_id then
    raise exception 'service_inspection must belong to beneficiary company';
  end if;
  if inspection_service is distinct from new.tracked_service_id then
    raise exception 'service_inspection must belong to tracked_service';
  end if;

  if new.location_id is not null then
    select company_id into location_company
    from public.locations where id = new.location_id;
    if location_company is null then
      raise exception 'location % not found', new.location_id;
    end if;
    if location_company is distinct from new.beneficiary_company_id then
      raise exception 'location must belong to beneficiary company';
    end if;
  end if;

  if new.beneficiary_service_type_id is not null then
    select company_id into type_company
    from public.service_types where id = new.beneficiary_service_type_id;
    if type_company is null then
      raise exception 'service_type % not found', new.beneficiary_service_type_id;
    end if;
    if type_company is distinct from new.beneficiary_company_id then
      raise exception 'beneficiary_service_type_id must belong to beneficiary';
    end if;
  end if;

  select c.is_provider into provider_ok
  from public.companies c where c.id = new.provider_company_id;
  if provider_ok is not true then
    raise exception 'provider company is not a provider';
  end if;

  select exists(
    select 1 from public.provider_profiles p
    where p.company_id = new.provider_company_id
  ) into has_profile;
  if not has_profile then
    raise exception 'provider has no provider profile';
  end if;

  return new;
end;
$$;

drop trigger if exists service_requests_isolation on public.service_requests;
create trigger service_requests_isolation
before insert or update on public.service_requests
for each row execute function public.enforce_service_request_isolation();

-- Sync request → completed when inspection completes
create or replace function public.sync_service_request_on_inspection_complete()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.status = 'completed'
     and (old.status is distinct from 'completed') then
    update public.service_requests
    set
      status = 'completed',
      completed_at = timezone('utc', now()),
      updated_at = timezone('utc', now())
    where service_inspection_id = new.id
      and status = 'accepted';
  end if;
  return new;
end;
$$;

drop trigger if exists service_inspections_sync_service_requests
  on public.service_inspections;
create trigger service_inspections_sync_service_requests
after update on public.service_inspections
for each row execute function public.sync_service_request_on_inspection_complete();

-- ---------------------------------------------------------------------------
-- RLS: parties can read; writes only via SECURITY DEFINER RPCs
-- ---------------------------------------------------------------------------
alter table public.service_requests enable row level security;

drop policy if exists service_requests_select_parties on public.service_requests;
create policy service_requests_select_parties
  on public.service_requests for select to authenticated
  using (
    beneficiary_company_id = public.get_my_company_id()
    or provider_company_id = public.get_my_company_id()
  );

-- No direct insert/update/delete for authenticated — use RPCs.

-- ---------------------------------------------------------------------------
-- Helper: schedule beneficiary inspection
-- ---------------------------------------------------------------------------
create or replace function public._schedule_inspection_for_request(
  p_inspection_id uuid,
  p_beneficiary_company_id uuid,
  p_scheduled_at timestamptz
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.service_inspections
  set
    scheduled_date = p_scheduled_at,
    status = 'scheduled',
    updated_at = timezone('utc', now())
  where id = p_inspection_id
    and company_id = p_beneficiary_company_id
    and status in ('to_contact', 'contacted', 'scheduled');
end;
$$;

revoke all on function public._schedule_inspection_for_request(uuid, uuid, timestamptz)
  from public;

-- ---------------------------------------------------------------------------
-- create_service_request (beneficiary)
-- ---------------------------------------------------------------------------
create or replace function public.create_service_request(
  p_tracked_service_id uuid,
  p_service_inspection_id uuid,
  p_provider_company_id uuid,
  p_requested_at timestamptz,
  p_beneficiary_message text default '',
  p_location_id uuid default null,
  p_beneficiary_service_type_id uuid default null
)
returns public.service_requests
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  uid uuid := auth.uid();
  is_ben boolean;
  row public.service_requests;
  title text;
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;

  select is_beneficiary into is_ben from public.companies where id = cid;
  if is_ben is not true then
    raise exception 'Only beneficiary companies can create service requests';
  end if;

  if p_provider_company_id = cid then
    raise exception 'Cannot request service from your own company';
  end if;

  if p_requested_at is null then
    raise exception 'requested_at is required';
  end if;

  select ts.title into title
  from public.tracked_services ts
  where ts.id = p_tracked_service_id
    and ts.company_id = cid;
  if title is null then
    raise exception 'tracked_service not found for beneficiary';
  end if;

  insert into public.service_requests (
    beneficiary_company_id,
    provider_company_id,
    tracked_service_id,
    service_inspection_id,
    location_id,
    beneficiary_service_type_id,
    status,
    requested_at,
    beneficiary_message,
    service_title,
    created_by
  ) values (
    cid,
    p_provider_company_id,
    p_tracked_service_id,
    p_service_inspection_id,
    p_location_id,
    p_beneficiary_service_type_id,
    'sent',
    p_requested_at,
    coalesce(p_beneficiary_message, ''),
    title,
    uid
  )
  returning * into row;

  return row;
exception
  when unique_violation then
    raise exception 'An active service request already exists for this inspection and provider';
end;
$$;

revoke all on function public.create_service_request(
  uuid, uuid, uuid, timestamptz, text, uuid, uuid
) from public;
grant execute on function public.create_service_request(
  uuid, uuid, uuid, timestamptz, text, uuid, uuid
) to authenticated;

-- ---------------------------------------------------------------------------
-- accept_service_request (provider from sent, or beneficiary from proposed)
-- ---------------------------------------------------------------------------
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
    -- Beneficiary accepts provider's proposed date
    if row.beneficiary_company_id is distinct from cid then
      raise exception 'Only the beneficiary can accept a proposed reschedule';
    end if;
    if row.proposed_at is null then
      raise exception 'No proposed date on request';
    end if;
    schedule_at := row.proposed_at;
  else
    raise exception 'Request cannot be accepted from status %', row.status;
  end if;

  perform public._schedule_inspection_for_request(
    row.service_inspection_id,
    row.beneficiary_company_id,
    schedule_at
  );

  update public.service_requests
  set
    status = 'accepted',
    provider_message = case
      when row.provider_company_id = cid
        then coalesce(p_provider_message, row.provider_message)
      else row.provider_message
    end,
    accepted_at = timezone('utc', now()),
    updated_at = timezone('utc', now())
  where id = p_request_id
  returning * into row;

  return row;
end;
$$;

revoke all on function public.accept_service_request(uuid, text) from public;
grant execute on function public.accept_service_request(uuid, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- reject_service_request (provider)
-- ---------------------------------------------------------------------------
create or replace function public.reject_service_request(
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
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;

  select * into row from public.service_requests where id = p_request_id for update;
  if not found then
    raise exception 'service request not found';
  end if;
  if row.provider_company_id is distinct from cid then
    raise exception 'Only the provider can reject the request';
  end if;
  if row.status not in ('sent', 'reschedule_proposed') then
    raise exception 'Request cannot be rejected from status %', row.status;
  end if;

  update public.service_requests
  set
    status = 'rejected',
    provider_message = coalesce(p_provider_message, ''),
    rejected_at = timezone('utc', now()),
    updated_at = timezone('utc', now())
  where id = p_request_id
  returning * into row;

  return row;
end;
$$;

revoke all on function public.reject_service_request(uuid, text) from public;
grant execute on function public.reject_service_request(uuid, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- propose_service_request_date (provider)
-- ---------------------------------------------------------------------------
create or replace function public.propose_service_request_date(
  p_request_id uuid,
  p_proposed_at timestamptz,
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
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;
  if p_proposed_at is null then
    raise exception 'proposed_at is required';
  end if;

  select * into row from public.service_requests where id = p_request_id for update;
  if not found then
    raise exception 'service request not found';
  end if;
  if row.provider_company_id is distinct from cid then
    raise exception 'Only the provider can propose a date';
  end if;
  if row.status not in ('sent', 'reschedule_proposed') then
    raise exception 'Cannot propose date from status %', row.status;
  end if;

  update public.service_requests
  set
    status = 'reschedule_proposed',
    proposed_at = p_proposed_at,
    provider_message = coalesce(p_provider_message, ''),
    updated_at = timezone('utc', now())
  where id = p_request_id
  returning * into row;

  return row;
end;
$$;

revoke all on function public.propose_service_request_date(uuid, timestamptz, text)
  from public;
grant execute on function public.propose_service_request_date(uuid, timestamptz, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- cancel_service_request (beneficiary)
-- ---------------------------------------------------------------------------
create or replace function public.cancel_service_request(
  p_request_id uuid
)
returns public.service_requests
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  row public.service_requests;
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;

  select * into row from public.service_requests where id = p_request_id for update;
  if not found then
    raise exception 'service request not found';
  end if;
  if row.beneficiary_company_id is distinct from cid then
    raise exception 'Only the beneficiary can cancel the request';
  end if;
  if row.status not in ('sent', 'reschedule_proposed') then
    raise exception 'Cannot cancel from status %', row.status;
  end if;

  update public.service_requests
  set
    status = 'cancelled',
    cancelled_at = timezone('utc', now()),
    updated_at = timezone('utc', now())
  where id = p_request_id
  returning * into row;

  return row;
end;
$$;

revoke all on function public.cancel_service_request(uuid) from public;
grant execute on function public.cancel_service_request(uuid) to authenticated;
