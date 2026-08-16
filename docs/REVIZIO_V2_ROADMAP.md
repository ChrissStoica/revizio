# Revizio V2 — Development Roadmap

**Source of truth** for Revizio V2 development.  
When starting work, say: *„Implement NEXT MILESTONE from `docs/REVIZIO_V2_ROADMAP.md`”*.

| | |
|---|---|
| **V2 PRODUCT ROADMAP** | **COMPLETE** (M0–M10; M2 remains incremental debt) |
| **CURRENT PHASE** | **POST-V2 VALIDATION** — production readiness + real provider/beneficiary testing |
| **CURRENT STATUS** | M10 Monetization DONE at `cc6ddd2`; post-V2 stabilization migration **#15** + checklists |
| **Checklists** | [POST_V2_VALIDATION.md](POST_V2_VALIDATION.md) · [PRODUCTION_READINESS.md](PRODUCTION_READINESS.md) |
| **Branch reference** | `cursor/operational-workflow-3472` |
| **Live web** | https://revizio-72h.pages.dev |
| **Do not start** | M11 or new product feature milestones |

> **Note:** M2 (State cleanup) remains `PLANNED` (incremental) during validation; it is **not** a product milestone.

---

## CURRENT STATUS (detail)

### What works today (post-M10)

- Multi-tenant SaaS for **service providers**: customers → tracked services → inspections.
- **Beneficiary workspace**: own locations → own tracked services → dues / calendar / complete → next due.
- Workspace switcher when company is both provider and beneficiary.
- Operational workflow: `to_contact → contacted → scheduled → completed` → auto next due.
- Company flags `is_provider` / `is_beneficiary` (Settings).
- First-class `locations` + `tracked_services.location_id`.
- **Notifications / Provider identity / Preferred / Requests / Marketplace / Trust / Contracts** as in M3–M9.
- **Monetization foundation (M10):** DB-backed `billing_plans` + `company_subscriptions`; `CompanyEntitlements`; Settings → Plan & facturare; manual/admin plan assignment; proof gates on marketplace + contracts; server triggers for location/tracked-service limits.
- Auth, RLS, Cloudflare Pages, local fallback (demo entitlements without cloud subscription rows).

### What does **not** work yet / deferred

- Live payment checkout (Stripe/LemonSqueezy/etc.) — provider not selected.
- Invoices / VAT / commissions / lead fees / sponsored ranking.
- Migrations `#5`–`#14` must be **applied on live Supabase** if not already.
- Contract expiration outbox alerts deferred.
- No admin console UI (plan changes via `admin_set_company_plan` service_role).

### CURRENT PHASE — POST-V2 VALIDATION

1. Apply migrations **#5–#15** on live (see [PRODUCTION_READINESS.md](PRODUCTION_READINESS.md)).
2. Run [POST_V2_VALIDATION.md](POST_V2_VALIDATION.md) with real providers/beneficiaries.
3. Gather feedback; fix bugs only.
4. Validate monetization hypothesis; then pick a billing provider if charging makes sense.
5. Optional: incremental M2 state cleanup when files hurt.

**Do not invent M11.**

---

# 1. Current application state

## 1.1 CORE EXISTENT (pre-V2 product)

| Area | Status | Notes (code) |
|---|---|---|
| Auth | Live | Supabase Auth; register → company + admin profile; `auth_navigation` + GoRouter refresh |
| Company | Live | `companies`; tenant root |
| UserProfile / UserRole | Live | `profiles`; roles `admin` / `technician` / `operator` — **stored, not enforced** in UI/RLS |
| Customer | Live | Provider CRM; `customers.company_id` = owning provider |
| ServiceType | Live | Per-company catalog; Settings CRUD |
| TrackedService | Live | Recurring obligation; tied to `customer_id` |
| ServiceInspection | Live | Due / schedule / complete / history |
| Dashboard | Live | KPIs + attention list |
| Calendar | Live | Due / scheduled events |
| Operational workflow | Live | Contact → schedule → complete → next inspection |
| Supabase | Live | Auth + Postgres |
| RLS | Live | `company_id = get_my_company_id()` on business tables |
| Cloudflare Pages | Live | `https://revizio-72h.pages.dev` |
| Local fallback | Live | SharedPreferences when no `--dart-define` |

Domain chain (provider):

```text
Company → Customer → TrackedService → ServiceInspection
```

## 1.2 V2 FOUNDATION — IMPLEMENTAT (`cab560a`) — **DONE**

Commit: `cab560a` — *Add company capabilities and first-class locations foundation.*

| Item | Status |
|---|---|
| `companies.is_provider` | DONE |
| `companies.is_beneficiary` | DONE |
| Table `locations` | DONE |
| RLS on `locations` | DONE |
| Default location per company | DONE |
| Backfill locations + `location_id` | DONE |
| `tracked_services.location_id` | DONE |
| Model `CompanyLocation` | DONE |
| `LocationsRepository` | DONE |
| `locationsProvider` | DONE |
| Settings → Tip firmă | DONE |
| Settings → Locații CRUD | DONE |
| Location picker on add TrackedService | DONE |
| Compatibility: `location` text = site detail | DONE |

**Migration (must apply on live DB):**

`supabase/migrations/20260816060000_company_capabilities_locations.sql`

If this SQL has not been run on the production Supabase project, cloud location features will fail until it is applied (SQL Editor / `psql`), in order after migrations 1–4.

**Explicitly not in Foundation:** beneficiary nav, nullable `customer_id`, marketplace, notifications.

---

# 2. Architectural principles (mandatory)

Any future feature **must** respect these rules.

### Company capabilities ≠ User roles

| Layer | Values | Meaning |
|---|---|---|
| **Company** | `is_provider`, `is_beneficiary` | What the **firm** can do on the platform |
| **User** | `admin`, `technician`, `operator` | What a **person** can do inside the firm |

A company may be provider-only, beneficiary-only, or both.  
**Never** encode beneficiary/provider as `UserRole`.

### Customer ≠ Company

- `Customer` = private CRM record of a **provider**.
- `Company` = platform identity of a firm.
- Future: optional `customers.linked_company_id` (nullable, explicit claim/link only).
- **No auto-merge** when a CRM customer registers as a Company.

