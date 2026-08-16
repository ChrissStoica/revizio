-- Tracked services + concrete inspections (operational workflow)
-- Keeps public.service_revisions for compatibility; migrates rows conservatively.

-- ---------------------------------------------------------------------------
-- tracked_services — recurring service followed for a customer
-- ---------------------------------------------------------------------------
create table public.tracked_services (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  customer_id uuid not null references public.customers (id) on delete cascade,
  service_type_id uuid null references public.service_types (id) on delete set null,
  title text not null,
  location text not null default '',
  recurrence_months integer not null default 12
    check (recurrence_months > 0),
  notification_days integer not null default 30
    check (notification_days >= 0),
  notes text not null default '',
  active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index tracked_services_company_id_idx
  on public.tracked_services (company_id);
create index tracked_services_customer_id_idx
  on public.tracked_services (customer_id);
create index tracked_services_service_type_id_idx
  on public.tracked_services (service_type_id);
create index tracked_services_active_idx
  on public.tracked_services (company_id, active);

create trigger tracked_services_set_updated_at
before update on public.tracked_services
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- service_inspections — concrete execution / history row
-- ---------------------------------------------------------------------------
create table public.service_inspections (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  tracked_service_id uuid not null
    references public.tracked_services (id) on delete cascade,
  scheduled_date timestamptz null,
  completed_date date null,
  due_date date not null,
  status text not null default 'to_contact'
    check (status in (
      'to_contact',
      'contacted',
      'scheduled',
      'completed',
      'cancelled'
    )),
  contacted_at timestamptz null,
  contact_notes text not null default '',
  notes text not null default '',
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create index service_inspections_company_id_idx
  on public.service_inspections (company_id);
create index service_inspections_tracked_service_id_idx
  on public.service_inspections (tracked_service_id);
create index service_inspections_due_date_idx
  on public.service_inspections (due_date);
create index service_inspections_scheduled_date_idx
  on public.service_inspections (scheduled_date);
create index service_inspections_status_idx
  on public.service_inspections (company_id, status);

create trigger service_inspections_set_updated_at
before update on public.service_inspections
for each row execute function public.set_updated_at();

-- Isolation: company_id must match tracked_service / customer chain
create or replace function public.enforce_tracked_service_company_isolation()
returns trigger
language plpgsql
as $$
declare
  customer_company uuid;
  type_company uuid;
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

  return new;
end;
$$;

create trigger tracked_services_enforce_company
before insert or update on public.tracked_services
for each row execute function public.enforce_tracked_service_company_isolation();

create or replace function public.enforce_inspection_company_isolation()
returns trigger
language plpgsql
as $$
declare
  service_company uuid;
begin
  select company_id into service_company
  from public.tracked_services where id = new.tracked_service_id;

  if service_company is null then
    raise exception 'tracked_service % not found', new.tracked_service_id;
  end if;

  if new.company_id is distinct from service_company then
    raise exception 'service_inspections.company_id must match tracked_services.company_id';
  end if;

  return new;
end;
$$;

create trigger service_inspections_enforce_company
before insert or update on public.service_inspections
for each row execute function public.enforce_inspection_company_isolation();

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.tracked_services enable row level security;
alter table public.service_inspections enable row level security;

create policy "tracked_services_select_own_company"
  on public.tracked_services for select to authenticated
  using (company_id = public.get_my_company_id());

create policy "tracked_services_insert_own_company"
  on public.tracked_services for insert to authenticated
  with check (company_id = public.get_my_company_id());

create policy "tracked_services_update_own_company"
  on public.tracked_services for update to authenticated
  using (company_id = public.get_my_company_id())
  with check (company_id = public.get_my_company_id());

create policy "tracked_services_delete_own_company"
  on public.tracked_services for delete to authenticated
  using (company_id = public.get_my_company_id());

create policy "service_inspections_select_own_company"
  on public.service_inspections for select to authenticated
  using (company_id = public.get_my_company_id());

create policy "service_inspections_insert_own_company"
  on public.service_inspections for insert to authenticated
  with check (company_id = public.get_my_company_id());

create policy "service_inspections_update_own_company"
  on public.service_inspections for update to authenticated
  using (company_id = public.get_my_company_id())
  with check (company_id = public.get_my_company_id());

create policy "service_inspections_delete_own_company"
  on public.service_inspections for delete to authenticated
  using (company_id = public.get_my_company_id());

-- ---------------------------------------------------------------------------
-- Conservative data migration from service_revisions
--
-- For each legacy revision:
--   1) one tracked_service (same id as the revision, for stable mapping)
--   2) one open/current inspection with due_date = next_inspection_date
--   3) if last_inspection_date < next_inspection_date, one completed history
--      row for the previous cycle (best-effort; does not invent missing data)
--
-- Status mapping (best-effort):
--   cancelled  → cancelled
--   completed  → completed (completed_date = last_inspection_date)
--   contacted  → contacted
--   else       → to_contact
-- Does NOT invent scheduled_date from next_inspection_date.
-- ---------------------------------------------------------------------------
insert into public.tracked_services (
  id,
  company_id,
  customer_id,
  service_type_id,
  title,
  location,
  recurrence_months,
  notification_days,
  notes,
  active,
  created_at,
  updated_at
)
select
  r.id,
  r.company_id,
  r.customer_id,
  r.service_type_id,
  r.title,
  coalesce(r.location, ''),
  coalesce(nullif(r.recurrence_months, 0), 12),
  coalesce(st.default_notification_days, 30),
  coalesce(r.notes, ''),
  true,
  r.created_at,
  r.updated_at
