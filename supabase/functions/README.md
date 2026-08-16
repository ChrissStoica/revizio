# Notifications Edge Functions

Deploy (from repo root, after `supabase login` + `supabase link`):

```bash
supabase functions deploy enqueue-due-notifications --no-verify-jwt
supabase functions deploy process-notification-outbox --no-verify-jwt
```

`--no-verify-jwt` is intentional: these are invoked by cron with
`NOTIFICATIONS_CRON_SECRET`, not by end-user JWTs. Prefer keeping JWT
verification ON and calling with the service role key if your hosting
setup supports that instead.

## Required secrets (Dashboard → Edge Functions → Secrets)

| Secret | Purpose |
|---|---|
| `SUPABASE_URL` | Usually auto-injected |
| `SUPABASE_SERVICE_ROLE_KEY` | Usually auto-injected |
| `NOTIFICATIONS_CRON_SECRET` | Shared secret for cron callers (recommended) |
| `RESEND_API_KEY` | Resend API key for email delivery |
| `NOTIFICATIONS_FROM_EMAIL` | Optional. Default: `Revizio <onboarding@resend.dev>` |

Without `RESEND_API_KEY`, email rows are marked **failed** with a clear
error — success is never faked. In-app notifications still work (inserted
as `sent` by `enqueue_due_notifications`).

## Suggested schedule

1. Hourly (or daily): `POST /functions/v1/enqueue-due-notifications`
2. Shortly after: `POST /functions/v1/process-notification-outbox`

Header: `x-cron-secret: <NOTIFICATIONS_CRON_SECRET>`

Example with curl:

```bash
curl -X POST "$SUPABASE_URL/functions/v1/enqueue-due-notifications" \
  -H "x-cron-secret: $NOTIFICATIONS_CRON_SECRET" \
  -H "Content-Type: application/json" \
  -d '{}'

curl -X POST "$SUPABASE_URL/functions/v1/process-notification-outbox" \
  -H "x-cron-secret: $NOTIFICATIONS_CRON_SECRET" \
  -H "Content-Type: application/json" \
  -d '{"limit":50}'
```

## Manual SQL (ops)

```sql
select public.enqueue_due_notifications(); -- service role / SQL editor
```
