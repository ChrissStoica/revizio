# POST-V2 — Real-user validation checklist

Use this after production is synced (see [PRODUCTION_READINESS.md](PRODUCTION_READINESS.md)).

**V2 product roadmap = COMPLETE** (through M10).  
**Current phase = validation**, not new features.

For every scenario: run steps → check expected → note bugs in the notes column.

---

## Pre-flight

| Check | Done |
|---|---|
| Migrations **#1–#15** applied on live Supabase | ☐ |
| Web app deployed with production `SUPABASE_URL` + anon key | ☐ |
| At least one provider + one beneficiary test account | ☐ |
| Billing: live checkout **not** expected | ☐ |

---

## Provider validation

| # | Steps | Expected | Notes / bugs |
|---|---|---|---|
| P1 | Register provider company; set `is_provider` | Company + admin profile; provider workspace available | |
| P2 | Create customer | Customer appears in list/detail | |
| P3 | Create tracked service (customer + type + recurrence) | Service + open inspection with due date | |
| P4 | Dashboard / calendar show due | KPI / calendar reflect due | |
| P5 | Mark contacted | Status `contacted`; timestamp/notes saved | |
| P6 | Schedule | Status `scheduled`; date shown | |
| P7 | Complete | Inspection completed; **exactly one** next open inspection; next due ≈ completed + recurrence | |
| P8 | Double-complete / rapid double-tap | Second complete fails or reuses same next; **no duplicate open** | |

---

## Beneficiary validation

| # | Steps | Expected | Notes / bugs |
|---|---|---|---|
| B1 | Register / enable `is_beneficiary` | Beneficiary workspace works | |
| B2 | Create locations | Locations list; default optional | |
| B3 | Create own obligation (no customer) | TrackedService with `location_id`; due visible | |
| B4 | Dashboard / calendar | Own dues visible in beneficiary mode | |
| B5 | Choose preferred provider (link search) | Preferred shows **name**, not UUID; not self | |
| B6 | Send service request | Provider inbox shows request with beneficiary **name** | |
| B7 | Provider accepts | Request `accepted`; beneficiary inspection scheduled | |
| B8 | Complete cycle | Completion + next due on beneficiary service | |
| B9 | After completed request → review | Eligible once; rating/comment; provider cannot edit | |

---

## Marketplace validation

| # | Steps | Expected | Notes / bugs |
|---|---|---|---|
| M1 | Provider publishes profile + active offering | Publish allowed when ready | |
| M2 | Beneficiary with marketplace entitlement: explicit search | Results only published providers | |
| M3 | Open provider detail → request | Reuses ServiceRequest; preferred **unchanged** | |
| M4 | Free plan / no entitlement | Search + detail blocked (server + UI) | |
| M5 | Preferred path still works without marketplace | „Alege prestator” / preferred unchanged | |

---

## Contract validation

| # | Steps | Expected | Notes / bugs |
|---|---|---|---|
| C1 | Beneficiary creates draft contract | Shows counterparty **name** (not UUID) | |
| C2 | Activate | Status active | |
| C3 | End date in past + list refresh | Party sync marks expired (only own parties) | |
| C4 | Terminate | Status terminated; new contract allowed later | |
| C5 | Free plan without contracts entitlement | Create blocked; message points to billing | |

---

## Notification validation

| # | Steps | Expected | Notes / bugs |
|---|---|---|---|
| N1 | Due within lead window; run enqueue | In-app row `sent`; inbox unread | |
| N2 | Same inspection/kind/channel again | No duplicate (idempotency key) | |
| N3 | Email without Resend | Outbox email `failed` with clear error — not fake sent | |
| N4 | Email with Resend + company email set | Email `sent` after process function | |
| N5 | Preferințe / mark read | Preferences persist; unread decreases | |

---

## Billing validation

| # | Steps | Expected | Notes / bugs |
|---|---|---|---|
| $1 | Company existed before M10 | Plan `legacy`, active, full entitlements | |
| $2 | New company after M10 | Auto `free` via ensure; marketplace/contracts gated | |
| $3 | Settings → Plan & facturare | Plan, status, usage, public plans; CTA not fake checkout | |
| $4 | Client cannot self-upgrade | No write path; upgrade CTA contact-only | |
| $5 | Manual upgrade via `admin_set_company_plan` (service_role) | Plan changes; gates unlock | |
| $6 | Location / tracked service over free limits | Server reject on insert | |
| $7 | Billing load failure | UI fail-**closed** (free-like); server still enforces when #14+ live | |

---

## Mixed workspace

| # | Steps | Expected | Notes / bugs |
|---|---|---|---|
| X1 | Company both provider + beneficiary | Switcher works; CRM vs own obligations separate | |
| X2 | Cannot prefer self | Error / blocked | |

---

## Sign-off

| | |
|---|---|
| Tester | |
| Date | |
| Environment URL | |
| Blockers found | |
| Ready for wider beta? | Yes / No |