### TrackedService + ServiceInspection remain the core

| Concept | Model |
|---|---|
| Recurring obligation / service | `TrackedService` |
| Due date + execution + cycle history | `ServiceInspection` |

Do **not** invent a parallel `Revision` entity without a strong, documented reason.

### Marketplace is a later layer

Order:

```text
core → beneficiary → provider identity → preferred provider → service request → marketplace
```

Marketplace must not become the foundation of the app.

### Existing commercial relationships first

Default path:

```text
Service need → PreferredProvider
```

Marketplace only via explicit action: **„Caută alt prestator”**.

### Provider workflow backward compatibility

Existing providers must keep: Customers → TrackedServices → Inspections → Calendar → Dashboard without forced migration to beneficiary UX.

---

# 3. Roadmap milestones

## Dependency map

```text
M0 V2 Foundation ✅
        │
        ▼
M1 Beneficiary Mode ✅
        │
        ├──────────────────┐
        ▼                  ▼
M2 State cleanup       M3 Notifications ✅
 (incremental)
        │
        └────────┬─────────┘
                 │
                 ▼
        M4 Provider Identity ✅
                 │
                 ▼
        M5 Preferred Providers ✅
                 │
                 ▼
        M6 Service Requests ✅
                 │
                 ▼
        M7 Marketplace ✅
                 │
                 ▼
        M8 Trust ✅
                 │
                 ▼
        M9 Contracts ✅
                 │
                 ▼
        M10 Monetization ✅  ← V2 complete; next = validation
```

Parallel note: **M3 Notifications** can start once M1 ships a stable due-date owner; it does not require marketplace. **M2** should be done *incrementally during/after M1*, not as a blocking rewrite before M1.

---

## MILESTONE 0 — V2 Foundation

### Status

`DONE` (`cab560a`)

### Product goal

Prepare domain for dual company faces (provider/beneficiary) and multi-site companies without breaking provider CRM.

### User value

Admins can mark firm type and manage company locations; services can reference a firm location while keeping site detail text.

### Dependencies

None (base).

### Domain changes

`Company` flags; `CompanyLocation`; `TrackedService.locationId`.

### Database changes

See migration `20260816060000_company_capabilities_locations.sql`.

### RLS / Security

Own-company on `locations`; location isolation on tracked services.

### Repository / Riverpod / UI / Routing

As shipped in `cab560a` (locations repo/provider, Settings sections, picker).

### Migration strategy

Additive backfill; keep `location` text.

### Backward compatibility

Provider flow unchanged.

### Tests

`test/capabilities_locations_test.dart` + regressions.

### Acceptance criteria

Met in `cab560a` (analyze/test green; Settings + picker; default location).

### Explicitly NOT in this milestone

Beneficiary mode, marketplace, notifications.

---

## MILESTONE 1 — Beneficiary Mode Foundation

### Status

`DONE`

### Product goal

A beneficiary company knows **what** must be checked and **when**, on **which site**, without acting as a service provider CRM.

### User value

Beneficiary: own locations → own tracked services → due dates / calendar / complete cycle.  
Provider: unchanged CRM for clients.

### Dependencies

- **Requires:** M0 DONE  
- **Does not require:** M4–M10  
- **Should coordinate with:** light M2 splits as needed (workspace mode)

### Domain changes

- `TrackedService.customerId` → **nullable** (provider services keep customer; beneficiary rows omit or null).
- Ownership: `tracked_services.company_id` = firm that **owns** the obligation (beneficiary self-tracking OR provider tracking a client).
- Optional: `ownership_kind` / derive from `customer_id IS NULL` vs not.
- Workspace preference: `beneficiary` | `provider` (session or profile preference), gated by company capabilities.
- Reuse `ServiceInspection` unchanged for cycle logic.

### Database changes

- `ALTER tracked_services.customer_id DROP NOT NULL` (after app supports null).
- Relax / update `enforce_tracked_service_company_isolation` for null customer (still enforce location/type company match).
- Check constraint: provider path requires `customer_id`; beneficiary path requires `location_id` (enforce in app first, then DB).
- Indexes: `(company_id, location_id)`, open inspections unchanged.
- **No** marketplace tables.

### RLS / Security

Still single-tenant own-company on tracked services / inspections.  
No bi-company yet.  
Capabilities gate **UI creation**, not a substitute for RLS.

### Repository changes

- `TrackedServicesRepository`: create/list without customer; filter by location.
- `ServiceInspectionsRepository`: unchanged complete semantics.
- Possibly `BeneficiaryServicesRepository` thin wrapper — only if it clarifies ownership; prefer extending existing repos.

### Riverpod / State

- `workspaceModeProvider` (beneficiary | provider).
- Split or filter overviews: provider overviews (with customer) vs beneficiary (with location).
- Avoid stuffing both modes blindly into one undifferentiated list without labels.

### UI / UX

- If `is_beneficiary`: nav items e.g. **Locațiile mele**, **Scadențele mele** (or mode switch in shell).
- Location detail → list/add own tracked services (no customer picker).
- Beneficiary dashboard: due soon / expired for **own** services.
- Beneficiary calendar: own dues/schedules.
- If provider-only: keep current **Clienți** UX.
- If both: switcher; default to last used / provider if historically provider.

### Routing

Examples (final paths may vary slightly):

- `/locations` (may already be Settings-only — elevate if needed)
- `/locations/:id`
- `/locations/:id/services/:serviceId` **or** reuse service detail without customer in path
- Keep `/customers/...` for provider mode

### Migration strategy

1. Deploy app that tolerates null `customer_id` in models **before** or **with** DB alter.
2. Alter DB nullable.
3. Existing rows: always have `customer_id` — no backfill destructive.
4. New beneficiary services: `customer_id` null + `location_id` set.

### Backward compatibility

- Provider create path still requires customer.
- Do not force providers to use beneficiary screens.
- `location` text remains site detail.

### Tests

- Create beneficiary service without customer → inspection → complete → next due.
- Provider create with customer still works.
- Isolation: cannot attach another company’s location.
- Workspace gating: beneficiary-only cannot open customer CRM (or empty/disabled).
- Regression: operational workflow + capabilities/locations tests.

