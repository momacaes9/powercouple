// Stripe tells us when Pro starts or ends. Every call is checked against STRIPE_WEBHOOK_SECRET before anything changes.
import { createHmac } from "node:crypto";
import { load, save, same, json } from "./_lib.js";

function verified(raw, header, secret) {
  const p = Object.fromEntries((header || "").split(",").map((kv) => kv.split("=")));
  if (!p.t || !p.v1 || Math.abs(Date.now() / 1000 - +p.t) > 300) return false;
  return same(createHmac("sha256", secret).update(`${p.t}.${raw}`).digest("hex"), p.v1);
}

async function setPro(ref, on) {
  const [crewId, memberId] = String(ref || "").split(".");
  const crew = await load(crewId); if (!crew?.members?.[memberId]) return;
  crew.members[memberId].pro = on; await save(crew);
}

export async function POST(req) {
  const raw = await req.text();
  if (!process.env.STRIPE_WEBHOOK_SECRET || !verified(raw, req.headers.get("stripe-signature"), process.env.STRIPE_WEBHOOK_SECRET)) return json({ error: "signature" }, 400);
  const e = JSON.parse(raw), o = e.data?.object || {};
  if (e.type === "checkout.session.completed") await setPro(o.client_reference_id, true);
  if (e.type === "customer.subscription.deleted") await setPro(o.metadata?.member, false);
  if (e.type === "customer.subscription.updated") await setPro(o.metadata?.member, ["active", "trialing"].includes(o.status));
  return json({ received: true });
}