from public.service_revisions r
left join public.service_types st on st.id = r.service_type_id
where not exists (
  select 1 from public.tracked_services ts where ts.id = r.id
);

-- Previous cycle (history), only when last < next
insert into public.service_inspections (
  company_id,
  tracked_service_id,
  scheduled_date,
  completed_date,
  due_date,
  status,
  contacted_at,
  contact_notes,
  notes,
  created_at,
  updated_at
)
select
  r.company_id,
  r.id,
  null,
  r.last_inspection_date,
  r.last_inspection_date,
  'completed',
  null,
  '',
  coalesce(r.notes, ''),
  r.created_at,
  r.updated_at
from public.service_revisions r
where r.last_inspection_date is not null
  and r.next_inspection_date is not null
  and r.last_inspection_date < r.next_inspection_date
  and exists (
    select 1 from public.tracked_services ts where ts.id = r.id
  )
  and not exists (
    select 1
    from public.service_inspections i
    where i.tracked_service_id = r.id
      and i.status = 'completed'
      and i.due_date = r.last_inspection_date
  );

-- Current / next cycle
insert into public.service_inspections (
  company_id,
  tracked_service_id,
  scheduled_date,
  completed_date,
  due_date,
  status,
  contacted_at,
  contact_notes,
  notes,
  created_at,
  updated_at
)
select
  r.company_id,
  r.id,
  null,
  case
    when r.operational_status = 'completed' then r.last_inspection_date
    else null
  end,
  r.next_inspection_date,
  case
    when r.operational_status = 'cancelled' then 'cancelled'
    when r.operational_status = 'completed' then 'completed'
    when r.contacted is true then 'contacted'
    else 'to_contact'
  end,
  case
    when r.contacted is true then coalesce(r.updated_at, timezone('utc', now()))
    else null
  end,
  '',
  coalesce(r.notes, ''),
  r.created_at,
  r.updated_at
from public.service_revisions r
where exists (
  select 1 from public.tracked_services ts where ts.id = r.id
)
and not exists (
  select 1
  from public.service_inspections i
  where i.tracked_service_id = r.id
    and i.due_date = r.next_inspection_date
    and i.status is distinct from 'completed'
);