### Acceptance criteria

- [x] Company with `is_beneficiary=true` can add a tracked service on a location **without** a Customer.
- [x] Due dates appear on beneficiary dashboard/calendar.
- [x] Complete generates next `ServiceInspection`.
- [x] Provider-only companies retain previous UX and data.
- [x] Mixed companies can switch workspace without data loss.
- [x] No marketplace / preferred / notifications engine.
- [x] Migration in repo; analyze + tests green (**apply SQL on live Supabase**).

### Delivery notes

- SQL: `supabase/migrations/20260816180000_beneficiary_tracked_services.sql`
- Workspace: `lib/providers/workspace_providers.dart`
- Routes: `/locations`, `/locations/:id`, `/locations/:id/services/:serviceId`
- Tests: `test/beneficiary_mode_test.dart`

### Explicitly NOT in this milestone

- Preferred providers, service requests, marketplace  
- Notifications engine (M3)  
- Provider public profile (M4)  
- Monetization  
- Dropping `ServiceRevision`  
- Full AppState rewrite (only minimal splits — see M2)

---

## MILESTONE 2 — State / Domain Cleanup

### Status

`PLANNED` (incremental; **do not block** M1 start)

### Product goal

Reduce risk of bugs as dual workspace grows, without a general rewrite.

### User value

More reliable app; faster feature work later.

### Dependencies

Best done **during/after early M1**. Not a prerequisite gate if M1 can filter lists in `AppStateNotifier` first.

### Domain changes

None required for product concepts.

### Database changes

None.

### RLS / Security

N/A.

### Repository changes

Keep repositories as source of cloud I/O; avoid new god-objects.

### Riverpod / State

Split gradually from `AppStateNotifier`:

- locations (already separate provider)  
- inspections / tracked services notifiers if dual-mode becomes painful  
- company/workspace providers  

**Rule:** extract only when a file/PR needs it — no big-bang.

### UI / UX / Routing

No user-facing redesign.

### Migration strategy

N/A.

### Backward compatibility

Same screens; same providers names where possible.

### Tests

Provider unit tests for extracted notifiers; widget smoke for dashboard.

### Acceptance criteria

- [ ] Dual-mode state is readable without a single 700+ line mutation surface for all domains (target, not dogma).
- [ ] No behavior regression on provider workflow.

### Explicitly NOT in this milestone

Rewrite of go_router, redesign, new domain tables.

---

## MILESTONE 3 — Notifications / Retention

### Status

`DONE`

### Product goal

Revizio prevents missed due dates (retention / money protection).

### User value

Beneficiary and provider get timely alerts before expiry.

### Dependencies

**Requires usable due ownership from M1** (or provider-only dues already exist — can ship provider notifications earlier, but beneficiary must be covered once M1 exists). Prefer after M1 acceptance.

### Domain changes

Notification preference per company/user; notification event / outbox records.

### Database changes

- `notification_preferences` (company_id / user_id, channels, lead days)  
- `notification_outbox` (target, payload, status, idempotency key, attempts)  
- Indexes on status + scheduled_for  

### RLS / Security

Private to company; send path via Edge Function / service role **server-side only**.

### Repository changes

Preferences repo; outbox writer (client may only read status).

### Riverpod / State

Prefs provider; optional in-app inbox later.

### UI / UX

Settings: enable email; days-before thresholds (reuse `notification_days` on service).  
Simple in-app list optional in same milestone if cheap.

### Routing

Settings subsection or `/settings/notifications`.

### Migration strategy

Additive tables; default prefs from existing `notification_days`.

### Backward compatibility

No change to inspection workflow.

### Tests

Idempotency key uniqueness; threshold selection; no duplicate send on retry.

### Acceptance criteria

- [x] Email (or configured channel) fires for open inspections within threshold.
- [x] Retry/idempotent outbox.
- [x] Preferences respected.
- [x] No SMS/WhatsApp/complex push required.

### Delivery notes

- SQL: `supabase/migrations/20260816200000_notifications.sql`
- Edge: `supabase/functions/enqueue-due-notifications`, `process-notification-outbox`
- Core selection: `lib/core/notifications/notification_selection.dart`
- Settings + inbox: `/settings` (Notificări), `/notifications`
- Tests: `test/notifications_test.dart`
- Email requires live secrets (`RESEND_API_KEY`, cron secret); without them email rows fail honestly.

### Explicitly NOT in this milestone

SMS, WhatsApp, marketing blasts, AI messaging.

---

## MILESTONE 4 — Provider Identity

### Status

`DONE`

### Product goal

A provider can represent **who they are** and **what they offer** for later matching — still private/semi-private.

### User value

Provider prepares catalog; platform can later match without CRM hacks.

### Dependencies

M0; useful after M1 so beneficiaries exist as counterparties later. Can start in parallel with M3.

### Domain changes

`ProviderProfile`, `ProviderService` (links to service types / offered names), optional coverage zones, pricing mode (`fixed` / `from` / `quote`).

### Database changes

- `provider_profiles` (1:1 company)  
- `provider_services`  
- Optional `provider_coverage`  
- `is_published` boolean default false  

### RLS / Security

Owner write; public read **only** when published (or still private until M7).

### Repository / Riverpod / UI / Routing

Settings or `/provider/profile`; no discovery UI.

### Migration strategy

Additive; existing companies get empty profile on demand.

### Backward compatibility

Providers who ignore profile keep using CRM.

### Tests

Profile CRUD; cannot publish invalid empty catalog (business rule).

### Acceptance criteria

- [x] Provider can save profile + offered services + pricing hints.  
- [x] Not discoverable unless explicitly allowed later (M7).

### Delivery notes

- SQL: `supabase/migrations/20260817080000_provider_identity.sql`
- ADR: reuse company `service_types` via optional `provider_services.service_type_id`; free-text `title` always required; global taxonomy deferred.
- RLS: **private** own-company only (no public SELECT yet).
- UI: Settings → Profil prestator (hidden for beneficiary-only / local mode message).
- Publish gate: provider flag + usable name + ≥1 active offering (app + DB trigger).
- Tests: `test/provider_identity_test.dart`

