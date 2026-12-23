// Shared helpers. Crews are JSON files in a private Vercel Blob store. Nobody has a password:
// each member holds a random secret (only its SHA-256 is stored), and invites carry a random join key.
import { createHash, randomBytes, timingSafeEqual } from "node:crypto";

export const id = (n = 16) => randomBytes(n).toString("base64url");
export const sha = (s) => createHash("sha256").update(String(s)).digest("hex");
export const same = (a, b) => a.length === b.length && timingSafeEqual(Buffer.from(a), Buffer.from(b));
export const json = (d, status = 200) => Response.json(d, { status, headers: { "cache-control": "no-store" } });

const mem = globalThis.__pc ??= new Map(); // local dev only, when no Blob store is connected
const useBlob = () => !!process.env.BLOB_READ_WRITE_TOKEN;

export async function load(crewId) {
  if (!/^[\w-]{16,32}$/.test(crewId || "")) return null;
  if (!useBlob()) return mem.get(crewId) ?? null;
  const { get } = await import("@vercel/blob");
  try { const r = await get(`crews/${crewId}.json`, { access: "private", useCache: false }); return r?.stream ? await new Response(r.stream).json() : null; }
  catch { return null; }
}
export async function save(crew) {
  if (!useBlob()) { mem.set(crew.id, structuredClone(crew)); return; }
  const { put } = await import("@vercel/blob");
  await put(`crews/${crew.id}.json`, JSON.stringify(crew), { access: "private", addRandomSuffix: false, allowOverwrite: true, contentType: "application/json" });
}
export async function remove(crewId) {
  if (!useBlob()) { mem.delete(crewId); return; }
  const { del } = await import("@vercel/blob");
  await del(`crews/${crewId}.json`).catch(() => {});
}

/** Reads "Bearer crewId.memberId.secret" and returns { crew, me } or null. */
export async function auth(req) {
  const m = /^Bearer ([\w-]+)\.([\w-]+)\.([\w-]+)$/.exec(req.headers.get("authorization") || "");
  if (!m) return null;
  const crew = await load(m[1]); const me = crew?.members?.[m[2]];
  if (!me || !same(me.key, sha(m[3]))) return null;
  return { crew, me, memberId: m[2] };
}

// Same rules as the iOS app (PowerCoupleCore/Safety.swift).
export function checkMessage(raw) {
  const t = String(raw ?? "").trim();
  if (!t) return { error: "empty" };
  if (t.length > 500) return { error: "too_long" };
  const low = t.toLowerCase();
  if (["kill yourself", "kys"].some((w) => low.includes(w))) return { error: "blocked" };
  if (/[\w.+-]+@[\w-]+\.[\w.]+/.test(low) || /\+?\d[\d\s().-]{8,}\d/.test(low)) return { error: "contact" };
  return { text: t };
}

const SPORTS = ["run", "ride", "swim", "walk", "strength", "other"];
/** Only what friends may see: sport, date, duration, distance, climb. Never routes, HR or places. */
export function cleanActs(list) {
  if (!Array.isArray(list)) return [];
  const n = (v, max) => (Number.isFinite(+v) && +v >= 0 && +v <= max ? Math.round(+v * 100) / 100 : 0);
  return list.filter((a) => SPORTS.includes(a?.s) && /^\d{4}-\d\d-\d\dT\d\d:\d\d$/.test(a?.d)).slice(0, 2000)
    .map((a) => ({ s: a.s, d: a.d, km: n(a.km, 1000), mt: n(a.mt, 360000), el: n(a.el, 20000), ...(/^\d{1,15}$/.test(String(a.id ?? "")) && { id: +a.id }) }));
}

/** Public view of a crew for one member: no keys, no other people's blocked lists. */
export function view(crew, memberId) {
  const me = crew.members[memberId];
  const blocked = new Set(me.blocked || []);
  return {
    id: crew.id, name: crew.name, me: memberId, pro: !!me.pro,
    members: Object.entries(crew.members).map(([mid, m]) => ({ id: mid, name: m.name, label: m.label || "", acts: m.acts || [], syncedAt: m.syncedAt || null })),
    messages: (crew.messages || []).filter((x) => !blocked.has(x.from)).slice(-200),
    photos: (crew.photos || []).filter((x) => !blocked.has(x.from)).map(({ id, from, at }) => ({ id, from, at })),
  };
}
