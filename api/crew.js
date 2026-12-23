// POST   /api/crew  {action:"create", name, crewName, age13}        -> new crew + your member key
// POST   /api/crew  {action:"invite"}            (auth)            -> join link
// POST   /api/crew  {action:"join", crew, join, name, label, age13}  -> your member key
// GET    /api/crew                               (auth)            -> crew view
// PUT    /api/crew  {acts} | {name,label}        (auth)            -> save your workouts / profile
// POST   /api/crew  {action:"message"|"block"|"report", ...} (auth)
// DELETE /api/crew                               (auth)            -> leave and delete your data (deletes the crew if you're the last one)
import { id, sha, json, load, save, remove, auth, checkMessage, cleanActs, view } from "./_lib.js";
import { prune, deleteMemberPhotos, deletePhotos, paths } from "./photo.js";

const MAX = 12;
const name = (s) => String(s ?? "").trim().replace(/\s+/g, " ").slice(0, 30);
const LABELS = ["", "Girlfriend", "Boyfriend", "Partner", "Wife", "Husband", "Fiancé(e)", "Friend", "Best friend", "Training buddy"];

export async function GET(req) {
  const a = await auth(req); if (!a) return json({ error: "unauthorized" }, 401);
  if (await prune(a.crew)) await save(a.crew);
  return json(view(a.crew, a.memberId));
}

export async function PUT(req) {
  const a = await auth(req); if (!a) return json({ error: "unauthorized" }, 401);
  const b = await req.json().catch(() => ({}));
  if (b.acts) { a.me.acts = cleanActs(b.acts).sort((x, y) => y.d.localeCompare(x.d)); a.me.syncedAt = new Date().toISOString(); }
  if (b.name !== undefined && name(b.name)) a.me.name = name(b.name);
  if (b.label !== undefined && LABELS.includes(b.label)) a.me.label = b.label;
  await save(a.crew);
  return json(view(a.crew, a.memberId));
}

export async function POST(req) {
  const b = await req.json().catch(() => ({}));
  if (b.action === "create" || b.action === "join") {
    if (b.age13 !== true) return json({ error: "age" }, 400);
    if (!name(b.name)) return json({ error: "name" }, 400);
    let crew;
    if (b.action === "create") crew = { id: id(18), name: name(b.crewName) || `${name(b.name)}'s crew`, createdAt: new Date().toISOString(), joinKey: null, members: {}, messages: [], reports: [] };
    else {
      crew = await load(b.crew);
      if (!crew || !crew.joinKey || sha(b.join || "") !== crew.joinKey) return json({ error: "invite" }, 404);
      if (Object.keys(crew.members).length >= MAX) return json({ error: "full" }, 409);
    }
    const memberId = id(9), secret = id(24);
    crew.members[memberId] = { name: name(b.name), label: LABELS.includes(b.label) ? b.label : "", key: sha(secret), acts: [], joinedAt: new Date().toISOString(), blocked: [] };
    await save(crew);
    return json({ token: `${crew.id}.${memberId}.${secret}`, crew: view(crew, memberId) });
  }

  const a = await auth(req); if (!a) return json({ error: "unauthorized" }, 401);
  const { crew, me, memberId } = a;
  switch (b.action) {
    case "invite": {
      const join = id(12); crew.joinKey = sha(join); await save(crew); // a new link replaces the old one
      return json({ crew: crew.id, join });
    }
    case "message": {
      const c = checkMessage(b.text); if (c.error) return json(c, 400);
      crew.messages = [...(crew.messages || []), { id: id(8), from: memberId, name: me.name, text: c.text, at: new Date().toISOString() }].slice(-500);
      await save(crew); return json(view(crew, memberId));
    }
    case "block": {
      if (!crew.members[b.member] || b.member === memberId) return json({ error: "member" }, 400);
      me.blocked = [...new Set([...(me.blocked || []), b.member])]; await save(crew); return json(view(crew, memberId));
    }
    case "remove": { // anyone can remove someone they blocked from the crew; their data goes with them
      if (!(me.blocked || []).includes(b.member)) return json({ error: "block_first" }, 400);
      await deleteMemberPhotos(crew, b.member); delete crew.members[b.member]; crew.messages = crew.messages.filter((m) => m.from !== b.member); await save(crew); return json(view(crew, memberId));
    }
    case "report": {
      const ph = (crew.photos || []).find((p) => p.id === b.photo);
      if (ph) { crew.reports = [...(crew.reports || []), { photo: ph, path: paths.pathOf(crew.id, ph), by: memberId, at: new Date().toISOString() }].slice(-100); await save(crew); return json({ ok: true }); }
      const msg = crew.messages.find((m) => m.id === b.message); if (!msg) return json({ error: "message" }, 404);
      crew.reports = [...(crew.reports || []), { message: msg, by: memberId, at: new Date().toISOString() }].slice(-100);
      await save(crew); return json({ ok: true });
    }
  }
  return json({ error: "action" }, 400);
}

export async function DELETE(req) {
  const a = await auth(req); if (!a) return json({ error: "unauthorized" }, 401);
  await deleteMemberPhotos(a.crew, a.memberId);
  delete a.crew.members[a.memberId];
  a.crew.messages = (a.crew.messages || []).filter((m) => m.from !== a.memberId);
  if (!Object.keys(a.crew.members).length) { await deletePhotos((a.crew.photos || []).map((p) => paths.pathOf(a.crew.id, p))); await remove(a.crew.id); } else await save(a.crew);
  return json({ ok: true });
}
