-- M3 Notifications / Retention
-- Additive. Does not alter tracked_services / service_inspections workflow.
-- Depends on migrations 1–6 (companies, profiles, tracked_services, service_inspections).

-- ---------------------------------------------------------------------------
-- notification_preferences (company defaults; optional per-user override later)
-- ---------------------------------------------------------------------------
create table if not exists public.notification_preferences (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  user_id uuid null references public.profiles (id) on delete cascade,
  email_enabled boolean not null default false,
  in_app_enabled boolean not null default true,
  notify_approaching boolean not null default true,
  notify_urgent boolean not null default true,
  notify_expired boolean not null default true,
  urgent_days integer not null default 7
    check (urgent_days >= 0),
  -- null = use each tracked_services.notification_days
  lead_days_override integer null
    check (lead_days_override is null or lead_days_override >= 0),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint notification_preferences_company_user_unique
    unique nulls not distinct (company_id, user_id)
);

create index if not exists notification_preferences_company_id_idx
  on public.notification_preferences (company_id);

create trigger notification_preferences_set_updated_at
before update on public.notification_preferences
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- notification_outbox (idempotent delivery queue + in-app surface)
-- ---------------------------------------------------------------------------
create table if not exists public.notification_outbox (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  service_inspection_id uuid not null
    references public.service_inspections (id) on delete cascade,
  tracked_service_id uuid not null
    references public.tracked_services (id) on delete cascade,
  channel text not null
    check (channel in ('email', 'in_app')),
  kind text not null
    check (kind in ('approaching', 'urgent', 'expired')),
  idempotency_key text not null,
  status text not null default 'pending'
    check (status in ('pending', 'processing', 'sent', 'failed', 'skipped')),
  payload jsonb not null default '{}'::jsonb,
  scheduled_for timestamptz not null default timezone('utc', now()),
  attempts integer not null default 0
    check (attempts >= 0),
  last_error text not null default '',
  sent_at timestamptz null,
  read_at timestamptz null,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint notification_outbox_idempotency_key_unique
    unique (idempotency_key)
);

create index if not exists notification_outbox_company_id_idx
  on public.notification_outbox (company_id);

create index if not exists notification_outbox_status_scheduled_idx
  on public.notification_outbox (status, scheduled_for);

create index if not exists notification_outbox_inspection_id_idx
  on public.notification_outbox (service_inspection_id);

create index if not exists notification_outbox_company_channel_status_idx
  on public.notification_outbox (company_id, channel, status);

create trigger notification_outbox_set_updated_at
before update on public.notification_outbox
for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Isolation: prefs user must belong to company
-- ---------------------------------------------------------------------------
create or replace function public.enforce_notification_preferences_isolation()
returns trigger
language plpgsql
as $$
declare
  profile_company uuid;
begin
  if new.user_id is not null then
    select company_id into profile_company
    from public.profiles where id = new.user_id;

    if profile_company is null then
      raise exception 'profile % not found', new.user_id;
    end if;
    if new.company_id is distinct from profile_company then
      raise exception 'notification_preferences.company_id must match profiles.company_id';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists notification_preferences_isolation
  on public.notification_preferences;
create trigger notification_preferences_isolation
before insert or update on public.notification_preferences
for each row execute function public.enforce_notification_preferences_isolation();

create or replace function public.enforce_notification_outbox_isolation()
returns trigger
language plpgsql
as $$
declare
  insp_company uuid;
  service_company uuid;
begin
  select company_id into insp_company
  from public.service_inspections where id = new.service_inspection_id;

  if insp_company is null then
    raise exception 'service_inspection % not found', new.service_inspection_id;
  end if;
  if new.company_id is distinct from insp_company then
    raise exception 'notification_outbox.company_id must match service_inspections.company_id';
  end if;

  select company_id into service_company
  from public.tracked_services where id = new.tracked_service_id;

  if service_company is null then
    raise exception 'tracked_service % not found', new.tracked_service_id;
  end if;
  if new.company_id is distinct from service_company then
    raise exception 'notification_outbox.company_id must match tracked_services.company_id';
  end if;

  return new;
end;
$$;

drop trigger if exists notification_outbox_isolation on public.notification_outbox;
create trigger notification_outbox_isolation
before insert or update on public.notification_outbox
for each row execute function public.enforce_notification_outbox_isolation();

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.notification_preferences enable row level security;
alter table public.notification_outbox enable row level security;

drop policy if exists notification_preferences_select_own_company
  on public.notification_preferences;
create policy notification_preferences_select_own_company
  on public.notification_preferences for select
  using (company_id = public.get_my_company_id());

drop policy if exists notification_preferences_insert_own_company
  on public.notification_preferences;
