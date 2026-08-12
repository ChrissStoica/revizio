# Supabase — fundație Revizio

Acest document descrie configurarea Flutter + schema SQL pentru etapa de fundație.
**Auth UI, migrarea SharedPreferences și sync cloud nu sunt implementate încă.**

## Variabile necesare

| Variabilă | Descriere | Unde o găsești |
|---|---|---|
| `SUPABASE_URL` | URL proiect (`https://xxxx.supabase.co`) | Dashboard → Project Settings → API |
| `SUPABASE_ANON_KEY` | Cheia **anon / public** (publishable) | Dashboard → Project Settings → API |

**Nu folosi `service_role` în aplicația Flutter.**

Valorile se transmit la build/run prin `--dart-define` (nu sunt hardcodate în repo):

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

Exemplu build:

```bash
flutter build apk \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

Dacă variabilele lipsesc, aplicația **pornește oricum** și continuă pe SharedPreferences (MVP local). În consolă apare un mesaj că Supabase nu este configurat.

## Fișiere Flutter relevante

- `lib/core/supabase/supabase_config.dart` — citește `--dart-define`
- `lib/core/supabase/supabase_bootstrap.dart` — `Supabase.initialize` condiționat
- `lib/models/` — `Company`, `UserProfile`, `ServiceType` + `Customer` / `ServiceRevision` adaptate

## Schema SQL

Migration: `supabase/migrations/20260812060000_initial_schema.sql`

Tabele: `companies`, `profiles`, `customers`, `service_types`, `service_revisions`.

Izolare multi-tenant: toate datele business au `company_id`. Un trigger pe `service_revisions` verifică că `customer_id`, `service_type_id` și `assigned_user_id` aparțin aceleiași companii.

## Row Level Security (RLS)

RLS este **activat** pe toate tabelele de mai sus.

Funcția `public.get_my_company_id()` citește `company_id` din `profiles` pentru `auth.uid()`.

Politici (utilizator `authenticated`):

- vede / modifică doar rânduri cu `company_id = get_my_company_id()`;
- pe `profiles`: select în aceeași firmă; insert/update doar pe propriul `id = auth.uid()`;
- pe `companies`: select/update pe propria firmă; insert permis pentru onboarding viitor.

Clientul Flutter trebuie să folosească doar cheia **anon** + sesiune user; RLS aplică filtrarea pe server.

## Pași manuali în dashboard Supabase

1. Creează un proiect Supabase (dacă nu există).
2. Copiază `SUPABASE_URL` și `SUPABASE_ANON_KEY` (anon public).
3. Rulează migration-ul:
   - **SQL Editor**: lipește conținutul din `supabase/migrations/20260812060000_initial_schema.sql` și Run, **sau**
   - CLI: `supabase link` + `supabase db push` (dacă folosești Supabase CLI local).
4. Verifică în Authentication → Policies / Table Editor că RLS e On pe tabele.
5. (Opțional) Configurează Auth providers când vei implementa login — **nu în acest task**.

## Ce nu e inclus încă

Login / register / reset password, ecrane auth, migrare date din SharedPreferences, notificări, Storage, plăți, redesign UI.
