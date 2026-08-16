-- Beneficiary mode: allow tracked services without a CRM customer.
-- Additive / non-destructive. Existing provider rows keep customer_id.

-- ---------------------------------------------------------------------------
-- nullable customer_id
-- ---------------------------------------------------------------------------
alter table public.tracked_services
  alter column customer_id drop not null;

-- Provider path: has customer. Beneficiary path: has location (no customer).
alter table public.tracked_services
  drop constraint if exists tracked_services_owner_path_check;

alter table public.tracked_services
  add constraint tracked_services_owner_path_check
  check (
    customer_id is not null
    or location_id is not null
  );

create index if not exists tracked_services_company_location_id_idx
  on public.tracked_services (company_id, location_id);

-- ---------------------------------------------------------------------------
-- Isolation: customer optional; location/type still must match company
-- ---------------------------------------------------------------------------
create or replace function public.enforce_tracked_service_company_isolation()
returns trigger
language plpgsql
as $$
declare
  customer_company uuid;
  type_company uuid;
  location_company uuid;
begin
  if new.customer_id is not null then
    select company_id into customer_company
    from public.customers where id = new.customer_id;

    if customer_company is null then
      raise exception 'customer % not found', new.customer_id;
    end if;

    if new.company_id is distinct from customer_company then
      raise exception 'tracked_services.company_id must match customers.company_id';
    end if;
  else
    if new.location_id is null then
      raise exception 'tracked_services without customer_id require location_id';
    end if;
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

  if new.location_id is not null then
    select company_id into location_company
    from public.locations where id = new.location_id;

    if location_company is null then
      raise exception 'location % not found', new.location_id;
    end if;

    if new.company_id is distinct from location_company then
      raise exception 'tracked_services.company_id must match locations.company_id';
    end if;
  end if;

  return new;
end;
$$;
