# Revizio

Aplicație Flutter (Web / iOS / Android) pentru urmărirea reviziilor periodice ale clienților.

Documentație completă: [DOCUMENTATION.md](DOCUMENTATION.md)

Fundație Supabase (config + schema + RLS): [docs/SUPABASE.md](docs/SUPABASE.md)

## MVP demo

Versiune cu Supabase Auth + clienți/revizii în cloud (când ești autentificat).
Fără `--dart-define`, app-ul rulează local cu SharedPreferences (demo).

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
