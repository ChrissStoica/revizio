-- M9 Service Contracts
-- Relationship metadata between beneficiary and provider.
-- Does NOT replace TrackedService / ServiceInspection / PreferredProvider / ServiceRequest.
--
-- Ownership: beneficiary creates/updates/activates/terminates; provider SELECT only.
-- Duplicate active/draft: unique scope per beneficiary+provider+service type+location+tracked service.
-- No document storage, signatures, invoices, or auto ServiceRequest generation.

-- ---------------------------------------------------------------------------
-- service_contracts
-- ---------------------------------------------------------------------------
create table if not exists public.service_contracts (
  id uuid primary key default gen_random_uuid(),
  beneficiary_company_id uuid not null
    references public.companies (id) on delete cascade,
  provider_company_id uuid not null
    references public.companies (id) on delete cascade,
  location_id uuid null
    references public.locations (id) on delete set null,
  beneficiary_service_type_id uuid null
    references public.service_types (id) on delete set null,
  tracked_service_id uuid null
    references public.tracked_services (id) on delete set null,
  reference_code text not null default '',
  title text not null,
  start_date date not null,
  end_date date null,
  renewal_mode text not null default 'none'
    check (renewal_mode in ('none', 'manual', 'automatic')),
  renewal_months integer null
    check (renewal_months is null or renewal_months > 0),
  status text not null default 'draft'
    check (status in ('draft', 'active', 'expired', 'terminated')),
  notes text not null default '',
  created_by uuid null
    references public.profiles (id) on delete set null,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  activated_at timestamptz null,
  terminated_at timestamptz null,
  constraint service_contracts_no_self
    check (beneficiary_company_id <> provider_company_id),
  constraint service_contracts_title_len
    check (char_length(trim(title)) between 1 and 200),
  constraint service_contracts_dates
    check (end_date is null or end_date >= start_date),
  constraint service_contracts_renewal_automatic
    check (
      renewal_mode <> 'automatic'
      or (renewal_months is not null and renewal_months > 0)
    )
);

create index if not exists service_contracts_beneficiary_idx
  on public.service_contracts (beneficiary_company_id);

create index if not exists service_contracts_provider_idx
  on public.service_contracts (provider_company_id);

create index if not exists service_contracts_tracked_service_idx
  on public.service_contracts (tracked_service_id);

create index if not exists service_contracts_status_idx
  on public.service_contracts (beneficiary_company_id, status);

create index if not exists service_contracts_end_date_idx
  on public.service_contracts (end_date)
  where status = 'active' and end_date is not null;

-- One draft/active contract per commercial scope
create unique index if not exists service_contracts_active_scope_idx
  on public.service_contracts (
    beneficiary_company_id,
    provider_company_id,
    coalesce(beneficiary_service_type_id, '00000000-0000-0000-0000-000000000000'::uuid),
    coalesce(location_id, '00000000-0000-0000-0000-000000000000'::uuid),
    coalesce(tracked_service_id, '00000000-0000-0000-0000-000000000000'::uuid)
  )
  where status in ('draft', 'active');

drop trigger if exists service_contracts_set_updated_at on public.service_contracts;
create trigger service_contracts_set_updated_at
before update on public.service_contracts
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Isolation
-- ---------------------------------------------------------------------------
create or replace function public.enforce_service_contract_isolation()
returns trigger
language plpgsql
as $$
declare
  loc_company uuid;
  type_company uuid;
  service_company uuid;
  service_location uuid;
  service_type uuid;
  provider_ok boolean;
  beneficiary_ok boolean;
begin
  if new.beneficiary_company_id = new.provider_company_id then
    raise exception 'service_contracts cannot be self-contracts';
  end if;

  select is_beneficiary into beneficiary_ok
  from public.companies where id = new.beneficiary_company_id;
  if beneficiary_ok is not true then
    raise exception 'beneficiary company must have is_beneficiary';
  end if;

  select is_provider into provider_ok
  from public.companies where id = new.provider_company_id;
  if provider_ok is not true then
    raise exception 'provider company must have is_provider';
  end if;

  if new.location_id is not null then
    select company_id into loc_company from public.locations where id = new.location_id;
    if loc_company is null then
      raise exception 'location not found';
    end if;
    if loc_company is distinct from new.beneficiary_company_id then
      raise exception 'location must belong to beneficiary';
    end if;
  end if;

  if new.beneficiary_service_type_id is not null then
    select company_id into type_company
    from public.service_types where id = new.beneficiary_service_type_id;
    if type_company is null then
      raise exception 'service_type not found';
    end if;
    if type_company is distinct from new.beneficiary_company_id then
      raise exception 'beneficiary_service_type_id must belong to beneficiary';
    end if;
  end if;

  if new.tracked_service_id is not null then
    select company_id, location_id, service_type_id
      into service_company, service_location, service_type
    from public.tracked_services where id = new.tracked_service_id;
    if service_company is null then
      raise exception 'tracked_service not found';
    end if;
    if service_company is distinct from new.beneficiary_company_id then
      raise exception 'tracked_service must belong to beneficiary';
    end if;
    if new.location_id is not null
       and service_location is not null
       and new.location_id is distinct from service_location then
      raise exception 'tracked_service location must match contract location';
    end if;
    if new.beneficiary_service_type_id is not null
       and service_type is not null
       and new.beneficiary_service_type_id is distinct from service_type then
      raise exception 'tracked_service type must match contract service type';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists service_contracts_isolation on public.service_contracts;
create trigger service_contracts_isolation
before insert or update on public.service_contracts
for each row execute function public.enforce_service_contract_isolation();

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.service_contracts enable row level security;

