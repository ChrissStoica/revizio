# Supabase — Revizio

Configurare Flutter, schema SQL, RLS, autentificare și date business (clienți / revizii / tipuri de servicii).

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

---

## Migrations (ordine obligatorie)

Există **3** fișiere în `supabase/migrations/`. Pe un proiect Supabase **nou/gol**, rulează-le în SQL Editor **exact în această ordine**, fiecare fișier integral, așteptând succes înainte de următorul:

| # | Fișier | Ce creează / modifică |
|---|---|---|
| 1 | `20260812060000_initial_schema.sql` | Extensie `pgcrypto`, tabele `companies`, `profiles`, `customers`, `service_types`, **`service_revisions`**, helper-e RLS (`get_my_company_id`), trigger de izolare pe firmă, indexuri și politici RLS multi-tenant |
| 2 | `20260812070000_auth_onboarding.sql` | Onboarding atomic la signup (trigger pe `auth.users` → company + profil admin), RPC `complete_onboarding`, blocare escaladare privilegii pe `profiles`, eliminare policy-uri deschise de insert |
| 3 | `20260812080000_service_types_defaults.sql` | `service_type_id` nullable pe `service_revisions`, seed 5 tipuri default la crearea firmei, RPC `ensure_default_service_types()` pentru firme fără tipuri |

**Important:** migrarea 3 presupune că există deja `public.service_revisions` (creată în migrarea 1). Dacă rulezi doar migrarea 3 pe o bază goală, vei primi:

```text
ERROR: 42P01: relation "public.service_revisions" does not exist
```

### Siguranță la rulare manuală

- **Proiect nou/gol:** da — cele 3 migrări, în ordine, sunt sigure.
- **Re-rulare după succes:** nu — migrarea 1 folosește `create table` (eșuează dacă tabelele există).
- Migrările 2 și 3 folosesc în mare parte `create or replace` / `drop if exists`, dar tot trebuie rulate doar după 1.

### Dependențe între migrări

```text
1 initial_schema
    → tabele + RLS + get_my_company_id
2 auth_onboarding
    → trigger auth.users + create_company_and_admin_profile
3 service_types_defaults
    → ALTER service_revisions + seed tipuri + redefine onboarding cu seed
```

Nu există pași SQL între migrări. După cele 3, schema app este completă.

---

## Pași manuali Dashboard (după SQL)

Aceștia **nu** sunt în migrări; configurează-i în Dashboard:

1. Copiază `SUPABASE_URL` + `SUPABASE_ANON_KEY`
2. Rulează cele **3** migrations, în ordine (vezi mai sus)
3. Authentication → Providers → **Email** (Confirm email după preferință)
4. Authentication → URL Configuration → Site URL + Redirect URLs (reset parolă)
5. Verifică RLS **On** pe tabelele create
6. `flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`

---

## Autentificare

- Register trimite `full_name` + `company_name` în metadata; trigger-ul creează firmă + profil **admin** + tipuri default (după migrarea 3).
- Session restore prin Supabase; GoRouter redirecționează către login dacă nu ești autentificat (când Supabase e configurat).
- Logout din Setări și din sidebar.
- RPC fallback: `complete_onboarding(full_name, company_name)` dacă lipsește profilul.

---

## Date business (customers / revisions)

Sursa principală când user-ul e autentificat: **Supabase**.

- CRUD clienți / revizii via `CustomersRepository`, `RevisionsRepository`
- `company_id` vine din profilul curent (nu din UI)
- Ștergerea unui client șterge reviziile asociate (FK `ON DELETE CASCADE`)
- Cont nou = **0** clienți / **0** revizii (fără seed cloud de demo)

### Migrare one-time din SharedPreferences

La primul login pe o firmă fără date cloud, dacă există date locale:

1. Importă clienții, apoi reviziile (remap `customer_id`)
2. Marchează `revizio_cloud_migrated_v1_<companyId>`
3. La eșec parțial **nu** marchează succesul

Dacă firma are deja date cloud → nu importă (evită duplicate), marchează flag-ul.

---

## Tipuri de servicii

- CRUD în **Setări → Tipuri de servicii**
- Formularul de revizie folosește tipurile **active** din Supabase
- La selectarea tipului, periodicitatea se precompletează (editabilă)
- Ștergerea e blocată dacă tipul e folosit (preferă dezactivare)
- Cont nou: **5 tipuri default** per firmă (editabile), **fără** clienți/revizii demo
- Firme create înainte de migrarea 3, fără tipuri: RPC `ensure_default_service_types()` (apelat din app la nevoie)

Default-uri seed-uite:

1. Verificare instalație împământare  
2. Verificare instalație electrică  
3. Verificare centrală termică  
4. Verificare pompe  
5. Verificare extinctoare  

---

## Ce nu e inclus încă

Flux operațional (De contactat → Contactat → Programat → Efectuat), istoric revizii, notificări, Storage/documente, invitații utilizatori, plăți.
