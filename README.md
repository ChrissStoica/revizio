# Revizio

Aplicație Flutter (Web / iOS / Android) pentru urmărirea reviziilor periodice ale clienților.

## MVP demo

Versiune locală cu mock data — fără backend, autentificare sau notificări reale.

## Rulează

```bash
flutter pub get
flutter run -d chrome
```

## Structură

- `lib/models` — Customer, ServiceRevision
- `lib/data` — mock data
- `lib/features` — Dashboard, Clienți, Revizii, Calendar, Setări
- `lib/navigation` — go_router + shell responsive
- `lib/providers` — Riverpod (stare locală)

## Stack

- Flutter Material 3
- Riverpod
- go_router
