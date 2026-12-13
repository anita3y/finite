// Creates a Whop sandbox checkout for Finite+ and returns its purchase_url.
// The Whop API key stays on the server (Vercel env var), never in the browser.
import { WhopClient, WhopEnvironment } from '@whop/sdk';
import { createClient } from '@supabase/supabase-js';

const SUPABASE_URL = 'https://fdmfdzbllxurepxyxubp.supabase.co';
const SUPABASE_ANON = 'sb_publishable_u8ZiOIlPn0FxFgldAxvoIg_pVQfjUpZ';

const json = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });

export async function POST(request) {
  try {
    const token = (request.headers.get('authorization') || '').replace(/^Bearer\s+/i, '');
    if (!token) return json({ error: 'Sign in first' }, 401);
    const sb = createClient(SUPABASE_URL, SUPABASE_ANON);
    const { data: { user }, error } = await sb.auth.getUser(token);
    if (error || !user) return json({ error: 'Sign in first' }, 401);

    const whop = new WhopClient({
      token: process.env.WHOP_API_KEY,
      environment: process.env.WHOP_ENVIRONMENT === 'production' ? WhopEnvironment.Production : WhopEnvironment.Sandbox,
    });
    const origin = new URL(request.url).origin;
    const cfg = await whop.checkoutConfigurations.create({
      ...(process.env.WHOP_ACCOUNT_ID ? { account_id: process.env.WHOP_ACCOUNT_ID } : {}),
      metadata: { finite_user_id: user.id },
      redirect_url: `${origin}/?plus=1`,
      variant: {
        title: 'Finite+',
        description: 'See where your focus went, every month.',
        initial_price: 4.99,
        currency: 'usd',
        billing_type: 'one_time',
      },
    });
    return json({ url: cfg.purchase_url, id: cfg.id, plan: cfg.variant?.id || null, env: process.env.WHOP_ENVIRONMENT === 'production' ? 'production' : 'sandbox' });
  } catch (e) {
    console.error('checkout error', e);
    return json({ error: e?.message || 'Checkout failed' }, 500);
  }
}
