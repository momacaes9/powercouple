// Daily photo check-ins, visible only to your crew.
// Safety rules:
//  - Only JPEG; max 1.5 MB; max 3 a day per person. The browser re-encodes before upload, which removes EXIF/GPS.
//  - Stored in a PRIVATE Blob store under an unguessable path. There is no public URL: every view goes through
//    this function, which checks the member key, the crew, and blocks.
//  - Photos delete themselves after 7 days. Leaving or deleting your account deletes yours right away.
import { id, json, auth, load, save } from "./_lib.js";

const TTL = 7 * 864e5, MAX_BYTES = 1.5 * 1024 * 1024, PER_DAY = 3;
const useBlob = () => !!process.env.BLOB_READ_WRITE_TOKEN;
const mem = globalThis.__pcPhotos ??= new Map(); // local dev only

async function putPhoto(path, bytes) {
  if (!useBlob()) return void mem.set(path, bytes);
  const { put } = await import("@vercel/blob");
  await put(path, bytes, { access: "private", addRandomSuffix: false, contentType: "image/jpeg" });
}
async function getPhoto(path) {
  if (!useBlob()) return mem.get(path) ?? null;
  const { get } = await import("@vercel/blob");
  const r = await get(path, { access: "private", useCache: false }).catch(() => null);
  return r?.stream ? new Uint8Array(await new Response(r.stream).arrayBuffer()) : null;
}
export async function deletePhotos(paths) {
  if (!paths.length) return;
  if (!useBlob()) return paths.forEach((p) => mem.delete(p));
  const { del } = await import("@vercel/blob");
  await del(paths).catch(() => {});
}
const pathOf = (crewId, p) => `photos/${crewId}/${p.id}.jpg`;

/** Removes expired photos (called whenever a crew is read). Returns true when something changed. */
export async function prune(crew) {
  const now = Date.now(), old = (crew.photos || []).filter((p) => now - Date.parse(p.at) > TTL);
  if (!old.length) return false;
  await deletePhotos(old.map((p) => pathOf(crew.id, p)));
  crew.photos = crew.photos.filter((p) => !old.includes(p));
  return true;
}

export async function POST(req) {
  const a = await auth(req); if (!a) return json({ error: "unauthorized" }, 401);
  const { crew, memberId } = a;
  const len = +req.headers.get("content-length") || 0;
  if (len > MAX_BYTES) return json({ error: "too_big" }, 413);
  const bytes = new Uint8Array(await req.arrayBuffer());
  if (bytes.length > MAX_BYTES || bytes.length < 1000) return json({ error: "size" }, 400);
  if (!(bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff)) return json({ error: "jpeg_only" }, 415);
  const today = new Date().toISOString().slice(0, 10);
  if ((crew.photos || []).filter((p) => p.from === memberId && p.at.startsWith(today)).length >= PER_DAY) return json({ error: "limit" }, 429);
  await prune(crew);
  const p = { id: id(18), from: memberId, at: new Date().toISOString() };
  await putPhoto(pathOf(crew.id, p), bytes);
  crew.photos = [...(crew.photos || []), p];
  await save(crew);
  return json({ ok: true, id: p.id });
}

export async function GET(req) {
  const a = await auth(req); if (!a) return json({ error: "unauthorized" }, 401);
  const pid = new URL(req.url).searchParams.get("id");
  const p = (a.crew.photos || []).find((x) => x.id === pid);
  if (!p || (a.me.blocked || []).includes(p.from) || Date.now() - Date.parse(p.at) > TTL) return json({ error: "not_found" }, 404);
  const bytes = await getPhoto(pathOf(a.crew.id, p)); if (!bytes) return json({ error: "not_found" }, 404);
  return new Response(bytes, { headers: { "content-type": "image/jpeg", "cache-control": "private, no-store", "x-content-type-options": "nosniff", "content-disposition": "inline" } });
}

export async function DELETE(req) {
  const a = await auth(req); if (!a) return json({ error: "unauthorized" }, 401);
  const pid = new URL(req.url).searchParams.get("id");
  const p = (a.crew.photos || []).find((x) => x.id === pid && x.from === a.memberId);
  if (!p) return json({ error: "not_found" }, 404);
  await deletePhotos([pathOf(a.crew.id, p)]);
  a.crew.photos = a.crew.photos.filter((x) => x !== p); await save(a.crew);
  return json({ ok: true });
}

/** Deletes every photo a member posted (account deletion, removal from a crew). */
export async function deleteMemberPhotos(crew, memberId) {
  const mine = (crew.photos || []).filter((p) => p.from === memberId);
  await deletePhotos(mine.map((p) => pathOf(crew.id, p)));
  crew.photos = (crew.photos || []).filter((p) => p.from !== memberId);
}
export const paths = { pathOf };
