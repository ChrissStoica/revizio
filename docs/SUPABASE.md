# Supabase — Revizio

Configurare Flutter, schema SQL, RLS, autentificare și date business
(clienți / tipuri de servicii / servicii urmărite / inspecții).

## Producție

| | |
|---|---|
| Project ref | `cmwbntyunuofokuwfevl` |
| API URL | `https://cmwbntyunuofokuwfevl.supabase.co` |
| App web | https://revizio-72h.pages.dev |
| Cheie client | doar **anon** (în CI: `SUPABASE_ANON_KEY`) |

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

Există **15** fișiere în `supabase/migrations/`. Pe un proiect Supabase **nou/gol**, rulează-le în SQL Editor **exact în această ordine**, fiecare fișier integral, așteptând succes înainte de următorul:

| # | Fișier | Ce creează / modifică |
|---|---|---|
| 1 | `20260812060000_initial_schema.sql` | Extensie `pgcrypto`, tabele `companies`, `profiles`, `customers`, `service_types`, **`service_revisions`**, helper RLS `get_my_company_id` (**creat după** `profiles`), indexuri și politici RLS multi-tenant |
| 2 | `20260812070000_auth_onboarding.sql` | Onboarding atomic la signup (trigger pe `auth.users` → company + profil admin), RPC `complete_onboarding`, blocare escaladare privilegii pe `profiles`, eliminare policy-uri deschise de insert |
| 3 | `20260812080000_service_types_defaults.sql` | `service_type_id` nullable pe `service_revisions`, seed 5 tipuri default la crearea firmei, RPC `ensure_default_service_types()` pentru firme fără tipuri |
| 4 | `20260813060000_tracked_services_inspections.sql` | Tabele **`tracked_services`** + **`service_inspections`**, RLS, indexuri, trigger-e de izolare; migrare conservatoare din `service_revisions` (tabela legacy rămâne) |
| 5 | `20260816060000_company_capabilities_locations.sql` | `companies.is_provider` / `is_beneficiary`, tabel **`locations`** + RLS + default backfill, `tracked_services.location_id`, onboarding creează locație implicită |
| 6 | `20260816180000_beneficiary_tracked_services.sql` | `tracked_services.customer_id` nullable, check owner path, isolation trigger, index `(company_id, location_id)` |
| 7 | `20260816200000_notifications.sql` | `notification_preferences` + `notification_outbox`, RLS, enqueue/claim RPCs (service role), mark-read |
| 8 | `20260817080000_provider_identity.sql` | `provider_profiles` + `provider_services` + `provider_coverage`, RLS privat, publish-ready trigger |
| 9 | `20260817120000_preferred_providers.sql` | `preferred_providers` bi-company, RLS parties, `search_providers_for_link` |
| 10 | `20260817180000_service_requests.sql` | `service_requests` bi-company, RLS SELECT parties, transition RPCs, sync completed |
| 11 | `20260817200000_marketplace_discovery.sql` | `normalize_marketplace_text`, `search_marketplace_providers`, `get_marketplace_provider_detail` |
| 12 | `20260818080000_provider_trust.sql` | `provider_reviews`, certifications, verification_status, trust RPCs, marketplace aggregates |
| 13 | `20260818120000_service_contracts.sql` | `service_contracts` bi-company, RLS SELECT parties, create/update/activate/terminate RPCs |
| 14 | `20260818180000_monetization_foundation.sql` | `billing_plans`, `company_subscriptions`, entitlements helpers, usage limits, gates pe marketplace/contracts, `admin_set_company_plan` |
| 15 | `20260818200000_post_v2_stabilization.sql` | Gate marketplace detail, sync contracte scoped, complete inspection atomic, related company names, security harden |

**Important:** migrarea 3/4 presupune schema din migrările anterioare. Dacă rulezi doar migrarea 3 pe o bază goală:

```text
ERROR: 42P01: relation "public.service_revisions" does not exist
```

### Siguranță la rulare manuală

- **Proiect nou/gol:** da — cele 15 migrări, în ordine, sunt sigure.
- **Proiect existent** (deja cu migrările 1–14): rulează **doar migrarea 15**.
- **Proiect existent** (1–13): rulează **14**, apoi **15**.
- **Re-rulare după succes:** nu pentru `create table` (migrările 1, 4, 5, 7, 8, 9, 10, 12, 13, 14).

### Dependențe între migrări