### Explicitly NOT in this milestone

Search, marketplace listing feed, ratings.

---

## MILESTONE 5 — Preferred Providers

### Status

`DONE`

### Product goal

Protect existing commercial relationships: Location + ServiceType → preferred provider company.

### User value

Beneficiary defaults to **their** electrician/PRAM firm; no competitor spam.

### Dependencies

M1 (beneficiary ownership) + M4 (provider identity recommended).

### Domain changes

`PreferredProvider` relation between two companies (+ location?, service type key).

### Database changes

- `preferred_providers`  
  - `beneficiary_company_id`, `provider_company_id`  
  - `location_id` nullable, `service_type_id` or stable service key  
  - unique constraint per scope  

### RLS / Security

Either company can `SELECT`; writes by beneficiary (and maybe provider accept).  
No public read.

### Repository / Riverpod / UI / Routing

On location/service: „Prestatorul meu”; invite/link flow (manual company id / code — define in implementation plan).

### Migration strategy

Additive; no change to TrackedService required initially (preference is lookup at request time).

### Backward compatibility

Providers without links unchanged.

### Tests

RLS both sides; uniqueness; beneficiary cannot set preferred to self unless mixed (define rule).

### Acceptance criteria

- [x] Beneficiary sets preferred provider for a service/location.  
- [x] UI defaults to preferred path; no automatic competitor list.

### Delivery notes

- SQL: `supabase/migrations/20260817120000_preferred_providers.sql`
- Column `beneficiary_service_type_id` = **beneficiary** tenant `service_types` (ADR-009).
- Self-link **blocked** (ADR-010).
- Link search: `search_providers_for_link` (minimal fields; requires provider profile; `is_published` not required).
- UI: tracked service detail → „Prestatorul meu” (beneficiary / own obligation).
- No service request / schedule side effects.
- Tests: `test/preferred_providers_test.dart`

### Explicitly NOT in this milestone

Open marketplace search; quotes; payments.

---

## MILESTONE 6 — Service Requests

### Status

`DONE`

### Product goal

North Star middle: schedule work with a provider (usually preferred).

### User value

Beneficiary requests; provider accepts/rejects/proposes date → appointment → completion feeds inspection cycle.

### Dependencies

M5 strongly recommended; M1 required; M4 recommended.

### Domain changes

`ServiceRequest` links to beneficiary-owned `TrackedService` + open `ServiceInspection`.  
No Quote entity. No Appointment table — reuse `ServiceInspection.scheduled_date`.

### Database changes

- Migration `#10` `20260817180000_service_requests.sql`
- `service_requests` with **`beneficiary_company_id` + `provider_company_id`** (not single `company_id`)
- status machine: `sent` / `accepted` / `rejected` / `reschedule_proposed` / `cancelled` / `completed`
- FKs to location, tracked_service, service_inspection, optional beneficiary service type
- Unique active: `(service_inspection_id, provider_company_id)` where status in (`sent`,`reschedule_proposed`,`accepted`)
- RPCs: `create_service_request`, `accept_service_request`, `reject_service_request`, `propose_service_request_date`, `cancel_service_request`
- Trigger: inspection `completed` → request `completed` (accepted only)

### RLS / Security

`SELECT` where `auth company IN (beneficiary, provider)`.  
No client INSERT/UPDATE/DELETE — transitions only via SECURITY DEFINER RPCs with party checks.  
**Critical:** never use only one `company_id` for this entity.

### Repository / Riverpod / UI / Routing

Beneficiary: **Solicită serviciul** on tracked service detail (preferred provider required in UI).  
Provider: inbox `/service-requests` (**Cereri**).  
On accept: set beneficiary `ServiceInspection.scheduled_date` + status `scheduled`.

### Migration strategy

Additive. Provider CRM scheduling (mark contacted/schedule) remains valid without requests.

### Backward compatibility

Provider CRM scheduling remains valid without requests.

### Tests

`test/service_requests_test.dart` — status machine, serialization, active duplicate helper.  
Regression suite green (`flutter analyze` / `flutter test`).

### Acceptance criteria

- [x] End-to-end request → accept → scheduled inspection → complete → next due (complete sync via trigger).  
- [x] Cross-tenant model: two-party FKs + RLS SELECT parties + RPC checks (third party denied by design).  
- [x] Duplicate active request prevented.  
- [x] Local mode does not crash (cloud-only messaging).

### Explicitly NOT in this milestone

Open discovery marketplace; payments; chat; automatic Customer CRM create; outbox email for request events.

---

## MILESTONE 7 — Marketplace

### Status

`DONE`

### Product goal

Find providers when beneficiary **explicitly** searches beyond preferred.

### User value

Choice when no preferred / wants alternative.

### Dependencies

M4 + M6; preferred (M5) must remain default path.

### Domain changes

Marketplace search/detail models over existing ProviderProfile / offerings / coverage.  
No availability calendar. No second request engine.

### Database changes

- Migration `#11` `20260817200000_marketplace_discovery.sql`
- `normalize_marketplace_text`, `search_marketplace_providers`, `get_marketplace_provider_detail`
- Indexes for active offerings / coverage lookup
- Own-company RLS on provider_* **unchanged** — discovery only via RPC

### RLS / Security

SECURITY DEFINER RPCs return only published, marketplace-safe fields.  
Unpublished providers invisible. No Customer / private member leakage.

### UI / UX

- Preferred exists → **Caută alt prestator** (never auto-show competitors)
- No preferred → **Găsește prestator**
- `/marketplace` search + `/marketplace/providers/:id` detail → **Solicită serviciul** (M6)

### Acceptance criteria

- [x] Search returns compatible published providers.  
- [x] Selecting one creates ServiceRequest (M6).  
- [x] Preferred path unchanged as default; marketplace does not auto-set preferred.  
- [x] Unpublished / no active offering excluded.  
- [x] Service matching does not compare tenant-local type IDs.

### Explicitly NOT in this milestone

Ads ranking; ratings; verification; fake availability; forcing marketplace on every due date.

---

## MILESTONE 8 — Trust

### Status

`DONE`

### Product goal

Ratings/reviews only after completed work; verification/certifications foundation.

### Dependencies

