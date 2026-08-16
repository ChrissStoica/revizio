# Revizio — Documentație aplicație

Aplicație Flutter pentru urmărirea **reviziilor periodice** ale clienților (împământare, instalații electrice, centrale, pompe, extinctoare etc.).

## Status producție (web)

| | |
|---|---|
| URL public | https://revizio-72h.pages.dev |
| Hosting | Cloudflare Pages (`revizio` / `revizio-72h`) |
| Backend | Supabase (Auth + Postgres + RLS) |
| Repo | https://github.com/ChrissStoica/revizio |
| Branch dezvoltare | `cursor/operational-workflow-3472` |

Poate rula în două moduri:

- **Cloud (Supabase):** autentificare, multi-tenant pe firmă, clienți / servicii / inspecții / tipuri / locații în baza de date.
- **Local:** fără `--dart-define`, SharedPreferences + seed demo, fără gate de login.

**V2:** firmele au `is_provider` / `is_beneficiary`; locații first-class; beneficiarul urmărește obligații proprii; prestatorul CRM pe clienți. Notificări, profil prestator, Prestatorul meu, cereri de serviciu, marketplace, evaluări după lucrări finalizate, și **contracte** (relație comercială cu perioadă/reînnoire, fără semnătură electronică / facturare).

**Dezvoltare V2:** planul principal (status, NEXT milestone, ADR) este în [docs/REVIZIO_V2_ROADMAP.md](docs/REVIZIO_V2_ROADMAP.md).

Detalii:

- Supabase: [docs/SUPABASE.md](docs/SUPABASE.md)
- Deploy Cloudflare: [docs/CLOUDFLARE_PAGES.md](docs/CLOUDFLARE_PAGES.md)

---

## Cuprins