```text
1 initial_schema
    → tabele + RLS + get_my_company_id
2 auth_onboarding
    → trigger auth.users + create_company_and_admin_profile
3 service_types_defaults
    → ALTER service_revisions + seed tipuri
4 tracked_services_inspections
    → tracked_services + service_inspections + copy din service_revisions
5 company_capabilities_locations
    → is_provider/is_beneficiary + locations + location_id backfill
6 beneficiary_tracked_services
    → customer_id nullable + owner path check
7 notifications
    → preferences + outbox + enqueue RPCs
8 provider_identity
    → provider_profiles + provider_services + provider_coverage
9 preferred_providers
    → preferred_providers + search_providers_for_link
10 service_requests
    → service_requests + transition RPCs + completed sync
11 marketplace_discovery
    → normalize_marketplace_text + search/detail RPCs
12 provider_trust
    → provider_reviews + certifications + verification_status + aggregates
13 service_contracts
    → service_contracts + beneficiary write RPCs + expire sync
14 monetization_foundation
    → billing_plans + company_subscriptions + entitlement gates + usage triggers
15 post_v2_stabilization
    → marketplace detail gate + scoped expiry sync + complete_service_inspection + related names
```

### Migrarea 4 — ce face cu datele existente

Conservatoare, fără ștergerea `service_revisions`:

1. Creează `tracked_services` (un rând per `service_revisions`, **același `id`**).
2. Dacă `last_inspection_date < next_inspection_date`, adaugă o inspecție `completed` pentru ciclul anterior.
3. Adaugă inspecția curentă cu `due_date = next_inspection_date` și status:
   - `cancelled` / `completed` din `operational_status`
   - altfel `contacted` dacă `contacted = true`
   - altfel `to_contact`
4. **Nu** inventează `scheduled_date` din scadență.
5. `notification_days` vine din `service_types.default_notification_days` (fallback 30).

---

## Model: TrackedService + ServiceInspection

### `tracked_services` (serviciu recurent)

Câmpuri: `company_id`, `customer_id` (nullable — null = obligație proprie),
`location_id`, `service_type_id`, `title`, `location` (detaliu site),
`recurrence_months`, `notification_days`, `notes`, `active`, timestamps.

Constraint: cel puțin unul dintre `customer_id` sau `location_id` trebuie setat.

### `service_inspections` (execuție / istoric)

Câmpuri: `company_id`, `tracked_service_id`, `due_date`, `scheduled_date`,
`completed_date`, `status`, `contacted_at`, `contact_notes`, `notes`, timestamps.

**Status operațional** (`status`):

| DB | UI |
|---|---|
| `to_contact` | De contactat |
| `contacted` | Contactat |
| `scheduled` | Programat |
| `completed` | Efectuat |
| `cancelled` | Anulat |

**Status temporal** (calculat în app pe `due_date`): `expired` / `urgent` / `soon` / `upcoming` / `active`.

Nu se amestecă cele două.

### Flux operațional

```text
to_contact → contacted → scheduled → completed
                                   ↘ creează automat o nouă inspecție to_contact
                                     cu due_date = completed_date + recurrence_months
```

Inspecția veche **rămâne** în istoric (`completed`). Nu se suprascrie.

### RLS

Ambele tabele noi folosesc `company_id = public.get_my_company_id()` pe
select/insert/update/delete. Trigger-ele verifică alinierea cu customer /
tracked_service / service_type.

---

## Pași manuali Dashboard (după SQL)

