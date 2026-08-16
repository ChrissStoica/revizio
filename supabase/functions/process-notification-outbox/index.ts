// Process pending email rows from notification_outbox via Resend.
// Does not invent success: without RESEND_API_KEY / recipient, marks failed
// with a clear error (or skips when email disabled at send time).

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type, x-cron-secret',
}

type OutboxRow = {
  id: string
  company_id: string
  channel: string
  kind: string
  idempotency_key: string
  payload: Record<string, unknown>
  attempts: number
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const cronSecret = Deno.env.get('NOTIFICATIONS_CRON_SECRET')
    if (cronSecret) {
      const provided =
        req.headers.get('x-cron-secret') ??
        req.headers.get('Authorization')?.replace(/^Bearer\s+/i, '')
      if (provided !== cronSecret) {
        return json({ error: 'Unauthorized' }, 401)
      }
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL')
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
    if (!supabaseUrl || !serviceKey) {
      return json(
        {
          error:
            'Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY (Edge Function secrets).',
        },
        500,
      )
    }

    const resendKey = Deno.env.get('RESEND_API_KEY')
    const fromEmail =
      Deno.env.get('NOTIFICATIONS_FROM_EMAIL') ?? 'Revizio <onboarding@resend.dev>'

    let limit = 50
    if (req.method === 'POST') {
      try {
        const body = await req.json()
        if (typeof body?.limit === 'number' && body.limit > 0) {
          limit = Math.min(body.limit, 200)
        }
      } catch {
        // ignore
      }
    }

    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    })

    const { data: claimed, error: claimError } = await admin.rpc(
      'claim_pending_notification_outbox',
      { p_limit: limit },
    )

    if (claimError) {
      return json({ error: claimError.message }, 500)
    }

    const rows = (claimed ?? []) as OutboxRow[]
    const results: Array<Record<string, unknown>> = []

    for (const row of rows) {
      const recipient = String(row.payload?.recipient_email ?? '').trim()
      if (!recipient) {
        await admin.rpc('mark_notification_outbox_failed', {
          p_id: row.id,
          p_error:
            'No recipient_email on company. Set companies.email or disable email notifications.',
        })
        results.push({ id: row.id, status: 'failed', reason: 'no_recipient' })
        continue
      }

      if (!resendKey) {
        await admin.rpc('mark_notification_outbox_failed', {
          p_id: row.id,
          p_error:
            'RESEND_API_KEY not configured on Edge Function. Email not sent.',
        })
        results.push({
          id: row.id,
          status: 'failed',
          reason: 'missing_resend_api_key',
        })
        continue
      }

      const title = String(row.payload?.service_title ?? 'Serviciu')
      const due = String(row.payload?.due_date ?? '')
      const days = row.payload?.days_remaining
      const kindLabel = kindToRo(row.kind)
      const subject = `[Revizio] ${kindLabel}: ${title}`
      const html = `
        <p>Salut,</p>
        <p>Revizio te anunță despre o scadență:</p>
        <ul>
          <li><strong>Serviciu:</strong> ${escapeHtml(title)}</li>
          <li><strong>Tip alertă:</strong> ${escapeHtml(kindLabel)}</li>
          <li><strong>Scadență:</strong> ${escapeHtml(due)}</li>
          <li><strong>Zile rămase:</strong> ${escapeHtml(String(days ?? ''))}</li>
        </ul>
        <p>Deschide Revizio pentru a contacta / programa / marca efectuată inspecția.</p>
      `

      const sendRes = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${resendKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          from: fromEmail,
          to: [recipient],
          subject,
          html,
          headers: {
            'X-Entity-Ref-ID': row.idempotency_key,
          },
        }),
      })

      if (!sendRes.ok) {
        const errText = await sendRes.text()
        await admin.rpc('mark_notification_outbox_failed', {
          p_id: row.id,
          p_error: `Resend HTTP ${sendRes.status}: ${errText}`.slice(0, 2000),
        })
        results.push({
          id: row.id,
          status: 'failed',
          reason: 'resend_error',
          http: sendRes.status,
        })
        continue
      }

      await admin.rpc('mark_notification_outbox_sent', { p_id: row.id })
      results.push({ id: row.id, status: 'sent' })
    }

    return json({
      ok: true,
      claimed: rows.length,
      results,
      resend_configured: Boolean(resendKey),
    })
  } catch (e) {
    return json({ error: String(e) }, 500)
  }
})

function kindToRo(kind: string): string {
  switch (kind) {
    case 'expired':
      return 'Expirat'
    case 'urgent':
      return 'Urgent'
    case 'approaching':
      return 'Se apropie scadența'
    default:
      return kind
  }
}

function escapeHtml(value: string): string {
  return value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  })
}
