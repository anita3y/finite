// Receives Whop's payment.succeeded webhook, verifies its signature against the raw body,
// and unlocks Finite+ for the user named in the checkout metadata.
import { unwrapWebhook } from '@whop/sdk/helpers';
import { createClient } from '@supabase/supabase-js';

const SUPABASE_URL = 'https://fdmfdzbllxurepxyxubp.supabase.co';

export async function POST(request) {
  const raw = await request.text();
  let evt;
  try {
    evt = unwrapWebhook(raw, { headers: Object.fromEntries(request.headers), key: process.env.WHOP_WEBHOOK_SECRET });
  } catch (e) {
    console.error('webhook verify failed', e?.message);
    return new Response('invalid signature', { status: 401 });
  }
  const type = evt.type || evt.action || evt.event;
  if (type !== 'payment.succeeded') return new Response('ignored', { status: 200 });

  const d = evt.data || {};
  const uid = d.metadata?.finite_user_id || d.checkout_configuration?.metadata?.finite_user_id || d.membership?.metadata?.finite_user_id;
  if (!uid) { console.error('no user id in metadata', JSON.stringify(d).slice(0, 500)); return new Response('no user', { status: 200 }); }

  const admin = createClient(SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY, { auth: { persistSession: false } });
  const { error } = await admin.from('profiles').update({ plus: true, plus_since: new Date().toISOString() }).eq('id', uid);
  if (error) { console.error('unlock failed', error); return new Response('db error', { status: 500 }); }
  return new Response('ok', { status: 200 });
}
