-- Service types: defaults on company create + safer revision FK
-- (nullable service_type_id so legacy/orphan display never hides revisions)

-- ---------------------------------------------------------------------------
-- Allow revisions without a service type (display still uses title/category)
-- ---------------------------------------------------------------------------
alter table public.service_revisions
  alter column service_type_id drop not null;

create or replace function public.enforce_revision_company_isolation()
returns trigger
language plpgsql
as $$
declare
  customer_company uuid;
  type_company uuid;
  assignee_company uuid;
begin
  select company_id into customer_company
  from public.customers where id = new.customer_id;

  if customer_company is null then
    raise exception 'customer % not found', new.customer_id;
  end if;

  if new.company_id is distinct from customer_company then
    raise exception 'service_revisions.company_id must match customers.company_id';
  end if;

  if new.service_type_id is not null then
    select company_id into type_company
    from public.service_types where id = new.service_type_id;

    if type_company is null then
      raise exception 'service_type % not found', new.service_type_id;
    end if;

    if new.company_id is distinct from type_company then
      raise exception 'service_revisions.company_id must match service_types.company_id';
    end if;
  end if;

  if new.assigned_user_id is not null then
    select company_id into assignee_company
    from public.profiles where id = new.assigned_user_id;

    if assignee_company is null then
      raise exception 'assigned user % not found', new.assigned_user_id;
    end if;

    if new.company_id is distinct from assignee_company then
      raise exception 'assigned_user_id must belong to the same company';
    end if;
  end if;

  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Seed editable default service types for a new company
-- ---------------------------------------------------------------------------
create or replace function public.seed_default_service_types(p_company_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_company_id is null then
    raise exception 'company id is required';
  end if;

  insert into public.service_types (
    company_id,
    name,
    default_recurrence_months,
    default_notification_days,
    active
  )
  values
    (p_company_id, 'Verificare instalație împământare', 12, 30, true),
    (p_company_id, 'Verificare instalație electrică', 12, 30, true),
    (p_company_id, 'Verificare centrală termică', 12, 30, true),
    (p_company_id, 'Verificare pompe', 12, 30, true),
    (p_company_id, 'Verificare extinctoare', 12, 30, true)
  on conflict (company_id, name) do nothing;
end;
$$;

revoke all on function public.seed_default_service_types(uuid) from public;

-- Hook into company onboarding (redefine to keep previous behavior + seed)
create or replace function public.create_company_and_admin_profile(
  p_user_id uuid,
  p_full_name text,
  p_company_name text
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  new_company_id uuid;
  existing_company_id uuid;
  clean_full_name text := trim(coalesce(p_full_name, ''));
  clean_company_name text := trim(coalesce(p_company_name, ''));
begin
  if p_user_id is null then
    raise exception 'user id is required';
  end if;

  select company_id into existing_company_id
  from public.profiles
  where id = p_user_id;

  if existing_company_id is not null then
    return existing_company_id;
  end if;

  if clean_company_name = '' then
    raise exception 'company name is required';
  end if;

  if clean_full_name = '' then
    raise exception 'full name is required';
  end if;

  insert into public.companies (name)
  values (clean_company_name)
  returning id into new_company_id;

  insert into public.profiles (id, company_id, full_name, role)
  values (p_user_id, new_company_id, clean_full_name, 'admin');

  perform public.seed_default_service_types(new_company_id);

  return new_company_id;
end;
$$;

-- Optional RPC for companies created before this migration (empty service_types)
create or replace function public.ensure_default_service_types()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  cid uuid := public.get_my_company_id();
  existing_count integer;
begin
  if cid is null then
    raise exception 'Not authenticated';
  end if;

  select count(*) into existing_count
  from public.service_types
  where company_id = cid;

  if existing_count = 0 then
    perform public.seed_default_service_types(cid);
  end if;
end;
$$;

revoke all on function public.ensure_default_service_types() from public;
grant execute on function public.ensure_default_service_types() to authenticated;
