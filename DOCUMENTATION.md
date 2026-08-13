# Revizio — Documentație aplicație

Aplicație Flutter pentru urmărirea **reviziilor periodice** ale clienților (împământare, instalații electrice, centrale, pompe, extinctoare etc.).

Poate rula în două moduri:

- **Cloud (Supabase):** autentificare, multi-tenant pe firmă, clienți / revizii / tipuri de servicii în baza de date.
- **Local:** fără `--dart-define`, SharedPreferences + seed demo, fără gate de login.

Detalii Supabase (variabile, migrations, RLS): [docs/SUPABASE.md](docs/SUPABASE.md).

---

## Cuprins

1. [Ce face aplicația](#1-ce-face-aplicația)
2. [Stack tehnic](#2-stack-tehnic)
3. [Arhitectură](#3-arhitectură)
4. [Modele de date](#4-modele-de-date)
5. [Persistență și cloud](#5-persistență-și-cloud)
6. [Autentificare](#6-autentificare)
7. [Ecrane și funcționalități](#7-ecrane-și-funcționalități)
8. [Statusuri revizii](#8-statusuri-revizii)
9. [Navigare și layout responsive](#9-navigare-și-layout-responsive)
10. [Schema Supabase](#10-schema-supabase)
11. [Ce nu este implementat încă](#11-ce-nu-este-implementat-încă)
12. [Cum rulezi proiectul](#12-cum-rulezi-proiectul)

---

## 1. Ce face aplicația

Revizio ajută o firmă de service să:

- se **înregistreze / autentifice** (mod cloud);
- țină evidența **clienților** (firme + contacte);
- înregistreze **revizii / verificări periodice** pe fiecare client;
- gestioneze **tipuri de servicii** pe firmă (CRUD în Setări);
- vadă ce expiră **azi, în 7 zile, în 30 zile** sau este deja **expirat**;
- marcheze o revizie ca **contactată**;
- **adauge, editeze și șteargă** clienți și revizii;
- vizualizeze scadențele într-un **calendar lunar**.

---

## 2. Stack tehnic

| Componentă | Tehnologie |
|---|---|
| UI | Flutter, Material 3 |
| State management | Riverpod |
| Routing | go_router (cu redirect auth) |
| Backend | Supabase (Auth + Postgres + RLS) |
| Persistență locală | shared_preferences (JSON) — fallback / migrare |
| Formatare date | intl (`dd.MM.yyyy`) |
| Platforme țintă | Web, iOS, Android (și desktop via Flutter) |

---

## 3. Arhitectură

```
lib/
  main.dart
  models/                   # Customer, TrackedService, ServiceInspection, …
  data/
    local_store.dart
    tracked_services_repository.dart
    service_inspections_repository.dart
    customers_repository.dart
    service_types_repository.dart
    local_data_migration.dart
    …
  providers/                # app, auth, service types
  features/                 # auth, dashboard, customers, revisions, calendar, settings
  navigation/

supabase/migrations/
  20260812060000_initial_schema.sql
  20260812070000_auth_onboarding.sql
  20260812080000_service_types_defaults.sql
  20260813060000_tracked_services_inspections.sql
```

**Flux de date (cloud):**

1. Bootstrap Supabase dacă există `SUPABASE_URL` + `SUPABASE_ANON_KEY`.
2. Auth session → profil + `company_id`.
3. Repository-urile încarcă clienți / tracked services / inspections / tipuri (RLS pe firmă).
4. La primul login pe firmă goală, opțional se migrează datele locale o singură dată.

**Flux de date (local):**

1. `LocalStore.loadOrSeed()` — seed din `MockData` convertit la noul model.
2. `AppStateNotifier` persistă mutațiile în SharedPreferences.

---

## 4. Modele de date

### Client (`Customer`)

| Câmp | Descriere |
|---|---|
| `id` | Identificator unic |
| `companyId` | Firma (tenant) — cloud |
| `companyName` | Nume firmă client |
| `contactName` | Persoană de contact |
| `phone` / `email` / `address` / `city` | Contact |
| `notes` | Observații |

### Serviciu urmărit (`TrackedService`)

Serviciul recurent al unui client (ex. împământare depozit, 12 luni).

| Câmp | Descriere |
|---|---|
| `customerId` / `serviceTypeId` | Legături |
| `title` / `location` | Identificare |
| `recurrenceMonths` / `notificationDays` | Periodicitate + prag notificare |
| `active` | Dacă e urmărit activ |

### Inspecție (`ServiceInspection`)

O execuție concretă din istoric / ciclul curent.

| Câmp | Descriere |
|---|---|
| `trackedServiceId` | Serviciul părinte |
| `dueDate` | Scadență |
| `scheduledDate` | Programare (opțional) |
| `completedDate` | Data efectuării |
| `status` | Operațional: `toContact` → `contacted` → `scheduled` → `completed` |
| `contactNotes` / `notes` | Observații |

Statusul **temporal** (`expired` / `urgent` / …) se calculează pe `dueDate` și e separat de cel operațional.

După `completed`, se creează automat o nouă inspecție `toContact` cu
`dueDate = completedDate + recurrenceMonths`. Istoricul rămâne.

### Tip serviciu (`ServiceType`)

| Câmp | Descriere |
|---|---|
| `name` | Nume tip |
| `defaultRecurrenceMonths` | Periodicitate implicită |
| `defaultNotificationDays` | Zile înainte de notificare |
| `active` | Dacă apare în formularul de serviciu |

### Firmă / profil (`Company`, `UserProfile`)

Multi-tenant: fiecare user are un profil legat de o firmă; roluri: `admin`, `technician`, `operator`.

### Legacy (`ServiceRevision`)

Modelul vechi plat rămâne pentru compatibilitate / migrare; UI-ul folosește TrackedService + ServiceInspection.

---

## 5. Persistență și cloud

### Mod local (fără dart-define)

- Chei SharedPreferences: `revizio_customers`, `revizio_tracked_services`, `revizio_service_inspections` (plus legacy `revizio_revisions`).
- Primul launch: seed din `MockData`, convertit la TrackedService + ServiceInspection.
- CRUD local; ștergerea unui client / serviciu cascadează inspecțiile.

### Mod cloud (Supabase configurat)

- Sursa de adevăr: Postgres + RLS pe `company_id`.
- Cont nou: **0** clienți / **0** servicii; tipuri default la onboarding.
- Migrare one-time din local: `LocalDataMigration` + flag `revizio_cloud_migrated_v1_<companyId>`.

---

## 6. Autentificare

Ecrane: Login, Register, Forgot password (`lib/features/auth/`).

- Register creează user + (via trigger SQL) firmă + profil admin + tipuri default.
- GoRouter blochează rutele business dacă nu există sesiune (când Supabase e activ).
- Logout din Setări și sidebar.

---

## 7. Ecrane și funcționalități

### Auth

- Login / Register / Forgot password.

### Dashboard (`/`)

- KPI-uri pe inspecțiile curente deschise.
- **Necesită atenție**: acțiuni după status (Contactează / Programează / Efectuat).

### Clienți (`/customers`, `/customers/:id`)

- Listă + căutare; CRUD client.
- **Servicii urmărite** pe client; rută detalii serviciu cu istoric.

### Revizii (`/revisions`)

- Filtre temporale + operaționale + tip serviciu + căutare.

### Calendar (`/calendar`)

- Scadențe și programări (evenimente distincte pe zile).

### Setări (`/settings`)

- Tipuri de servicii CRUD; logout; placeholder profil/notificări.

---

## 8. Statusuri

**Temporal** (pe `dueDate`):

| Zile | Status | Etichetă UI |
|---|---|---|
| &lt; 0 | `expired` | Expirat |
| 0–7 | `urgent` | Urgent |
| 8–30 | `soon` | În curând |
| 31–90 | `upcoming` | Programare recomandată |
| &gt; 90 | `active` | Activ |

**Operațional** (pe inspecție): De contactat → Contactat → Programat → Efectuat.

---

## 9. Navigare și layout responsive

Rute business: `/`, `/customers`, `/customers/:id`, `/customers/:id/services/:serviceId`, `/revisions`, `/calendar`, `/settings`.  
Rute auth: login / register / forgot-password.

| Lățime | Shell |
|---|---|
| &lt; 768 px (mobile) | AppBar + NavigationBar jos |
| 768–1099 (tablet) | NavigationRail + top bar |
| ≥ 1100 (desktop) | Sidebar + top bar |

---

## 10. Schema Supabase

Pe un proiect **nou**, aplică migrările în ordine:

1. `20260812060000_initial_schema.sql`
2. `20260812070000_auth_onboarding.sql`
3. `20260812080000_service_types_defaults.sql`
4. `20260813060000_tracked_services_inspections.sql` — `tracked_services` + `service_inspections`

Vezi [docs/SUPABASE.md](docs/SUPABASE.md) pentru detalii, pași Dashboard și note de siguranță.

---

## 11. Ce nu este implementat încă

- Notificări email / push
- Documente / Storage
- Invitații utilizatori și UI avansat de roluri
- Abonamente / plăți
- Deep-link UI dedicat pentru reset parolă
- Dark mode, export, sync offline avansat

---

## 12. Cum rulezi proiectul

### Local (demo)

```bash
flutter pub get
flutter run -d chrome
```

### Cloud

1. Creează proiect Supabase și rulează cele **4** migrations (vezi [docs/SUPABASE.md](docs/SUPABASE.md)).
2. Activează Email auth + Redirect URLs.
3. Rulează:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

### Verificări

```bash
flutter analyze
flutter test
```

---

## Rezumat pe scurt

Revizio gestionează clienți și revizii periodice, cu calendar, filtre și tipuri de servicii pe firmă. Cu Supabase configurat: auth, RLS multi-tenant și date în cloud; fără variabile: mod local demo.
