// Web-only Pro (the iOS app uses Apple In-App Purchase). Stripe Checkout, hosted by Stripe: no card data touches this site.
// Env: STRIPE_SECRET_KEY, STRIPE_PRICE_ID (US$19.99/month). Promotion code MONICA is created in the Stripe dashboard.
import { auth, json } from "./_lib.js";

export async function POST(req) {
  const a = await auth(req); if (!a) return json({ error: "unauthorized" }, 401);
  if (!process.env.STRIPE_SECRET_KEY || !process.env.STRIPE_PRICE_ID) return json({ error: "not_configured" }, 503);
  const origin = new URL(req.url).origin;
  const body = new URLSearchParams({
    mode: "subscription", "line_items[0][price]": process.env.STRIPE_PRICE_ID, "line_items[0][quantity]": "1",
    allow_promotion_codes: "true", client_reference_id: `${a.crew.id}.${a.memberId}`,
    "subscription_data[metadata][member]": `${a.crew.id}.${a.memberId}`,
    success_url: `${origin}/app?pro=1`, cancel_url: `${origin}/app`,
  });
  const r = await fetch("https://api.stripe.com/v1/checkout/sessions", { method: "POST", body, headers: { authorization: `Bearer ${process.env.STRIPE_SECRET_KEY}` } });
  const s = await r.json();
  return r.ok ? json({ url: s.url }) : json({ error: "stripe" }, 502);
}
