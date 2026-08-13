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
  models/                   # Customer, ServiceRevision, Company, UserProfile, ServiceType
  data/
    local_store.dart
    mock_data.dart
    auth_repository.dart
    customers_repository.dart
    revisions_repository.dart
    service_types_repository.dart
    local_data_migration.dart
  providers/
    app_providers.dart
    auth_providers.dart
    service_types_providers.dart
  navigation/
    app_router.dart
    app_shell.dart
  features/
    auth/
    dashboard/
    customers/
    revisions/
    calendar/
    settings/
  core/
    supabase/
    auth/
    theme/
    utils/
    widgets/

supabase/migrations/
  20260812060000_initial_schema.sql
  20260812070000_auth_onboarding.sql
  20260812080000_service_types_defaults.sql
```

**Flux de date (cloud):**

1. Bootstrap Supabase dacă există `SUPABASE_URL` + `SUPABASE_ANON_KEY`.
2. Auth session → profil + `company_id`.
3. Repository-urile încarcă clienți / revizii / tipuri din Supabase (filtrate RLS pe firmă).
4. La primul login pe firmă goală, opțional se migrează datele locale o singură dată.

**Flux de date (local):**

1. `LocalStore.loadOrSeed()` — seed din `MockData` dacă nu există date.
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

### Revizie (`ServiceRevision`)

| Câmp | Descriere |
|---|---|
| `id` | Identificator unic |
| `customerId` | Client asociat |
| `serviceTypeId` | Tip serviciu (poate fi null în cloud) |
| `title` | Denumire / identificator |
| `category` | Nume tip serviciu (afișare / fallback local) |
| `location` | Locație |
| `lastInspectionDate` / `nextInspectionDate` | Date verificare |
| `recurrenceMonths` | Periodicitate în luni |
| `notes` | Observații |
| `contacted` | Contactat pentru scadență |
| `operationalStatus` | Status operațional (schema DB; flux UI încă limitat) |

### Tip serviciu (`ServiceType`)

| Câmp | Descriere |
|---|---|
| `name` | Nume tip |
| `defaultRecurrenceMonths` | Periodicitate implicită |
| `defaultNotificationDays` | Zile înainte de notificare (pregătit) |
| `active` | Dacă apare în formularul de revizie |

### Firmă / profil (`Company`, `UserProfile`)

Multi-tenant: fiecare user are un profil legat de o firmă; roluri: `admin`, `technician`, `operator`.

---

## 5. Persistență și cloud

### Mod local (fără dart-define)

- Chei SharedPreferences: `revizio_customers`, `revizio_revisions`.
- Primul launch: seed din `MockData`.
- CRUD local; la ștergerea unui client se șterg și reviziile asociate.

### Mod cloud (Supabase configurat)

- Sursa de adevăr: Postgres + RLS pe `company_id`.
- Cont nou: **0** clienți / **0** revizii; tipuri default create la onboarding.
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

- KPI-uri: expirate, în 7 zile, în 30 zile, număr clienți.
- Listă **„Necesită atenție”**; acțiuni: vezi client, marchează contactat; „Programează” rămâne demo.

### Clienți (`/customers`, `/customers/:id`)

- Listă + căutare; CRUD client; CRUD revizii pe client; confirmare la ștergere.

### Revizii (`/revisions`)

- Filtre temporal + tip serviciu + căutare; navigare la client.

### Calendar (`/calendar`)

- Lună pe `nextInspectionDate`; selecție zi → listă; detalii + link client.

### Setări (`/settings`)

- Tipuri de servicii: listă, adăugare, editare, activ/inactiv, ștergere (blocată dacă e folosit).
- Logout.
- Profil firmă / notificări: încă placeholder (switch-uri fără persist real).

---

## 8. Statusuri revizii

Calculat față de azi și `nextInspectionDate`:

| Zile până la scadență | Status | Etichetă UI |
|---|---|---|
| &lt; 0 | `expired` | Expirat |
| 0–7 | `urgent` | Urgent |
| 8–30 | `soon` | În curând |
| 31–90 | `upcoming` | Programare recomandată |
| &gt; 90 | `active` | Activ |

Statusul din lista de clienți = statusul **celei mai apropiate** scadențe a acelui client.

---

## 9. Navigare și layout responsive

Rute business: `/`, `/customers`, `/customers/:id`, `/revisions`, `/calendar`, `/settings`.  
Rute auth: login / register / forgot-password.

| Lățime | Shell |
|---|---|
| &lt; 768 px (mobile) | AppBar + NavigationBar jos |
| 768–1099 (tablet) | NavigationRail + top bar |
| ≥ 1100 (desktop) | Sidebar + top bar |

---

## 10. Schema Supabase

Pe un proiect **nou**, aplică migrările în ordine:

1. `20260812060000_initial_schema.sql` — creează inclusiv `public.service_revisions`
2. `20260812070000_auth_onboarding.sql`
3. `20260812080000_service_types_defaults.sql`

Vezi [docs/SUPABASE.md](docs/SUPABASE.md) pentru detalii, pași Dashboard și note de siguranță.

---

## 11. Ce nu este implementat încă

- Flux operațional complet (De contactat → Contactat → Programat → Efectuat)
- Istoric revizii + generare automată următoarei scadențe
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

1. Creează proiect Supabase și rulează cele **3** migrations (vezi [docs/SUPABASE.md](docs/SUPABASE.md)).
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