1. Copiază `SUPABASE_URL` + `SUPABASE_ANON_KEY` (anon, **nu** service_role)
2. Rulează cele **15** migrations, în ordine (sau doar #15 dacă 1–14 există)
3. Authentication → Providers → **Email**
   - Enable email provider: ON
   - Allow new users to sign up: ON
   - Confirm email: OFF pentru test (SMTP built-in e limitat)
4. Authentication → URL Configuration
   - Site URL live: `https://revizio-72h.pages.dev`
   - Redirect: `https://revizio-72h.pages.dev/**`, `https://*.revizio-72h.pages.dev/**`
5. Verifică RLS **On** pe tabele (inclusiv `tracked_services`, `service_inspections`, `notification_*`)
6. (Notificări email) Deploy Edge Functions + secrets — vezi [supabase/functions/README.md](../supabase/functions/README.md)
7. Rulează app-ul cu `--dart-define=...` sau folosește site-ul live

### Note Auth

- După login/register, app-ul face `GoRouter.refresh()` + navigare la `/` (nu e nevoie de refresh manual pe build-ul curent).
- SMTP free Supabase: ~2–4 emailuri/oră — pentru mailuri reale configurează SMTP custom.
- Register pe email deja existent → „Există deja un cont… Folosește Autentifică-te”.

---

## Autentificare

- Register → firmă + profil admin + tipuri default (migrările 2–3).
- GoRouter blochează rutele business fără sesiune (când Supabase e configurat).
- Navigare post-auth: `lib/features/auth/auth_navigation.dart`.
- Logout din Setări / sidebar.
- Deploy web: [CLOUDFLARE_PAGES.md](CLOUDFLARE_PAGES.md).

---

## Date business

Sursa principală când user-ul e autentificat: **Supabase**.

- CRUD clienți via `CustomersRepository`
- Servicii urmărite via `TrackedServicesRepository`
- Inspecții via `ServiceInspectionsRepository`
- `company_id` vine din profilul curent (nu din UI)
- Ștergerea unui client / tracked service cascadează inspecțiile
- Cont nou = **0** clienți / **0** servicii (fără seed cloud de demo)
- Tabela `service_revisions` rămâne pentru compatibilitate; UI-ul folosește noul model

### Migrare one-time din SharedPreferences

La primul login pe o firmă fără date cloud, dacă există date locale:

1. Importă clienții, apoi tracked services + inspections (remap id-uri)
2. Dacă există doar chei legacy `revizio_revisions`, le convertește local înainte de import
3. Marchează `revizio_cloud_migrated_v1_<companyId>`
4. La eșec parțial **nu** marchează succesul

---

## Tipuri de servicii

- CRUD în **Setări → Tipuri de servicii**
- Formularul de serviciu urmărit folosește tipurile **active**
- Ștergerea e blocată dacă tipul e folosit în `tracked_services` sau legacy `service_revisions`
- Cont nou: **5 tipuri default** per firmă

---

## Ce nu e inclus încă

Push complex / SMS / WhatsApp, Storage/documente, invitații utilizatori, plăți.
Marketplace / preferred providers / service requests.

---

## Notificări (M3)

- Preferințe firmă: **Setări → Notificări** (`notification_preferences`)
- Inbox: `/notifications` (canal `in_app` din `notification_outbox`)
- Enqueue server: RPC `enqueue_due_notifications` (service role) — idempotent pe
  `inspection_id:kind:channel`
- Email: Edge Function `process-notification-outbox` + **Resend**
  (`RESEND_API_KEY`). Fără secret, statusul rămâne `failed` (nu se simulează succes).
- Recipient email: `companies.email`
- Praguri: `approaching` / `urgent` / `expired`; lead din
  `tracked_services.notification_days` (sau override în preferințe)

---

## Identitate prestator (M4)

- Tabele: `provider_profiles` (1:1 company), `provider_services`, `provider_coverage`
- UI: **Setări → Profil prestator** (doar dacă `is_provider`)
- `provider_services.service_type_id` opțional → catalogul firmei (`service_types`)
- Tarifare: `fixed` / `from` / `quote` (+ `price_amount` când e cazul)
- `is_published` = pregătire (nume + ≥1 serviciu activ); **nu** înseamnă listare publică
- RLS: doar firma proprie (descoperirea publică rămâne pentru M7)
- Cloud-only în practică; modul local afișează mesaj, fără crash

---

## Prestatori preferați (M5)

- Tabel: `preferred_providers`
  - `beneficiary_company_id`, `provider_company_id`
  - `beneficiary_service_type_id` (tipul din catalogul **beneficiarului**)
  - `location_id` opțional (preferință pe locație; fallback fără locație)
- RLS: SELECT pentru ambele părți; INSERT/UPDATE/DELETE doar beneficiarul
- Fără self-link; provider trebuie `is_provider` + `provider_profiles`
- Căutare controlată: RPC `search_providers_for_link` (nume/CUI, câmpuri minime)
- UI: detalii serviciu → **Prestatorul meu** (nu creează cereri / programări)
- Nu este marketplace

---

## Cereri de serviciu (M6)

- Tabel: `service_requests`
  - `beneficiary_company_id`, `provider_company_id` (fără `company_id` unic)
  - `tracked_service_id`, `service_inspection_id` (obligație + inspecție beneficiar)
  - `requested_at` / `proposed_at`, mesaje, `service_title` denormalizat
  - status: `sent` | `accepted` | `rejected` | `reschedule_proposed` | `cancelled` | `completed`
- Unic activ: `(service_inspection_id, provider_company_id)` pentru `sent` / `reschedule_proposed` / `accepted`
- După `rejected` / `cancelled` / `completed` se poate crea o cerere nouă
- RLS: SELECT doar pentru cele două părți; fără INSERT/UPDATE/DELETE din client
- RPC (SECURITY DEFINER + party checks):
  - `create_service_request` (beneficiar)
  - `accept_service_request` (prestator din `sent`, sau beneficiar din `reschedule_proposed`)
  - `reject_service_request` / `propose_service_request_date` (prestator)
  - `cancel_service_request` (beneficiar)
- Accept → `service_inspections.scheduled_date` + status `scheduled` pe inspecția **beneficiarului**
- Completare inspecție → trigger marchează cererea `accepted` ca `completed`
- Nu creează rând `customers` la prestator
- Cloud-only în UI; local afișează indisponibil

---

## Marketplace (M7)

- Fără tabele noi de identitate — reutilizează M4 (`provider_profiles` / `provider_services` / `provider_coverage`)
- RLS own-company pe tabelele provider **neschimbat**
- Descoperire doar prin RPC:
  - `normalize_marketplace_text` — diacritice RO → ascii
  - `search_marketplace_providers(service, city, name, limit)` — doar `is_published` + ≥1 ofertă activă
  - `get_marketplace_provider_detail(company_id)` — câmpuri publice + offerings + coverage
- Potrivire serviciu: titlu/descriere ofertă (nu `service_type_id` cross-tenant)
- Filtru oraș: coverage city/county, `coverage_summary`, sau `companies.city`
  - fără filtru oraș → includ și „acoperire nespecificată”
  - cu filtru → exclud fără semnal geo potrivit
- Disponibilitate: **nu** e modelată; data se negociază în M6
- UI: **Caută alt prestator** / **Găsește prestator** → `/marketplace` → detaliu → **Solicită serviciul** (M6)
- Nu setează automat Preferred Provider
- Cloud-only

---

## Încredere / evaluări (M8)

- Tabel: `provider_reviews`
  - `service_request_id` unic; `beneficiary_company_id` + `provider_company_id`
  - `overall_rating` 1–5; `comment_text` ≤ 2000
  - doar pe cereri `completed`; fără self-review
- RLS: SELECT pentru părți; create/update doar via RPC
- RPC: `create_provider_review`, `update_provider_review` (beneficiar), `get_provider_trust_aggregate`, `list_provider_reviews_public`
- Marketplace search/detail: `review_count` + `average_rating` (null când 0)
- `provider_profiles.verification_status`: unverified/pending/verified/rejected — verified doar service_role
- `provider_certifications`: declarate de prestator (`claimed`); nu = badge verificat
- Fără delete pe review; fără ranking; cloud-only în UI

---

## Contracte (M9)

- Tabel: `service_contracts`
  - `beneficiary_company_id`, `provider_company_id`
  - `location_id`, `beneficiary_service_type_id`, `tracked_service_id` (opționale)
  - `title`, `reference_code`, `start_date`, `end_date`
  - `renewal_mode` (`none`/`manual`/`automatic`) + `renewal_months`
  - status: `draft` | `active` | `expired` | `terminated`
- Unic draft/active pe scop (beneficiar+prestator+tip+locație+tracked service)
- RLS: SELECT pentru părți; scriere doar via RPC
- RPC: `create_service_contract`, `update_service_contract`, `activate_service_contract`, `terminate_service_contract`, `sync_expired_service_contracts`
- Nu creează ServiceRequest; nu modifică PreferredProvider; nu e DocuSign
- Cloud-only în UI

---

## Monetizare (M10)

- Tabele: `billing_plans`, `company_subscriptions` (1:1 pe `company_id`)
- Planuri seed: `legacy` (privat, grandfather), `free`, `starter`, `pro`, `business`
- Entitlements JSON: `can_use_marketplace`, `can_use_contracts`, `can_use_provider_profile`, `max_locations`, `max_tracked_services`, `max_users` (`-1` = nelimitat)
- RLS: SELECT pe planuri (authenticated); SELECT subscription doar firma proprie; **fără** INSERT/UPDATE/DELETE client
- RPC: `ensure_my_company_subscription`, `get_my_usage_counts`, `get_company_entitlements`, `company_has_entitlement`, `company_entitlement_limit`
- Trusted write: `admin_set_company_plan` — **doar service_role** (nu e granted la `authenticated`)
- Gate-uri server: `search_marketplace_providers`, `create_service_contract`; trigger pe insert `locations` / `tracked_services`
- Provider facturare: `manual` (activ) + câmpuri placeholder Stripe/LemonSqueezy/Paddle — **fără checkout live**
- UI: Setări → Plan & facturare; CTA „Contactează-ne / Upgrade disponibil în curând”

---

## Post-V2 stabilization (#15)

- Gate `get_marketplace_provider_detail` cu `can_use_marketplace`
- `sync_expired_service_contracts` doar pe contractele unde caller e parte
- `complete_service_inspection` atomic + index unic pe inspecție open
- `get_related_company_summaries` pentru nume UI (fără UUID)
- `ensure_notification_preferences(uuid)` doar `service_role`
- `GRANT admin_set_company_plan` → `service_role`
- Entitlement helpers: authenticated doar pe firma proprie
- `accept_service_request`: schedule trebuie să aplice; un singur `accepted` per inspecție