drop policy if exists service_contracts_select_parties on public.service_contracts;
create policy service_contracts_select_parties
  on public.service_contracts for select to authenticated
  using (
    beneficiary_company_id = public.get_my_company_id()
    or provider_company_id = public.get_my_company_id()
  );

-- No direct insert/update/delete — RPCs only

-- ---------------------------------------------------------------------------
-- create_service_contract (beneficiary)
-- ---------------------------------------------------------------------------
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

revoke all on function public.create_service_contract(
  uuid, text, date, date, uuid, uuid, uuid, text, text, integer, text, boolean
) from public;
grant execute on function public.create_service_contract(
  uuid, text, date, date, uuid, uuid, uuid, text, text, integer, text, boolean
) to authenticated;

-- ---------------------------------------------------------------------------
-- update_service_contract (beneficiary; draft/active metadata)
-- ---------------------------------------------------------------------------
create or replace function public.update_service_contract(
  p_contract_id uuid,
  p_title text default null,
  p_reference_code text default null,
  p_start_date date default null,
  p_end_date date default null,
  p_renewal_mode text default null,
  p_renewal_months integer default null,
  p_notes text default null,
  p_clear_end_date boolean default false
)
returns public.service_contracts
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  row public.service_contracts;
  mode text;
  new_start date;
  new_end date;
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;

  select * into row from public.service_contracts where id = p_contract_id for update;
  if not found then
    raise exception 'contract not found';
  end if;
  if row.beneficiary_company_id is distinct from cid then
    raise exception 'Only the beneficiary can update the contract';
  end if;
  if row.status not in ('draft', 'active') then
    raise exception 'Cannot update contract in status %', row.status;
  end if;

  new_start := coalesce(p_start_date, row.start_date);
  if p_clear_end_date then
    new_end := null;
  else
    new_end := coalesce(p_end_date, row.end_date);
  end if;
  if new_end is not null and new_end < new_start then
    raise exception 'end_date must be on or after start_date';
  end if;

  mode := coalesce(nullif(trim(p_renewal_mode), ''), row.renewal_mode);
  if mode not in ('none', 'manual', 'automatic') then
    raise exception 'invalid renewal_mode';
  end if;

  update public.service_contracts
  set
    title = coalesce(nullif(trim(p_title), ''), row.title),
    reference_code = coalesce(p_reference_code, row.reference_code),
    start_date = new_start,
    end_date = new_end,
    renewal_mode = mode,
    renewal_months = case
      when mode = 'automatic' then coalesce(p_renewal_months, row.renewal_months)
      else null
    end,
    notes = coalesce(p_notes, row.notes),
    updated_at = timezone('utc', now())
  where id = p_contract_id
  returning * into row;

  if row.renewal_mode = 'automatic'
     and (row.renewal_months is null or row.renewal_months <= 0) then
    raise exception 'automatic renewal requires renewal_months > 0';
  end if;

  return row;
end;
$$;

revoke all on function public.update_service_contract(
  uuid, text, text, date, date, text, integer, text, boolean
) from public;
grant execute on function public.update_service_contract(
  uuid, text, text, date, date, text, integer, text, boolean
) to authenticated;

-- ---------------------------------------------------------------------------
-- activate_service_contract
-- ---------------------------------------------------------------------------
create or replace function public.activate_service_contract(
  p_contract_id uuid
)
returns public.service_contracts
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  row public.service_contracts;
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;
  select * into row from public.service_contracts where id = p_contract_id for update;
  if not found then
    raise exception 'contract not found';
  end if;
  if row.beneficiary_company_id is distinct from cid then
    raise exception 'Only the beneficiary can activate the contract';
  end if;
  if row.status not in ('draft', 'expired') then
    raise exception 'Cannot activate from status %', row.status;
  end if;

  update public.service_contracts
  set
    status = 'active',
    activated_at = timezone('utc', now()),
    terminated_at = null,
    updated_at = timezone('utc', now())
  where id = p_contract_id
  returning * into row;

  return row;
exception
  when unique_violation then
    raise exception 'An active or draft contract already exists for this scope';
end;
$$;

revoke all on function public.activate_service_contract(uuid) from public;
grant execute on function public.activate_service_contract(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- terminate_service_contract
-- ---------------------------------------------------------------------------
create or replace function public.terminate_service_contract(
  p_contract_id uuid
)
returns public.service_contracts
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  row public.service_contracts;
begin
  if cid is null then
    raise exception 'Not authenticated / missing company';
  end if;
  select * into row from public.service_contracts where id = p_contract_id for update;
  if not found then
    raise exception 'contract not found';
  end if;
  if row.beneficiary_company_id is distinct from cid then
    raise exception 'Only the beneficiary can terminate the contract';
  end if;
  if row.status not in ('draft', 'active', 'expired') then
    raise exception 'Cannot terminate from status %', row.status;
  end if;

  update public.service_contracts
  set
    status = 'terminated',
    terminated_at = timezone('utc', now()),
    updated_at = timezone('utc', now())
  where id = p_contract_id
  returning * into row;

  return row;
end;
$$;

revoke all on function public.terminate_service_contract(uuid) from public;
grant execute on function public.terminate_service_contract(uuid) to authenticated;

-- Soft sync: mark past-end active contracts as expired (callable / on read helpers)
create or replace function public.sync_expired_service_contracts()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  n integer;
begin
  update public.service_contracts
  set
    status = 'expired',
    updated_at = timezone('utc', now())
  where status = 'active'
    and end_date is not null
    and end_date < (timezone('utc', now()))::date;
  get diagnostics n = row_count;
  return n;
end;
$$;

revoke all on function public.sync_expired_service_contracts() from public;
grant execute on function public.sync_expired_service_contracts() to authenticated;
