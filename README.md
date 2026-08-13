# Revizio

Aplicație Flutter (Web / iOS / Android) pentru urmărirea reviziilor periodice ale clienților.

- Documentație completă: [DOCUMENTATION.md](DOCUMENTATION.md)
- Supabase (config, **3 migrations** în ordine, RLS, auth): [docs/SUPABASE.md](docs/SUPABASE.md)

## Moduri de rulare

| Mod | Cum | Comportament |
|---|---|---|
| Local (demo) | fără `--dart-define` | SharedPreferences + seed demo, fără login |
| Cloud | `SUPABASE_URL` + `SUPABASE_ANON_KEY` | Auth + clienți/revizii/tipuri în Supabase |

## Rulează

```bash
flutter pub get
flutter run -d chrome
```

Cu Supabase:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

**Migrations (SQL Editor, proiect nou, în ordine):**

1. `supabase/migrations/20260812060000_initial_schema.sql`
2. `supabase/migrations/20260812070000_auth_onboarding.sql`
3. `supabase/migrations/20260812080000_service_types_defaults.sql`

Detalii: [docs/SUPABASE.md](docs/SUPABASE.md).

## Structură

- `lib/models` — Customer, ServiceRevision, Company, UserProfile, ServiceType
- `lib/data` — LocalStore, repository-uri Supabase, migrare local→cloud
- `lib/features` — Auth, Dashboard, Clienți, Revizii, Calendar, Setări
- `lib/navigation` — go_router + shell responsive
- `lib/providers` — Riverpod (app, auth, tipuri de servicii)
- `supabase/migrations` — schema + onboarding + tipuri default

## Stack

- Flutter Material 3
- Riverpod
- go_router
- supabase_flutter
- shared_preferences
