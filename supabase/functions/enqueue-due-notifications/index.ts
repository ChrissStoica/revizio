// Enqueue due-date notifications into notification_outbox (idempotent).
// Invoke on a schedule (Supabase cron / GitHub Actions / manual).
// Requires service role. Does NOT send email — see process-notification-outbox.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type, x-cron-secret',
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

    let asOf: string | null = null
    let companyId: string | null = null
    if (req.method === 'POST') {
      try {
        const body = await req.json()
        asOf = typeof body?.as_of === 'string' ? body.as_of : null
        companyId =
          typeof body?.company_id === 'string' ? body.company_id : null
      } catch {
        // empty body is fine
      }
    }

    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    })

    const { data, error } = await admin.rpc('enqueue_due_notifications', {
      p_as_of: asOf,
      p_company_id: companyId,
    })

    if (error) {
      return json({ error: error.message }, 500)
    }

    return json({
      ok: true,
      inserted: data ?? 0,
      as_of: asOf ?? 'today(utc)',
      note:
        'In-app rows are marked sent on insert. Email rows stay pending until process-notification-outbox runs with RESEND_API_KEY.',
    })
  } catch (e) {
    return json({ error: String(e) }, 500)
  }
})

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  })
}