1. [Ce face aplicația](#1-ce-face-aplicația)
2. [Stack tehnic](#2-stack-tehnic)
3. [Arhitectură](#3-arhitectură)
4. [Modele de date](#4-modele-de-date)
5. [Persistență și cloud](#5-persistență-și-cloud)
6. [Autentificare](#6-autentificare)
7. [Ecrane și funcționalități](#7-ecrane-și-funcționalități)
8. [Statusuri](#8-statusuri)
9. [Navigare și layout responsive](#9-navigare-și-layout-responsive)
10. [Schema Supabase](#10-schema-supabase)
11. [Deploy web](#11-deploy-web)
12. [Ce nu este implementat încă](#12-ce-nu-este-implementat-încă)
13. [Cum rulezi proiectul](#13-cum-rulezi-proiectul)

---

## 1. Ce face aplicația

Revizio ajută o firmă să:

- se **înregistreze / autentifice** (mod cloud);
- (prestator) țină evidența **clienților** și a serviciilor pe client;
- (beneficiar) urmărească **obligații proprii** pe **locațiile** firmei;
- gestioneze **inspecții** (scadență, contact, programare, efectuare);
- configureze **tipuri de servicii** pe firmă (CRUD în Setări);
- vadă ce expiră **azi, în 7 zile, în 30 zile** sau este deja **expirat**;
- parcurgă fluxul **De contactat → Contactat → Programat → Efectuat**;
- vizualizeze scadențele într-un **calendar lunar**.

---

## 2. Stack tehnic

| Componentă | Tehnologie |
|---|---|
| UI | Flutter, Material 3 |
| State management | Riverpod |
| Routing | go_router (redirect auth + refresh după login) |
| Backend | Supabase (Auth + Postgres + RLS) |
| Persistență locală | shared_preferences (JSON) — fallback / migrare |
| Formatare date | intl (`dd.MM.yyyy`) |
| Hosting web | Cloudflare Pages |
| CI deploy | GitHub Actions → Wrangler (`build/web`) |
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
    auth_repository.dart
  providers/                # app, auth, service types, workspace
  features/                 # auth, dashboard, customers, locations, revisions, calendar, settings
  navigation/               # go_router + AppShell responsive

supabase/migrations/
  20260812060000_initial_schema.sql
  20260812070000_auth_onboarding.sql
  20260812080000_service_types_defaults.sql
  20260813060000_tracked_services_inspections.sql
  20260816060000_company_capabilities_locations.sql
  20260816180000_beneficiary_tracked_services.sql
  20260816200000_notifications.sql
  20260817080000_provider_identity.sql
  20260817120000_preferred_providers.sql
  20260817180000_service_requests.sql
  20260817200000_marketplace_discovery.sql
  20260818080000_provider_trust.sql
  20260818120000_service_contracts.sql

web/
  _redirects                # SPA fallback Cloudflare
  _headers                  # no-cache pe shell-ul Flutter
```

**Flux cloud:**

1. Bootstrap Supabase dacă există `SUPABASE_URL` + `SUPABASE_ANON_KEY` (compile-time `--dart-define`).
2. Auth session → profil + `company_id`.
3. Repository-urile încarcă datele (RLS pe firmă).
4. După login/register: `authTick` + `GoRouter.refresh()` + navigare la `/`.
5. La primul login pe firmă goală, opțional migrare one-time din local.

**Flux local:**

1. `LocalStore.loadOrSeed()` — seed demo.
2. `AppStateNotifier` persistă în SharedPreferences.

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

| Câmp | Descriere |
|---|---|
| `customerId` / `serviceTypeId` | Legături; `customerId` opțional (null = obligație proprie / beneficiar) |
| `locationId` | FK la locația firmei (obligatoriu pentru servicii fără client) |
| `title` / `location` | Identificare; `location` = detaliu site |
| `recurrenceMonths` / `notificationDays` | Periodicitate + prag |
| `active` | Dacă e urmărit |

### Locație firmă (`CompanyLocation`)

| Câmp | Descriere |
|---|---|
| `name` / `city` / `address` | Punct de lucru |
| `isDefault` | Locație implicită (una per firmă) |

### Firmă (`Company`) — capabilities

| Câmp | Descriere |
|---|---|
| `isProvider` | Firmă prestatoare (default true) |
| `isBeneficiary` | Firmă beneficiară (default false; activează workspace Locații / Scadențe) |

### Inspecție (`ServiceInspection`)

| Câmp | Descriere |
|---|---|
| `trackedServiceId` | Serviciul părinte |
| `dueDate` | Scadență |
| `scheduledDate` | Programare (opțional) |
| `completedDate` | Data efectuării |
| `status` | Operațional: `toContact` → `contacted` → `scheduled` → `completed` |
| `contactNotes` / `notes` | Observații |

După `completed`, se creează automat o nouă inspecție `toContact` cu
`dueDate = completedDate + recurrenceMonths`. Istoricul rămâne.

### Cerere serviciu (`ServiceRequest`) — cross-company

Coordonare între `beneficiary_company_id` și `provider_company_id` pe o inspecție
a beneficiarului. Nu înlocuiește TrackedService / ServiceInspection. Statusuri:
`sent` → `accepted` / `rejected` / `reschedule_proposed` / `cancelled` / `completed`.

### Marketplace (descoperire)

Căutare explicită de prestatori **publicați** (RPC). Potrivirea serviciului e pe titlul
ofertei (nu pe `service_type_id` cross-tenant). Selectarea creează o cerere M6;
nu setează automat Prestatorul meu. Afișează medie/număr evaluări reale sau
„Fără evaluări încă”.

### Evaluare prestator (`ProviderReview`)

Doar după `ServiceRequest` `completed`; o evaluare per cerere; nota 1–5 + comentariu
text. Prestatorul nu poate modifica evaluările.

### Contract (`ServiceContract`)

Relație comercială beneficiar↔prestator (perioadă, reînnoire, locație/tip/serviciu).
Nu înlocuiește TrackedService/Inspection. Beneficiarul scrie; prestatorul citește.

### Plan & facturare (M10)

- `BillingPlan` + `CompanySubscription` + `CompanyEntitlements`
- Firmă → abonament → plan → entitlements/limits; provider de plată separat (`manual` până la checkout live)
- Gate-uri: marketplace, contracte; limite locații/servicii (server + UI)
- Companii existente: plan `legacy` (grandfather); firme noi: `free`

### Tip serviciu (`ServiceType`)

| Câmp | Descriere |
|---|---|
| `name` | Nume tip |
| `defaultRecurrenceMonths` | Periodicitate implicită |
| `defaultNotificationDays` | Zile înainte |
| `active` | Vizibil în formulare |

### Firmă / profil (`Company`, `UserProfile`)

Multi-tenant: fiecare user are un profil legat de o firmă; roluri: `admin`, `technician`, `operator`.

### Legacy (`ServiceRevision`)

Model plat vechi — compatibilitate / migrare; UI-ul folosește TrackedService + ServiceInspection.

---

## 5. Persistență și cloud

### Mod local

- SharedPreferences: clienți, tracked services, inspections (+ legacy).
- Primul launch: seed din `MockData`.

### Mod cloud

- Sursa de adevăr: Postgres + RLS pe `company_id`.
- Cont nou: **0** clienți / **0** servicii; **5 tipuri default**.
- Migrare one-time local→cloud cu flag per firmă.

---

## 6. Autentificare

Ecrane: Login, Register, Forgot password.

- Register → user Auth + trigger SQL → firmă + profil admin + tipuri default.
- După login/register reușit: `completeAuthNavigation` (tick auth + `router.refresh()` + `context.go('/')`).
- GoRouter blochează rutele business fără sesiune (când Supabase e activ).
- Logout din Setări / sidebar.

### Setări Supabase Auth recomandate (web live)

1. **Providers → Email:** Enable email provider **ON**, Allow new users to sign up **ON**.
2. **Confirm email:** OFF pentru test (SMTP built-in are limită ~2–4 emailuri/oră).
3. **URL Configuration:**
   - Site URL: `https://revizio-72h.pages.dev`
   - Redirect URLs: `https://revizio-72h.pages.dev/**`, `https://*.revizio-72h.pages.dev/**`

---

## 7. Ecrane și funcționalități

| Rută | Ecran |
|---|---|
| `/login`, `/register`, `/forgot-password` | Auth |
| `/` | Dashboard — KPI + „Necesită atenție” (filtrat pe workspace) |
| `/customers`, `/customers/:id` | Clienți + detalii (workspace prestator) |
| `/customers/:id/services/:serviceId` | Detalii serviciu pe client |
| `/locations`, `/locations/:id` | Locații firmă + servicii proprii (workspace beneficiar) |
| `/locations/:id/services/:serviceId` | Detalii serviciu pe locație (+ Prestatorul meu + Solicită + marketplace) |
| `/revisions` | Listă / filtre temporale + operaționale |
| `/calendar` | Scadențe și programări pe lună |
| `/contracts` | Contracte (beneficiar: gestionare; prestator: citire) |
| `/marketplace` | Căutare prestatori publicați (beneficiar, explicit) |
| `/marketplace/providers/:companyId` | Detaliu public prestator + Solicită serviciul (M6) |
| `/service-requests` | Cereri servicii (inbox prestator) |
| `/notifications` | Inbox alerte scadență (in-app) |
| `/settings` | Tipuri, capabilities, **Plan & facturare**, profil prestator, locații, notificări, logout |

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

**Operațional:** De contactat → Contactat → Programat → Efectuat (Anulat = terminal).

---

## 9. Navigare și layout responsive

| Lățime | Shell |
|---|---|
| &lt; 768 px | AppBar + NavigationBar jos |
| 768–1099 | NavigationRail + top bar |
| ≥ 1100 | Sidebar + top bar |

---

## 10. Schema Supabase

Pe proiect **nou**, aplică migrările **în ordine** (SQL Editor sau `psql`):

1. `20260812060000_initial_schema.sql` — `get_my_company_id` e creat **după** tabela `profiles`
2. `20260812070000_auth_onboarding.sql`
3. `20260812080000_service_types_defaults.sql`
4. `20260813060000_tracked_services_inspections.sql`
5. `20260816060000_company_capabilities_locations.sql`
6. `20260816180000_beneficiary_tracked_services.sql` — `customer_id` nullable + constraint path
7. `20260816200000_notifications.sql` — preferences + outbox + enqueue RPCs
8. `20260817080000_provider_identity.sql` — provider_profiles / services / coverage
9. `20260817120000_preferred_providers.sql` — preferred_providers + link search
10. `20260817180000_service_requests.sql` — service_requests bi-company + transition RPCs
11. `20260817200000_marketplace_discovery.sql` — marketplace search/detail RPCs
12. `20260818080000_provider_trust.sql` — provider_reviews + trust aggregates + verification foundation
13. `20260818120000_service_contracts.sql` — service_contracts bi-company + RPCs
14. `20260818180000_monetization_foundation.sql` — billing_plans + company_subscriptions + entitlements
15. `20260818200000_post_v2_stabilization.sql` — harden gates/complete/names

Detalii: [docs/SUPABASE.md](docs/SUPABASE.md).  
Validare / producție: [docs/POST_V2_VALIDATION.md](docs/POST_V2_VALIDATION.md), [docs/PRODUCTION_READINESS.md](docs/PRODUCTION_READINESS.md).

---

## 11. Deploy web

Flux:

```text
Cod Flutter → flutter build web --release --pwa-strategy=none
            → upload build/web pe Cloudflare Pages
            → app pe https://revizio-72h.pages.dev
            → Supabase (auth + date)
```

- SPA: `web/_redirects` → `/* /index.html 200`
- Cache shell: `web/_headers` (no-cache pe `index.html` / bootstrap)
- Fără service worker PWA (evită JS vechi după deploy)
- CI: `.github/workflows/deploy-cloudflare-pages.yml` (push pe `main` sau Run workflow)
- Deploy manual posibil cu Wrangler: `wrangler pages deploy build/web --project-name=revizio`

Vezi [docs/CLOUDFLARE_PAGES.md](docs/CLOUDFLARE_PAGES.md).

---

## 12. Ce nu este implementat încă

- Checkout live / Stripe (sau alt provider) — fundația M10 există; plățile automate nu
- Contracte cu semnătură electronică / PDF / facturare fiscală
- Quotes / chat / plăți externe
- SMS / WhatsApp / push complex
- Documente / Storage
- Invitații utilizatori și UI avansat de roluri
- UI dedicat deep-link reset parolă
- Dark mode, export, sync offline avansat

---

## 13. Cum rulezi proiectul

### Local (demo)

```bash
flutter pub get
flutter run -d chrome
```

### Cloud (local cu backend)

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

### Build web production

```bash
flutter build web --release --pwa-strategy=none \
  --dart-define=SUPABASE_URL=... \
  --dart-define=SUPABASE_ANON_KEY=...
```

### Verificări

```bash
flutter analyze
flutter test
```

### Git

Remote SSH recomandat: `git@github.com:ChrissStoica/revizio.git`  
(push pe workflow-uri GitHub fără scope special de PAT).

---

## Rezumat

Revizio = clienți + servicii recurente + inspecții periodice, cu calendar, filtre și tipuri pe firmă.  
**Live web** pe Cloudflare Pages, **date** în Supabase cu RLS multi-tenant. Fără `--dart-define` → demo local.
