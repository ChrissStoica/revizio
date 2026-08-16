# Production readiness — Revizio V2

Actionable checklist to run the **completed V2** product with real providers/beneficiaries.

Related: [POST_V2_VALIDATION.md](POST_V2_VALIDATION.md) · [SUPABASE.md](SUPABASE.md) · [CLOUDFLARE_PAGES.md](CLOUDFLARE_PAGES.md)

**Do not invent M11.** Live payment provider is **not** configured.

---

## 1. Database migrations (exact order)

Apply **entire files**, one at a time, waiting for success.

| # | File |
|---|---|
| 1 | `20260812060000_initial_schema.sql` |
| 2 | `20260812070000_auth_onboarding.sql` |
| 3 | `20260812080000_service_types_defaults.sql` |
| 4 | `20260813060000_tracked_services_inspections.sql` |
| 5 | `20260816060000_company_capabilities_locations.sql` |
| 6 | `20260816180000_beneficiary_tracked_services.sql` |
| 7 | `20260816200000_notifications.sql` |
| 8 | `20260817080000_provider_identity.sql` |
| 9 | `20260817120000_preferred_providers.sql` |
| 10 | `20260817180000_service_requests.sql` |
| 11 | `20260817200000_marketplace_discovery.sql` |
| 12 | `20260818080000_provider_trust.sql` |
| 13 | `20260818120000_service_contracts.sql` |
| 14 | `20260818180000_monetization_foundation.sql` |
| 15 | `20260818200000_post_v2_stabilization.sql` |

### Incremental apply

| Live already has | Run next |
|---|---|
| 1–13 | **14**, then **15** |
| 1–14 | **15** only |
| Fresh project | **1 → 15** in order |

### Backup / rollback reminder

- Snapshot or dump Postgres **before** applying #14/#15 on populated production.
- Migrations are additive; #15 may **cancel duplicate open inspections** (keeps earliest) then adds a unique partial index — review notes on cancelled rows if any.
- Rollback = restore backup (no automated down migrations).

---

## 2. Supabase Auth

| Setting | Value |
|---|---|
| Email provider | ON |
| Sign-ups | ON (for validation) |
| Confirm email | OFF for early tests; ON when SMTP is reliable |
| Site URL | `https://revizio-72h.pages.dev` (or your production host) |
| Redirect URLs | `https://revizio-72h.pages.dev/**`, preview `https://*.revizio-72h.pages.dev/**` |

Client uses **anon** key only. Never ship `service_role` to Flutter.

---

## 3. Edge Functions

Deploy (see `supabase/functions/README.md`):

```bash
supabase functions deploy enqueue-due-notifications --no-verify-jwt
supabase functions deploy process-notification-outbox --no-verify-jwt
```

Prefer JWT verification + service role if your cron can send it; if using `--no-verify-jwt`, **require** `NOTIFICATIONS_CRON_SECRET`.

---

## 4. Secrets (from repo only)

| Secret | Where | Purpose |
|---|---|---|
| `SUPABASE_URL` | Edge + CI | Project URL |
| `SUPABASE_SERVICE_ROLE_KEY` | Edge only | Enqueue/claim/process |
| `NOTIFICATIONS_CRON_SECRET` | Edge | Cron auth header |
| `RESEND_API_KEY` | Edge | Email delivery |
| `NOTIFICATIONS_FROM_EMAIL` | Edge (optional) | Default Resend onboarding sender if unset |
| `SUPABASE_ANON_KEY` | Cloudflare Pages / CI | Flutter web build |
| `CLOUDFLARE_API_TOKEN` / `CLOUDFLARE_ACCOUNT_ID` | CI | Pages deploy |

Without Resend: email outbox rows stay **failed** honestly; in-app still works.

---

## 5. Cron / schedules

**Not wired in-repo.** Configure external cron (or Supabase scheduled triggers) to:

1. `POST /functions/v1/enqueue-due-notifications` (hourly or daily)
2. Shortly after: `POST /functions/v1/process-notification-outbox` with `{"limit":50}`

Header: `x-cron-secret: <NOTIFICATIONS_CRON_SECRET>`

Optional SQL (service role / SQL editor): `select public.enqueue_due_notifications();`

---

## 6. Cloudflare Pages

- Build: `flutter build web --release --pwa-strategy=none` with `--dart-define=SUPABASE_URL=...` and `SUPABASE_ANON_KEY=...`
- SPA redirects: `web/_redirects`
- Workflow: `.github/workflows/deploy-cloudflare-pages.yml`
- Live: https://revizio-72h.pages.dev

---

## 7. Billing / payments

| Item | Status |
|---|---|
| Plans + subscriptions + entitlements | Ready (M10) |
| Manual activation | `admin_set_company_plan` as **service_role** |
| Live Stripe / Lemon Squeezy / Paddle | **NOT configured** |
| Checkout UI | Contact CTA only — do not fake payments |

### Later (when choosing a provider)

1. Store `billing_provider` + external customer/subscription IDs  
2. Webhook: verify signature → map external IDs → update `company_subscriptions`  
3. Never let clients write subscription rows  
4. Keep UI on `CompanyEntitlements`, not provider fields  

---

## 8. Smoke tests (after deploy)

| # | Smoke | Pass |
|---|---|---|
| 1 | Login / register | ☐ |
| 2 | Provider: create customer → service → complete → one next due | ☐ |
| 3 | Beneficiary: location → own service → preferred → request → accept | ☐ |
| 4 | Marketplace blocked on free; allowed on legacy/paid | ☐ |
| 5 | Contracts list shows names, not UUIDs | ☐ |
| 6 | Notifications inbox loads; email fails honestly without Resend | ☐ |
| 7 | Settings → Plan & facturare loads | ☐ |

Full scenarios: [POST_V2_VALIDATION.md](POST_V2_VALIDATION.md).

---

## 9. Intentionally incomplete (OK for validation)

- Live checkout / invoices / VAT  
- Lead fees, commissions, sponsored ranking  
- Contract expiry email alerts  
- Admin UI for verification badges / plan changes  
- `UserRole` enforcement in UI  
- `max_users` hard server limit (invites not shipped)  
- M2 `AppStateNotifier` incremental cleanup  

---

## 10. Manual plan change (ops)

```sql
-- service_role / SQL editor only
select public.admin_set_company_plan(
  '<company_uuid>'::uuid,
  'pro',
  'active',
  'manual upgrade after sales call'
);
```

---

## Sign-off

| | |
|---|---|
| Migrations applied through | #____ |
| Edge functions deployed | Yes / No |
| Cron configured | Yes / No |
| Resend configured | Yes / No |
| Ready for validation testers | Yes / No |