M6 (completion exists); M7 for marketplace aggregates.

### Domain / DB

- Migration `#12` `20260818080000_provider_trust.sql`
- `provider_reviews` (1 per completed `service_request`)
- `provider_certifications` (self-declared `claimed`/`expired`)
- `provider_profiles.verification_status` (`unverified|pending|verified|rejected`)
- RPCs: `create_provider_review`, `update_provider_review`, `get_provider_trust_aggregate`, `list_provider_reviews_public`
- Marketplace search/detail RPCs extended with `review_count` / `average_rating`

### Policies

- Create only when request `completed` and caller is beneficiary; unique per request.
- Beneficiary may **update** own review; **no delete** (integrity).
- Provider cannot insert/update/delete reviews.
- Aggregates computed live (no denormalized cache columns).
- Verified badge only if `verification_status = verified` (admin/`service_role` only).

### Acceptance criteria

- [x] Rating only after completed ServiceRequest.  
- [x] One review per request.  
- [x] Provider cannot alter beneficiary reviews.  
- [x] Marketplace shows real aggregates or „Fără evaluări încă”.  
- [x] No self-granted verified badge.

### Explicitly NOT

Fake reviews; rating before work; ranking; admin console; contracts.

---

## MILESTONE 9 — Contracts

### Status

`DONE`

### Product goal

Recurring commercial agreement: parties, service, location, period, renewal, expiration.

### Dependencies

M5/M6 mature usage.

### Domain / DB

- Migration `#13` `20260818120000_service_contracts.sql`
- `service_contracts` with two-party FKs; optional `tracked_service_id`, location, beneficiary service type
- Statuses: `draft` / `active` / `expired` / `terminated`
- Renewal: `none` / `manual` / `automatic` (+ `renewal_months` for automatic display)
- Unique draft/active scope; isolation trigger; RPCs for create/update/activate/terminate + soft expire sync

### Ownership

Beneficiary writes; provider SELECT only. Not DocuSign.

### Acceptance criteria

- [x] Contract does not replace TrackedService/Inspection.  
- [x] Beneficiary create/manage; provider read.  
- [x] Preferred Provider not silently changed.  
- [x] No auto ServiceRequest generation.  
- [x] Local cloud-only safe.

### Explicitly NOT

Full ERP/billing suite; e-sign; document storage; invoices; monetization.

---

## MILESTONE 10 — Monetization

### Status

`DONE` — last planned V2 product milestone

### Product goal

Charge for Revizio only after product validation (users getting value from dues + scheduling). M10 ships the **foundation** so we can test monetization later without coupling to one payment provider or price model.

### What is monetized in V1 of billing (architecture, not final price)

**Entitlement / subscription foundation**, not a permanent commercial model. App checks `CompanyEntitlements`, not Stripe fields. Proof gates:

- Marketplace (`can_use_marketplace`)
- Contracts (`can_use_contracts`)
- Soft limits: locations + tracked services (server triggers; UI hint on locations)

Core tracking / CRM / preferred / requests remain usable on Free; existing companies are **grandfathered** on non-public `legacy` (full access).

### Delivered

- [x] DB: `billing_plans`, `company_subscriptions` (1:1 company)
- [x] Seed plans: `legacy` (private), `free`, `starter`, `pro`, `business`
- [x] Entitlement helpers + `ensure_my_company_subscription` (free for new)
- [x] `admin_set_company_plan` service_role only (manual activation)
- [x] Billing provider enum includes `manual` (+ stripe/lemonsqueezy/paddle/other placeholders)
- [x] RLS: companies read own subscription + plans; no client writes
- [x] Server gates on marketplace search + contract create; insert limits on locations/tracked_services
- [x] Dart: models, `BillingRepository`, Riverpod (`billingProvider`, `companyEntitlementsProvider`)
- [x] Settings → Plan & facturare (usage, plans, non-fake upgrade CTA)
- [x] Local mode: `CompanyEntitlements.localDemo` (no crash)
- [x] Tests: serialization, entitlements, free/legacy/expired, provider abstraction
- [x] ADRs 031–035

### Explicitly NOT

Live checkout; invoices/VAT; commissions; lead fees; sponsored ranking; accounting; fake successful payments; M11.

### Manual activation

```sql
-- As service_role (SQL editor / trusted ops), never from anon Flutter:
select public.admin_set_company_plan(
  '<company_uuid>'::uuid,
  'pro',           -- plan code
  'active',        -- status
  'manual upgrade after sales call'
);
```

### Future webhook boundary (documented only)

`Payment Provider Webhook` → verify signature → map external subscription IDs → update `company_subscriptions` → entitlements refresh. **Not implemented in M10.**

---

# POST-V2 / VALIDATION NEXT

V2 feature roadmap (M0–M10, minus incremental M2) is **complete**.

**Do not invent M11.** Next product step:

