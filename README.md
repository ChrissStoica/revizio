# Revizio

Aplicație Flutter (Web / iOS / Android) pentru urmărirea reviziilor periodice ale clienților.

Documentație completă: [DOCUMENTATION.md](DOCUMENTATION.md)

Fundație Supabase (config + schema + RLS): [docs/SUPABASE.md](docs/SUPABASE.md)

## MVP demo

Versiune locală cu persistență pe dispozitiv (SharedPreferences) pentru clienți/revizii.
Supabase Auth (login/register/logout/reset) este disponibil când configurezi `--dart-define`.
Fără URL/cheie, app-ul rulează local fără gate de login.

## Rulează

```bash
flutter pub get
flutter run -d chrome
```

## Structură

- `lib/models` — Customer, ServiceRevision
- `lib/data` — LocalStore + mock seed
- `lib/features` — Dashboard, Clienți, Revizii, Calendar, Setări
- `lib/navigation` — go_router + shell responsive
- `lib/providers` — Riverpod (stare + persist)

## Stack

- Flutter Material 3
- Riverpod
- go_router
- shared_preferences
