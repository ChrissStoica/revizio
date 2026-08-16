# Revizio

Aplicație Flutter (Web / iOS / Android) pentru urmărirea reviziilor periodice ale clienților.

## Live

- **Web:** https://revizio-72h.pages.dev  
- **Repo:** https://github.com/ChrissStoica/revizio  
- **Branch activ (dezvoltare):** `cursor/operational-workflow-3472`

## Documentație

| Document | Conținut |
|---|---|
| [DOCUMENTATION.md](DOCUMENTATION.md) | Aplicație: arhitectură, modele, ecrane, statusuri |
| [docs/REVIZIO_V2_ROADMAP.md](docs/REVIZIO_V2_ROADMAP.md) | **Planul principal V2** (milestones, NEXT, ADR) |
| [docs/SUPABASE.md](docs/SUPABASE.md) | Backend: migrations, RLS, auth, tipuri de servicii |
| [docs/CLOUDFLARE_PAGES.md](docs/CLOUDFLARE_PAGES.md) | Deploy web pe Cloudflare Pages |

## Moduri de rulare

| Mod | Cum | Comportament |
|---|---|---|
| Local (demo) | fără `--dart-define` | SharedPreferences + seed demo, fără login |
| Cloud | `SUPABASE_URL` + `SUPABASE_ANON_KEY` | Auth + date în Supabase |

## Flux operațional

```text
De contactat → Contactat → Programat → Efectuat
→ se creează automat următoarea scadență (istoric păstrat)
```

Modele: **TrackedService** (serviciu recurent) + **ServiceInspection** (execuție / istoric).

## Rulează local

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

## Migrations (ordine)

1. `supabase/migrations/20260812060000_initial_schema.sql`
2. `supabase/migrations/20260812070000_auth_onboarding.sql`
3. `supabase/migrations/20260812080000_service_types_defaults.sql`
4. `supabase/migrations/20260813060000_tracked_services_inspections.sql`
5. `supabase/migrations/20260816060000_company_capabilities_locations.sql`
6. `supabase/migrations/20260816180000_beneficiary_tracked_services.sql`
7. `supabase/migrations/20260816200000_notifications.sql`
8. `supabase/migrations/20260817080000_provider_identity.sql`
9. `supabase/migrations/20260817120000_preferred_providers.sql`

Detalii: [docs/SUPABASE.md](docs/SUPABASE.md).

## Structură

- `lib/models` — Customer, TrackedService, ServiceInspection, ServiceType, CompanyLocation, …
- `lib/data` — LocalStore, repository-uri Supabase, migrare local→cloud
- `lib/features` — Auth, Dashboard, Clienți / Locații, Revizii, Calendar, Setări
- `lib/navigation` — go_router + shell responsive (workspace prestator/beneficiar)
- `lib/providers` — Riverpod (app, auth, tipuri, workspace)
- `supabase/migrations` — schema + onboarding + tipuri + tracked services + capabilities + beneficiary
- `web/_redirects`, `web/_headers` — SPA + cache pentru Cloudflare Pages

## Stack

- Flutter Material 3 · Riverpod · go_router · supabase_flutter · shared_preferences
