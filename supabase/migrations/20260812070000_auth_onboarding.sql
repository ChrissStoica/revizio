-- Auth onboarding: atomic company + admin profile on signup
-- Also harden RLS so clients cannot self-create companies/profiles
-- or escalate privileges.

-- ---------------------------------------------------------------------------
-- Prevent privilege escalation on profiles
-- ---------------------------------------------------------------------------
create or replace function public.prevent_profile_privilege_escalation()
returns trigger
language plpgsql
as $$
begin
  if new.id is distinct from old.id then
    raise exception 'profile id cannot be changed';
  end if;
  if new.company_id is distinct from old.company_id then
    raise exception 'profile company_id cannot be changed';
  end if;
  if new.role is distinct from old.role then
    raise exception 'profile role cannot be changed by the client';
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_prevent_privilege_escalation on public.profiles;
create trigger profiles_prevent_privilege_escalation
before update on public.profiles
for each row execute function public.prevent_profile_privilege_escalation();

-- ---------------------------------------------------------------------------
-- Atomic onboarding used by auth.users trigger + optional RPC fallback
-- ---------------------------------------------------------------------------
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

  return new_company_id;
end;
$$;

revoke all on function public.create_company_and_admin_profile(uuid, text, text)
  from public;

-- Trigger: create company + admin profile when a user signs up.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_full_name text := coalesce(new.raw_user_meta_data->>'full_name', '');
  v_company_name text := coalesce(new.raw_user_meta_data->>'company_name', '');
begin
  perform public.create_company_and_admin_profile(
    new.id,
    v_full_name,
    v_company_name
  );
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- RPC fallback for authenticated users missing a profile (should be rare).
create or replace function public.complete_onboarding(
  p_full_name text,
  p_company_name text
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Not authenticated';
  end if;

  return public.create_company_and_admin_profile(
    uid,
    p_full_name,
    p_company_name
  );
end;
$$;

revoke all on function public.complete_onboarding(text, text) from public;
grant execute on function public.complete_onboarding(text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- Tighten RLS: remove open insert policies (onboarding uses SECURITY DEFINER)
-- ---------------------------------------------------------------------------
drop policy if exists "companies_insert_authenticated" on public.companies;
drop policy if exists "profiles_insert_self" on public.profiles;

-- Profiles: users may update only their own row (role/company locked by trigger).
drop policy if exists "profiles_update_self" on public.profiles;
create policy "profiles_update_self"
  on public.profiles for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());