1. Deploy / sync production (migrations #5–#14).
2. Test with real providers and beneficiaries.
3. Fix bugs; gather feedback.
4. Validate monetization hypothesis; then choose a live billing provider if charging makes sense.
5. Optional parallel: small M2 state extraction PRs.

---

# 4. Database evolution map (conceptual)

Do **not** treat names as frozen; order is what matters.

| # | Theme | Status |
|---|---|---|
| 1–4 | Initial schema, auth, service types, tracked+inspections | DONE |
| **5** | **Capabilities + locations** (`20260816060000_...`) | **DONE in repo; apply on live** |
| **6** | **Beneficiary ownership** (`20260816180000_...`) | **DONE in repo; apply on live** |
| **7** | **Notifications prefs + outbox** (`20260816200000_...`) | **DONE in repo; apply on live** |
| **8** | **Provider identity** (`20260817080000_...`) | **DONE in repo; apply on live** |
| **9** | **Preferred providers** (`20260817120000_...`) | **DONE in repo; apply on live** |
| 10 | Service requests | **DONE in repo; apply on live** (`20260817180000_...`) |
| 11 | Marketplace discovery RPCs | **DONE in repo; apply on live** (`20260817200000_...`) |
| 12 | Provider trust / reviews | **DONE in repo; apply on live** (`20260818080000_...`) |
| 13 | Service contracts | **DONE in repo; apply on live** (`20260818120000_...`) |
| 14 | Billing / entitlements | **DONE in repo; apply on live** (`20260818180000_...`) |
| 15 | Post-V2 stabilization | **DONE in repo; apply on live** (`20260818200000_...`) |

**Rule:** additive migrations; zero destructive drops without a dedicated cleanup milestone and data audit.

---

# 5. Legacy cleanup

## `ServiceRevision` + `service_revisions` table

| | |
|---|---|
| **Why it exists** | Original flat model before TrackedService + ServiceInspection |
| **Still used?** | DB table remains; Dart model + `RevisionsRepository` + `add_revision_dialog.dart` + `MockData.revisions` + `LegacyRevisionConverter` for local/cloud migration. **AppState / main UI use TrackedService path**, not `RevisionsRepository` |
| **When deprecate** | After confirming no production writes to `service_revisions` and local prefs migration complete |
| **When delete** | Separate cleanup milestone: remove dead Dart paths, then DROP table only after backup/audit |
| **Before delete check** | Row counts in prod; no FK from new features; converter tests still green or retired |

## Other legacy-ish paths

| Path | Notes |
|---|---|
| `OperationalStatus` on ServiceRevision vs `InspectionOperationalStatus` | Dual enums — do not expand ServiceRevision status |
| Local dual mode | Keep for demo/tests; do not build V2 features only for local |

**Do not delete legacy in M1.**

---

# 6. Technical debt register

| Problem | Risk | When to fix |
|---|---|---|
| `AppStateNotifier` monolith | Dual-mode bugs, hard testing | M2 incremental (still open) |
| Complete inspection client-side (update + insert next) | Race → duplicate next open inspection | Before heavy bi-company (M6); prefer RPC transaction |
| Legacy `ServiceRevision` still in tree | Confusion / accidental writes | After M3; dedicated cleanup |
| `UserRole` not enforced | Any member can do admin actions | When invites/multi-user are real |
| Dual Local/Cloud | Divergent behavior | Accept for now; cloud is source of truth when configured |
| `location` text + `location_id` dual | Display inconsistency if name missing | OK; tighten labels in UI as needed |
| No technician assignment on `ServiceInspection` | Cannot dispatch jobs inside firm | After M3 or with M6 provider inbox |
| Workspace preference only in SharedPreferences | Not synced across devices | Acceptable for M1; move to profile later if needed |
| Email delivery needs Resend + cron on live | Outbox `failed` until secrets set | Ops: see `supabase/functions/README.md` |
| `companies.email` empty → email cannot send | Recipient missing | Users should set firm email in profile/company data |
| Provider identity is cloud-only in UI | Local mode shows explanation, no SharedPreferences clone | Acceptable; cloud is V2 SoT |
| Preferred providers are cloud-only | Cross-company concept | Acceptable; no local fake graph |
| Service requests are cloud-only | Cross-company coordination | Acceptable; local shows unavailable |
| Request events not in notification_outbox | Parties see Cereri / service detail | Optional M3 hook later if needed |
| Marketplace is cloud-only | Discovery RPC | Acceptable; no fake local catalog |
| Marketplace matching is title/coverage text | No global taxonomy | Acceptable until shared taxonomy needed |
| No admin UI for verification_status | Badge stays unused until ops tooling | Acceptable; prevents fake verified |
| Reviews have no delete | Integrity over moderation | Acceptable for M8 |
| Contract expiry notifications deferred | Reuse M3 later | Acceptable for M9 |
| Contracts are cloud-only | Cross-company | Acceptable; no fake local graph |
| Live checkout not chosen | Manual upgrades only | Acceptable until monetization validated |
| `legacy` plan is grandfather | New companies get `free` | Document when ending grandfather |
| Client entitlements fail closed (`freeDefault`) when billing unloadable | Paid UI gated until #14+#15 | Correct after post-V2; apply migrations |
| Migrations #5–#15 may be unapplied on live | Apply before validation | See PRODUCTION_READINESS |
| max_users not enforced server-side | Soft display only | Enforce when invites ship |

---

# 7. Architecture decision log

### ADR-001 — Company capabilities separate from UserRole

- **Decision:** `is_provider` / `is_beneficiary` on Company; roles stay admin/technician/operator.  
- **Reason:** Mixed companies; roles are membership, not market face.  
- **Consequences:** UI workspace switch; never put beneficiary in `profiles.role`.

### ADR-002 — Customer remains provider CRM entity

- **Decision:** Keep `Customer`; optional later `linked_company_id`.  
- **Reason:** Providers track non-platform clients; identity ≠ CRM.  
- **Consequences:** No auto-merge; beneficiary self-services use null customer, not fake Customer.

### ADR-003 — TrackedService + ServiceInspection remain core

- **Decision:** No parallel Revision aggregate.  
- **Reason:** Already matches North Star cycle.  
- **Consequences:** All scheduling/completion extend these models.

### ADR-004 — Marketplace is not core

- **Decision:** Preferred → Request → then Marketplace.  
- **Reason:** Protect relationships; avoid feature creep.  
- **Consequences:** M7 only after M6.

### ADR-005 — Location is first-class entity

- **Decision:** `locations` table; services reference `location_id`.  
- **Reason:** Multi-site beneficiaries; Foundation M0.  
- **Consequences:** Site detail stays in `location` text for provider client sites.

### ADR-006 — Existing provider workflow must remain backward compatible

- **Decision:** Never break Customer → Service → Inspection for providers.  
- **Reason:** First users / revenue path today.  
- **Consequences:** Feature flags / workspace; additive schema.

### ADR-007 — Provider offerings reuse company ServiceType optionally

- **Decision:** `provider_services.service_type_id` nullable FK to company `service_types`; always require free-text `title`.  
- **Reason:** Reuse existing firm catalog without inventing a global marketplace taxonomy in M4.  
- **Consequences:** Future global taxonomy (M7+) can add keys without removing this link; Customer CRM stays separate from ProviderProfile.

### ADR-008 — Provider profiles stay private until marketplace

- **Decision:** Own-company RLS only in M4; `is_published` is readiness, not public discoverability.  
- **Reason:** Avoid weakening RLS before Preferred Providers / Marketplace exist.  
- **Consequences:** M7 adds published SELECT carefully; M5 preferred links use company IDs.

### ADR-009 — Preferred links use beneficiary ServiceType IDs only

- **Decision:** `preferred_providers.beneficiary_service_type_id` references the **beneficiary** company's `service_types`. Never compare tenant-local IDs across companies.  
- **Reason:** Each company has its own ServiceType catalog; provider offerings use a separate optional FK.  
- **Consequences:** Matching provider offerings by name/taxonomy is deferred; M6 requests use this beneficiary-scoped need + provider company id.

### ADR-010 — Preferred provider cannot be self

- **Decision:** `beneficiary_company_id <> provider_company_id` (DB + app). Mixed companies cannot prefer themselves.  
- **Reason:** Preferred provider represents an external commercial relationship for later service requests.  
- **Consequences:** Mixed firms still use provider CRM / own inspections for in-house work.

### ADR-011 — Controlled provider link search (not marketplace)

- **Decision:** `search_providers_for_link` returns minimal identity for `is_provider` companies with a `provider_profiles` row; does not require `is_published`; does not expose CRM/private fields.  
- **Reason:** Beneficiaries need a way to pick an existing Revizio provider without a public directory.  
- **Consequences:** Name/CUI search only; marketplace ranking stays M7.

### ADR-012 — ServiceRequest is a cross-company coordination layer

- **Decision:** `service_requests` reference beneficiary-owned `TrackedService` + `ServiceInspection`; they do **not** replace the recurring obligation engine.  
- **Reason:** North Star cycle stays on TrackedService → Inspection; requests only coordinate two companies.  
- **Consequences:** No parallel Appointment/Revision table for M6; no second scheduling engine.

### ADR-013 — Accept schedules beneficiary-owned ServiceInspection

- **Decision:** On accept (provider from `sent`, or beneficiary from `reschedule_proposed`), set that inspection’s `scheduled_date` and operational status `scheduled`.  
- **Reason:** Obligation ownership stays with the beneficiary; provider does not get a duplicate inspection row.  
- **Consequences:** Provider CRM Customer is not required; provider inbox is coordination UI.

### ADR-014 — No automatic Customer create on service request

- **Decision:** Arriving requests do not insert `customers` / `linked_company_id`.  
- **Reason:** Company↔Company (preferred + request) is separate from provider CRM (ADR-002).  
- **Consequences:** Providers can service Revizio beneficiaries without merging by name/CUI.

### ADR-015 — One active request per inspection + provider

- **Decision:** Unique partial index on `(service_inspection_id, provider_company_id)` for statuses `sent` / `reschedule_proposed` / `accepted`. After `rejected` / `cancelled` / `completed`, a new request may be created.  
- **Reason:** Prevent double-submit spam while allowing retry after a closed outcome.  
- **Consequences:** UI hides create while an active request exists.

### ADR-016 — Service request transitions via RPCs only

- **Decision:** No authenticated INSERT/UPDATE/DELETE policies on `service_requests`; create/accept/reject/propose/cancel are SECURITY DEFINER RPCs with explicit party + status checks.  
- **Reason:** Fragile dual-party UPDATE policies; prevent field spoofing (beneficiary cannot fake provider response).  
- **Consequences:** Clients call RPCs; SELECT remains party-scoped RLS.

### ADR-017 — Marketplace discovery via RPC, not public RLS

- **Decision:** Keep own-company RLS on `provider_profiles` / `provider_services` / `provider_coverage`. Expose published data only through `search_marketplace_providers` and `get_marketplace_provider_detail` (SECURITY DEFINER, filtered).  
- **Reason:** Avoid broad SELECT policies that risk leaking unpublished or private columns.  
- **Consequences:** Clients never query provider_* for third parties directly for marketplace.

### ADR-018 — Marketplace service matching is text-based (ADR-009)

- **Decision:** Match beneficiary need to provider offerings via normalized title/description; never equate tenant-local `service_type_id` across companies.  
- **Reason:** ServiceTypes remain company catalogs.  
- **Consequences:** Optional future taxonomy can add keys without changing this rule.

### ADR-019 — Coverage filter excludes non-matching when city set

- **Decision:** Empty city filter includes published providers even with no coverage rows (coverage unspecified). Non-empty city filter requires match on coverage city/county, coverage_summary, or company city.  
- **Reason:** Simple, honest geo without GPS.  
- **Consequences:** Providers should fill coverage for local discovery.

### ADR-020 — Marketplace selection does not mutate PreferredProvider

- **Decision:** Choosing a marketplace provider only supplies `provider_company_id` for M6 `create_service_request`. Preferred links stay separate M5 actions.  
- **Reason:** Preferred is an explicit commercial relationship; discovery is optional alternative.  
- **Consequences:** UI copy states preferred is unchanged after solicit.

### ADR-021 — Marketplace reuses ServiceRequest (M6)

- **Decision:** No marketplace-specific request table or status machine.  
- **Reason:** North Star already has request → accept → schedule → complete.  
- **Consequences:** M7 is discovery only; negotiation stays M6.

### ADR-022 — Reviews only after completed ServiceRequest

- **Decision:** `provider_reviews` require a completed `service_requests` row between the same parties; unique `(service_request_id)`.  
- **Reason:** Reputation must reflect real Revizio work, not public spam.  
- **Consequences:** PreferredProvider alone cannot unlock a review.

### ADR-023 — Beneficiary update, no delete; provider read-only

- **Decision:** Beneficiary may create/update via RPC; no delete; provider cannot mutate.  
- **Reason:** Keep history stable without a moderation system.  
- **Consequences:** Corrections go through update; disputes deferred.

### ADR-024 — Live aggregates, no fake ratings

- **Decision:** `get_provider_trust_aggregate` computes count + avg; zero reviews → null average / „Fără evaluări încă”.  
- **Reason:** Avoid denormalized drift and fabricated 5.0 scores.  
- **Consequences:** Marketplace cards show trust only when data exists.

### ADR-025 — Verification is admin-only; certifications are claimed

- **Decision:** `verification_status` cannot be set to `verified`/`rejected` by the provider; certifications are self-declared (`claimed`). Badge shown only when verified.  
- **Reason:** No admin console yet — do not fake trust badges.  
- **Consequences:** Providers may request `pending`; Revizio ops must use service_role later.

### ADR-026 — Contract is relationship metadata, not the obligation engine

- **Decision:** `service_contracts` describe who/why/period; `TrackedService` + `ServiceInspection` remain the recurring obligation and execution source of truth.  
- **Reason:** Avoid a second revision/scheduling system.  
- **Consequences:** Optional `tracked_service_id` link only; no duplicated recurrence engine.

### ADR-027 — Beneficiary owns contract writes; provider is read-only

- **Decision:** Beneficiary creates/updates/activates/terminates via RPCs; provider SELECT only; no dual-party e-sign.  
- **Reason:** Record of commercial relationship, not DocuSign.  
- **Consequences:** Provider confirmation workflows deferred.

### ADR-028 — PreferredProvider not auto-mutated by contracts

- **Decision:** Creating a contract never silently changes Preferred Provider.  
- **Reason:** Preferred is an explicit commercial preference (M5).  
- **Consequences:** UI states this explicitly on create.

### ADR-029 — Renewal is display semantics; no silent legal renewal

- **Decision:** `automatic` renewal stores months and may show „Se reînnoiește la …”; Revizio does not invent a new binding contract row automatically.  
- **Reason:** Avoid fake legal automation.  
- **Consequences:** Expiry sync can mark `expired`; renewal generation stays manual/future.

### ADR-030 — One draft/active contract per commercial scope

- **Decision:** Unique partial index on beneficiary+provider+service type+location+tracked service for `draft`/`active`.  
- **Reason:** Prevent accidental duplicate active relationships while allowing history after terminate/expire.  
- **Consequences:** New contract after terminate/expire is allowed.

### ADR-031 — Product entitlement separate from payment provider

- **Decision:** App gates on `CompanyEntitlements` / plan JSON keys; never scatter `if (plan == 'pro')` or Stripe IDs in UI.  
- **Reason:** Commercial model not validated; providers may change.  
- **Consequences:** `billing_provider` + external IDs are nullable metadata beside the subscription.

### ADR-032 — Database-backed plans; manual billing until live provider

- **Decision:** Seed `billing_plans` rows; `billing_provider = manual` is valid; no live checkout in M10.  
- **Reason:** Change limits without app deploy; test product before payment automation.  
- **Consequences:** Upgrade CTA is contact/manual; `admin_set_company_plan` is service_role only.

### ADR-033 — Existing companies grandfathered on `legacy`

- **Decision:** Migration backfills all existing companies to non-public `legacy` (full entitlements, active, manual). New companies without a row get `free` via `ensure_my_company_subscription`.  
- **Reason:** Do not lock out production users after M10.  
- **Consequences:** Ending grandfather is an explicit ops decision later.

### ADR-034 — Server-side gates for proof features/limits

- **Decision:** Marketplace search + contract create check entitlements in RPC; location/tracked_service inserts enforced by trigger.  
- **Reason:** Client-only paywalls are bypassable.  
- **Consequences:** UI mirrors gates for UX; security is DB.

### ADR-035 — Client entitlements fail closed for paid gates

- **Decision:** If billing load fails or is still loading, client uses `CompanyEntitlements.freeDefault` (no marketplace/contracts). Local mode uses `localDemo`. Successful load applies subscription entitlements (including grandfathered `legacy`).  
- **Reason:** Security/feature gates must not unlock paid UI on missing tables or transient errors once monetization exists. Server RPCs remain authoritative.  
- **Consequences:** Until #14+#15 are applied, paid UI stays gated; apply migrations promptly for legacy companies.

### ADR-036 — Post-V2 stabilization before validation

- **Decision:** Additive migration #15 gates marketplace detail, scopes contract expiry sync, atomic inspection complete + one-open index, related-company display names, tighter entitlement helper access, notification prefs revoke, admin plan GRANT.  
- **Reason:** Confirmed production blockers from post-V2 audit — not new product features.  
- **Consequences:** Apply #15 before treating free-plan gates and completion as production-safe.

---

# 8. Product guardrails

Before any feature, answer:

1. What problem does it solve?  
2. For whom?  
3. Does it make or protect money?  
4. Is it needed **now**?  
5. Does it complicate the product?  
6. Does it fit the North Star?

**North Star:**

> Știu ce trebuie făcut → știu când → știu cine poate face → programez → se execută → Revizio generează următoarea scadență.

---

# 9. Inconsistencies / watch-outs (code vs intent)

| Finding | Implication |
|---|---|
| Migrations #5–#15 in repo; may be **unapplied** on live Supabase | Apply before cloud billing/gates/stabilization |
| Edge Functions / Resend may be missing | Email stays failed honestly |
| `is_published` enables marketplace RPC visibility | Correct for M7; still no broad public SELECT |
| Provider link search is name/CUI, not marketplace | Correct for M5; marketplace is separate |
| Service requests use RPC transitions only | Correct for M6 dual-party security |
| Reviews use RPC create/update only | Correct for M8 |
| Contracts use RPC writes; provider read-only | Correct for M9 |
| Subscription writes are service_role / admin RPC only | Correct for M10; clients cannot self-upgrade |
| `RevisionsRepository` unused by AppState | Cleanup later |
| UserRole unused for authorization | Do not confuse with capabilities |

---

# 10. How to continue development

1. Confirm migrations **#5**–**#14** applied on live Supabase.  
2. **Do not invent M11.** Run **POST-V2 / VALIDATION**: real-user testing, bugfixes, monetization hypothesis.  
3. Only after validation: choose live billing provider + checkout.  
4. Optional parallel: small M2 state extracted when files get painful.

---

## CURRENT STATUS

**V2 PRODUCT ROADMAP = COMPLETE.** M10 Monetization DONE (`cc6ddd2`). Post-V2 stabilization (#15) + production/validation checklists.

## CURRENT PHASE

**POST-V2 VALIDATION** — [PRODUCTION_READINESS.md](PRODUCTION_READINESS.md) · [POST_V2_VALIDATION.md](POST_V2_VALIDATION.md). Do not invent M11.
