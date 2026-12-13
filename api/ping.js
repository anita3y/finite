// Sends a ping between friends: a nudge to one friend, or "started focusing" to everyone who follows you.
// Saves it as an in-app nudge and delivers a Web Push notification to each recipient's devices.
import { createClient } from '@supabase/supabase-js';
import webpush from 'web-push';

const SUPABASE_URL = 'https://fdmfdzbllxurepxyxubp.supabase.co';
const SUPABASE_ANON = 'sb_publishable_u8ZiOIlPn0FxFgldAxvoIg_pVQfjUpZ';
const VAPID_PUBLIC = 'BBocoJbb2iEI1I-2qS6piGhzRiU9fhbhG1XJgvaXrkzfrLc-OGHSe_CKpB1Ru32SkIX6Z5savqg96ySV8X6OeG0';
const json = (b, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { 'content-type': 'application/json' } });

export async function POST(request) {
  try {
    const token = (request.headers.get('authorization') || '').replace(/^Bearer\s+/i, '');
    const { data: { user } } = await createClient(SUPABASE_URL, SUPABASE_ANON).auth.getUser(token);
    if (!user) return json({ error: 'Sign in first' }, 401);
    const { kind, to, label } = await request.json();
    const admin = createClient(SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY, { auth: { persistSession: false } });
    const { data: me } = await admin.from('profiles').select('name,username').eq('id', user.id).single();
    const first = (me?.name || me?.username || 'A friend').split(' ')[0];

    let recipients = [], title, body;
    if (kind === 'nudge') {
      const { data: f } = await admin.from('follows').select('friend_id').eq('user_id', user.id).eq('friend_id', to).maybeSingle();
      if (!f) return json({ error: 'Add them as a friend first' }, 403);
      const since = new Date(Date.now() - 20 * 60e3).toISOString();
      const { count } = await admin.from('nudges').select('id', { count: 'exact', head: true }).eq('from_id', user.id).eq('to_id', to).eq('kind', 'nudge').gte('created_at', since);
      if (count) return json({ error: 'You just nudged them' }, 429);
      recipients = [to]; title = `${first} nudged you 👋`; body = 'Focus with me?';
    } else if (kind === 'started') {
      const { data: fs } = await admin.from('follows').select('user_id').eq('friend_id', user.id);
      recipients = (fs || []).map(x => x.user_id);
      title = `${first} started focusing`; body = label ? `${String(label).slice(0, 60)}. Join them?` : 'Join them?';
    } else return json({ error: 'Unknown ping' }, 400);
    if (!recipients.length) return json({ sent: 0 });

    await admin.from('nudges').insert(recipients.map(r => ({ from_id: user.id, to_id: r, kind, body: `${title} · ${body}` })));

    let sent = 0;
    if (process.env.VAPID_PRIVATE_KEY) {
      webpush.setVapidDetails('mailto:anita3yan@gmail.com', VAPID_PUBLIC, process.env.VAPID_PRIVATE_KEY);
      const { data: subs } = await admin.from('push_subs').select('*').in('user_id', recipients);
      await Promise.all((subs || []).map(async s => {
        try { await webpush.sendNotification(s.sub, JSON.stringify({ title, body, tag: kind + user.id, url: '/?ping=' + kind })); sent++; }
        catch (e) { if (e.statusCode === 404 || e.statusCode === 410) await admin.from('push_subs').delete().eq('endpoint', s.endpoint); }
      }));
    }
    return json({ sent, saved: recipients.length });
  } catch (e) { console.error(e); return json({ error: 'Ping failed' }, 500); }
}