create policy notification_preferences_insert_own_company
  on public.notification_preferences for insert
  with check (company_id = public.get_my_company_id());

drop policy if exists notification_preferences_update_own_company
  on public.notification_preferences;
create policy notification_preferences_update_own_company
  on public.notification_preferences for update
  using (company_id = public.get_my_company_id())
  with check (company_id = public.get_my_company_id());

drop policy if exists notification_preferences_delete_own_company
  on public.notification_preferences;
create policy notification_preferences_delete_own_company
  on public.notification_preferences for delete
  using (company_id = public.get_my_company_id());

-- Clients may read own-company outbox (in-app inbox + delivery status).
-- Inserts/updates/deletes are server-side only (service role / SECURITY DEFINER RPCs).
drop policy if exists notification_outbox_select_own_company
  on public.notification_outbox;
create policy notification_outbox_select_own_company
  on public.notification_outbox for select
  using (company_id = public.get_my_company_id());

drop policy if exists notification_outbox_update_own_company_read
  on public.notification_outbox;

-- ---------------------------------------------------------------------------
-- Helpers: kind resolution (mirrors Dart notification_selection.dart)
-- ---------------------------------------------------------------------------
create or replace function public.resolve_notification_kind(
  p_days_remaining integer,
  p_lead_days integer,
  p_urgent_days integer default 7
)
returns text
language plpgsql
immutable
as $$
declare
  lead integer := greatest(coalesce(p_lead_days, 0), 0);
  urgent integer := greatest(coalesce(p_urgent_days, 0), 0);
begin
  if p_days_remaining < 0 then
    return 'expired';
  end if;
  if p_days_remaining <= urgent then
    return 'urgent';
  end if;
  if p_days_remaining <= lead then
    return 'approaching';
  end if;
  return null;
end;
$$;

revoke all on function public.resolve_notification_kind(integer, integer, integer)
  from public;
grant execute on function public.resolve_notification_kind(integer, integer, integer)
  to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Ensure company-level default preferences exist
-- ---------------------------------------------------------------------------
create or replace function public.ensure_notification_preferences(
  p_company_id uuid
)
returns public.notification_preferences
language plpgsql
security definer
set search_path = public
as $$
declare
  row public.notification_preferences;
begin
  select * into row
  from public.notification_preferences
  where company_id = p_company_id
    and user_id is null
  limit 1;

  if found then
    return row;
  end if;

  insert into public.notification_preferences (company_id)
  values (p_company_id)
  on conflict on constraint notification_preferences_company_user_unique
  do nothing;

  select * into row
  from public.notification_preferences
  where company_id = p_company_id
    and user_id is null
  limit 1;

  return row;
end;
$$;

revoke all on function public.ensure_notification_preferences(uuid) from public;
grant execute on function public.ensure_notification_preferences(uuid)
  to authenticated, service_role;

-- Authenticated wrapper: only own company
create or replace function public.ensure_my_notification_preferences()
returns public.notification_preferences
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
  return public.ensure_notification_preferences(cid);
end;
$$;

revoke all on function public.ensure_my_notification_preferences() from public;
grant execute on function public.ensure_my_notification_preferences()
  to authenticated;

