# Supabase — Revizio

Configurare Flutter, schema SQL, RLS, autentificare și date business (clienți / revizii).

## Variabile necesare

| Variabilă | Descriere | Unde o găsești |
|---|---|---|
| `SUPABASE_URL` | URL proiect (`https://xxxx.supabase.co`) | Dashboard → Project Settings → API |
| `SUPABASE_ANON_KEY` | Cheia **anon / public** (publishable) | Dashboard → Project Settings → API |

**Nu folosi `service_role` în aplicația Flutter.**

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

Dacă variabilele lipsesc, aplicația pornește în **mod local** (SharedPreferences + seed demo, fără gate de login).

## Migrations

1. `20260812060000_initial_schema.sql` — tabele + RLS  
2. `20260812070000_auth_onboarding.sql` — onboarding auth  

Aplică **ambele**, în ordine.

## Date business (customers / revisions)

Sursa principală când user-ul e autentificat: **Supabase**.

- CRUD clienți / revizii via repository-uri (`CustomersRepository`, `RevisionsRepository`)
- `company_id` vine din profilul curent (nu din UI)
- Tipul de serviciu (`service_types`) e rezolvat automat după numele categoriei (fără UI dedicat)
- Ștergerea unui client șterge reviziile asociate (FK `ON DELETE CASCADE`)
- Cont nou = 0 clienți / 0 revizii (fără seed cloud)

### Migrare one-time din SharedPreferences

La primul login pe o firmă fără date cloud, dacă există date locale:

1. Importă clienții, apoi reviziile (remap `customer_id`)
2. Marchează `revizio_cloud_migrated_v1_<companyId>`
3. La eșec parțial **nu** marchează succesul

Dacă firma are deja date cloud → nu importă (evită duplicate), marchează flag-ul.

## Autentificare

Register → trigger creează company + profile admin. Session restore + redirect GoRouter. Logout din Setări/sidebar.

## Pași manuali Dashboard

1. URL + anon key  
2. Ambele migrations  
3. Email auth + Confirm email după preferință  
4. Site URL / Redirect URLs (reset password)  
5. Verifică RLS On  
6. `flutter run --dart-define=...`

## Tipuri de servicii

- CRUD în **Setări → Tipuri de servicii**
- Formularul de revizie folosește tipurile **active** din Supabase
- La selectarea tipului, periodicitatea se precompletează (editabilă)
- Ștergerea e blocată dacă tipul e folosit (preferă dezactivare)
- Cont nou: 5 tipuri default per firmă (editabile), **fără** clienți/revizii demo

Migration: `20260812080000_service_types_defaults.sql`
(`service_type_id` nullable + seed defaults + RPC `ensure_default_service_types`)

## Ce nu e inclus încă

Flux operațional, istoric, notificări, Storage, invitații, plăți.
