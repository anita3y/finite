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
    let tier = 'yearly'; try { tier = (await request.json()).tier === 'monthly' ? 'monthly' : 'yearly'; } catch (_) {}
    const T = tier === 'monthly' ? { title: 'Finite+ Monthly', price: 3.99, days: 30 } : { title: 'Finite+ Yearly', price: 29.99, days: 365 };
    const cfg = await whop.checkoutConfigurations.create({
      ...(process.env.WHOP_ACCOUNT_ID ? { account_id: process.env.WHOP_ACCOUNT_ID } : {}),
      metadata: { finite_user_id: user.id, tier },
      redirect_url: `${origin}/?plus=1`,
      variant: {
        product_id: process.env.WHOP_PRODUCT_ID || 'prod_WepJ110fiNVL0',
        title: T.title,
        description: 'See where your focus went, every month.',
        initial_price: T.price,
        renewal_price: T.price,
        billing_period: T.days,
        currency: 'usd',
        billing_type: 'renewal',
      },
    });
    return json({ url: cfg.purchase_url, id: cfg.id, plan: cfg.variant?.id || null, env: process.env.WHOP_ENVIRONMENT === 'production' ? 'production' : 'sandbox' });
  } catch (e) {
    console.error('checkout error', e);
    const msg = e?.body?.error?.message || e?.message || 'Checkout failed';
    return json({ error: msg.slice(0, 160) }, 500);
  }
}