-- ---------------------------------------------------------------------------
-- Enqueue due notifications (idempotent). Service role / cron only.
-- ---------------------------------------------------------------------------
create or replace function public.enqueue_due_notifications(
  p_as_of date default (timezone('utc', now()))::date,
  p_company_id uuid default null
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  inserted_count integer := 0;
  row_inserted integer;
  rec record;
  prefs public.notification_preferences;
  lead_days integer;
  days_rem integer;
  kind text;
  channels text[];
  channel text;
  idem_key text;
  payload jsonb;
begin
  for rec in
    select
      si.id as inspection_id,
      si.company_id,
      si.tracked_service_id,
      si.due_date,
      si.status as inspection_status,
      ts.title as service_title,
      ts.location as site_detail,
      ts.notification_days,
      ts.active as service_active,
      ts.customer_id,
      c.email as company_email,
      c.name as company_name
    from public.service_inspections si
    join public.tracked_services ts on ts.id = si.tracked_service_id
    join public.companies c on c.id = si.company_id
    where si.status in ('to_contact', 'contacted', 'scheduled')
      and ts.active = true
      and (p_company_id is null or si.company_id = p_company_id)
  loop
    prefs := public.ensure_notification_preferences(rec.company_id);

    lead_days := coalesce(prefs.lead_days_override, rec.notification_days);
    days_rem := (rec.due_date - p_as_of);
    kind := public.resolve_notification_kind(
      days_rem,
      lead_days,
      prefs.urgent_days
    );

    if kind is null then
      continue;
    end if;

    if kind = 'approaching' and not prefs.notify_approaching then
      continue;
    end if;
    if kind = 'urgent' and not prefs.notify_urgent then
      continue;
    end if;
    if kind = 'expired' and not prefs.notify_expired then
      continue;
    end if;

    channels := array[]::text[];
    if prefs.in_app_enabled then
      channels := array_append(channels, 'in_app');
    end if;
    if prefs.email_enabled then
      channels := array_append(channels, 'email');
    end if;

    if cardinality(channels) = 0 then
      continue;
    end if;

    payload := jsonb_build_object(
      'as_of', p_as_of,
      'days_remaining', days_rem,
      'lead_days', lead_days,
      'urgent_days', prefs.urgent_days,
      'kind', kind,
      'due_date', rec.due_date,
      'service_title', rec.service_title,
      'site_detail', rec.site_detail,
      'company_name', rec.company_name,
      'recipient_email', nullif(trim(rec.company_email), ''),
      'customer_id', rec.customer_id,
      'is_own_obligation', (rec.customer_id is null)
    );

    foreach channel in array channels
    loop
      idem_key := rec.inspection_id::text || ':' || kind || ':' || channel;

      insert into public.notification_outbox (
        company_id,
        service_inspection_id,
        tracked_service_id,
        channel,
        kind,
        idempotency_key,
        status,
        payload,
        scheduled_for,
        sent_at
      )
      values (
        rec.company_id,
        rec.inspection_id,
        rec.tracked_service_id,
        channel,
        kind,
        idem_key,
        case when channel = 'in_app' then 'sent' else 'pending' end,
        payload || jsonb_build_object('channel', channel),
        timezone('utc', now()),
        case when channel = 'in_app' then timezone('utc', now()) else null end
      )
      on conflict on constraint notification_outbox_idempotency_key_unique
      do nothing;

      get diagnostics row_inserted = row_count;
      inserted_count := inserted_count + row_inserted;
    end loop;
  end loop;

  return inserted_count;
end;
$$;

revoke all on function public.enqueue_due_notifications(date, uuid) from public;
grant execute on function public.enqueue_due_notifications(date, uuid)
  to service_role;

-- ---------------------------------------------------------------------------
-- Claim pending email rows for a worker (skip locked)
-- ---------------------------------------------------------------------------
create or replace function public.claim_pending_notification_outbox(
  p_limit integer default 50
)
returns setof public.notification_outbox
language plpgsql
security definer
set search_path = public
as $$
begin
  return query
  with picked as (
    select o.id
    from public.notification_outbox o
    where o.status in ('pending', 'failed')
      and o.channel = 'email'
      and o.scheduled_for <= timezone('utc', now())
      and o.attempts < 8
    order by o.scheduled_for
    for update skip locked
    limit greatest(p_limit, 1)
  )
  update public.notification_outbox o
  set
    status = 'processing',
    attempts = o.attempts + 1,
    updated_at = timezone('utc', now())
  from picked
  where o.id = picked.id
  returning o.*;
end;
$$;

revoke all on function public.claim_pending_notification_outbox(integer)
  from public;
grant execute on function public.claim_pending_notification_outbox(integer)
  to service_role;

create or replace function public.mark_notification_outbox_sent(
  p_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.notification_outbox
  set
    status = 'sent',
    sent_at = timezone('utc', now()),
    last_error = '',
    updated_at = timezone('utc', now())
  where id = p_id;
end;
$$;

create or replace function public.mark_notification_outbox_failed(
  p_id uuid,
  p_error text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.notification_outbox
  set
    status = 'failed',
    last_error = left(coalesce(p_error, ''), 2000),
    updated_at = timezone('utc', now())
  where id = p_id;
end;
$$;

revoke all on function public.mark_notification_outbox_sent(uuid) from public;
revoke all on function public.mark_notification_outbox_failed(uuid, text)
  from public;
grant execute on function public.mark_notification_outbox_sent(uuid)
  to service_role;
grant execute on function public.mark_notification_outbox_failed(uuid, text)
  to service_role;

-- Mark in-app notification read (own company only)
create or replace function public.mark_notification_outbox_read(
  p_id uuid
)
returns void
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

  update public.notification_outbox
  set
    read_at = coalesce(read_at, timezone('utc', now())),
    updated_at = timezone('utc', now())
  where id = p_id
    and company_id = cid
    and channel = 'in_app';
end;
$$;

revoke all on function public.mark_notification_outbox_read(uuid) from public;
grant execute on function public.mark_notification_outbox_read(uuid)
  to authenticated;

-- Backfill company-level prefs for existing companies (idempotent)
insert into public.notification_preferences (company_id)
select c.id
from public.companies c
where not exists (
  select 1
  from public.notification_preferences p
  where p.company_id = c.id
    and p.user_id is null
);
