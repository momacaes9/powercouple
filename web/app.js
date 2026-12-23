import { parseTraining } from "/strava-parse.js";
const $ = (s) => document.querySelector(s), esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const st = { token: localStorage.getItem("pc.token"), units: localStorage.getItem("pc.units") || "km", tab: "today", crew: null, ob: { step: 0 } };
const KM = (k) => (st.units === "km" ? k : k / 1.609344), U = () => st.units;
const fmtT = (s) => { s = Math.round(s); const h = s / 3600 | 0, m = (s % 3600) / 60 | 0, x = s % 60; return h ? `${h}:${String(m).padStart(2, "0")}:${String(x).padStart(2, "0")}` : `${m}:${String(x).padStart(2, "0")}`; };
const fmtP = (s) => { s = Math.round(st.units === "km" ? s : s * 1.609344); return `${s / 60 | 0}:${String(s % 60).padStart(2, "0")}`; };
const EM = { run: "🏃", ride: "🚴", swim: "🏊", walk: "🚶", strength: "🏋️", other: "🧘" };
async function api(method, body) {
  const r = await fetch("/api/crew", { method, headers: { "content-type": "application/json", ...(st.token && { authorization: `Bearer ${st.token}` }) }, ...(body && { body: JSON.stringify(body) }) });
  const j = await r.json().catch(() => ({})); if (r.status === 401) { localStorage.removeItem("pc.token"); st.token = null; } if (!r.ok) throw Object.assign(new Error(j.error || "error"), { j }); return j;
}

// ---------- the same rules as the iOS app and the Strava dashboard ----------
const day = (d) => d.slice(0, 10), dt = (d) => new Date(d), today = () => new Date().toISOString().slice(0, 10);
const valid = (a) => a.s === "run" && a.km >= 1 && a.mt / a.km >= 300 && a.mt / a.km <= 420;
function streak(acts) { const days = new Set(acts.map((a) => day(a.d))); let d = new Date(); const k = (x) => x.toISOString().slice(0, 10); if (!days.has(k(d))) d.setDate(d.getDate() - 1); let n = 0; while (days.has(k(d))) { n++; d.setDate(d.getDate() - 1); } return n; }
// days in a row where EVERY person in the crew showed up (a workout or a photo)
function coupleStreak(crew) {
  const by = crew.members.map((m) => new Set([...m.acts.map((a) => day(a.d)), ...(crew.photos || []).filter((p) => p.from === m.id).map((p) => p.at.slice(0, 10))]));
  const all = (k) => by.every((s) => s.has(k)); let d = new Date(); const k = (x) => x.toISOString().slice(0, 10);
  if (!all(k(d))) d.setDate(d.getDate() - 1); let n = 0; while (all(k(d))) { n++; d.setDate(d.getDate() - 1); } return n;
}
// re-encode in the browser: max 1280 px, JPEG. This drops EXIF metadata, including GPS location.
async function toSafeJpeg(file) {
  const img = await createImageBitmap(file, { imageOrientation: "from-image" });
  const s = Math.min(1, 1280 / Math.max(img.width, img.height)), c = document.createElement("canvas");
  c.width = Math.round(img.width * s); c.height = Math.round(img.height * s); c.getContext("2d").drawImage(img, 0, 0, c.width, c.height);
  return new Promise((r) => c.toBlob(r, "image/jpeg", 0.8));
}
const photoCache = new Map();
async function photoURL(pid) {
  if (!photoCache.has(pid)) photoCache.set(pid, fetch(`/api/photo?id=${pid}`, { headers: { authorization: `Bearer ${st.token}` } }).then((r) => (r.ok ? r.blob() : null)).then((b) => (b ? URL.createObjectURL(b) : null)));
  return photoCache.get(pid);
}
function weekStart() { const d = new Date(); d.setHours(0, 0, 0, 0); d.setDate(d.getDate() - ((d.getDay() + 6) % 7)); return d; }
const inWeek = (acts) => acts.filter((a) => dt(a.d) >= weekStart());
const sumKm = (acts) => acts.filter((a) => ["run", "ride", "swim", "walk"].includes(a.s)).reduce((t, a) => t + a.km, 0);
function avgPace(acts) { const r = acts.filter(valid), k = r.reduce((t, a) => t + a.km, 0); return k ? r.reduce((t, a) => t + a.mt, 0) / k : null; }
const Y = new Date().getFullYear();
const CH = [
  { id: "1000", e: "🏛️", t: `1000 km in ${Y}`, from: `${Y}-01-01`, to: `${Y + 1}-01-01`, target: 1000, f: (a) => sumKm(a) },
  { id: "xmas", e: "🎄", t: "Christmas Lock-In", sub: "move 20 of the 24 days", from: `${Y}-12-01`, to: `${Y}-12-25`, target: 20, f: (a) => new Set(a.map((x) => day(x.d))).size },
  { id: "summer", e: "☀️", t: "Summer 2027 Shape", sub: "60 workouts", from: "2027-03-01", to: "2027-06-21", target: 60, f: (a) => a.length },
];
const chProg = (c, acts) => c.f(acts.filter((a) => a.d >= c.from && a.d < c.to));

// ---------- onboarding ----------
let joinLink = /#join=([\w-]+)\.([\w-]+)/.exec(location.hash);
function onboarding() {
  const o = st.ob, J = joinLink;
  const steps = [
    () => `<div class="logo"><img src="/logo.svg" alt="">PowerCouple</div><h1>${J ? "You've been invited 💞" : "Lock in together."}</h1>
      <p class="m">Your workouts and your person's, side by side. Strava, Garmin or any app. No passwords, no ads, no tracking.</p>
      <label for="n">What's your name?</label><input id="n" maxlength="30" autocomplete="given-name" value="${esc(o.name || "")}">
      <label class="chk"><input type="checkbox" id="age" ${o.age ? "checked" : ""}> I'm 13 or older</label>
      <p class="s m">If you're under 18, use PowerCouple with a parent or guardian's OK.</p>
      <div class="err" id="err"></div><button class="go" id="next">Continue</button>
      <p class="s m">By continuing you agree to the <a href="/legal/terms" style="color:var(--b)">Terms</a> and <a href="/legal/privacy" style="color:var(--b)">Privacy Policy</a>.</p>`,
    () => `<h1>Who's your power couple?</h1><p class="m">Everyone's welcome. You can invite people next.</p>
      ${[["partner", "💞 My partner", "any couple"], ["friends", "🤝 Friends", "keep each other honest"], ["group", "👥 A group", "family, team, polycule — any crew"], ["solo", "🧍 Just me", "for now"]]
        .map(([k, t, s]) => `<button class="opt ${o.mode === k ? "on" : ""}" data-mode="${k}"><b>${t}</b><br><span class="s m">${s}</span></button>`).join("")}
      ${o.mode === "partner" ? `<label for="lab">They are my… (optional)</label><select id="lab">${["", "Girlfriend", "Boyfriend", "Partner", "Wife", "Husband", "Fiancé(e)"].map((l) => `<option ${o.label === l ? "selected" : ""} value="${l}">${l || "Prefer not to say"}</option>`).join("")}</select>` : ""}
      <div class="err" id="err"></div><button class="go" id="next" ${o.mode ? "" : "disabled"}>${J ? "Join" : "Create our space"}</button>`,
  ];
  $("#root").innerHTML = steps[o.step]();
  $("#nav").hidden = true;
  document.querySelectorAll("[data-mode]").forEach((b) => (b.onclick = () => { o.mode = b.dataset.mode; onboarding(); }));
  $("#lab")?.addEventListener("change", (e) => (o.label = e.target.value));
  $("#next").onclick = async () => {
    if (o.step === 0) {
      o.name = $("#n").value.trim(); o.age = $("#age").checked;
      if (!o.name) return ($("#err").textContent = "Add your name.");
      if (!o.age) return ($("#err").textContent = "PowerCouple is for people 13 and older.");
      if (J) o.mode = "partner";
      o.step = 1; return onboarding();
    }
    try {
      const r = await api("POST", J ? { action: "join", crew: J[1], join: J[2], name: o.name, label: o.label || "", age13: true } : { action: "create", name: o.name, label: o.label || "", age13: true });
      st.token = r.token; localStorage.setItem("pc.token", r.token); joinLink = null; st.crew = r.crew; history.replaceState(null, "", "/app");
      st.tab = J ? "couple" : "sync"; render();
    } catch (e) { $("#err").textContent = { invite: "This invite link expired. Ask for a new one.", full: "This crew is full (12 people)." }[e.message] || "Something went wrong. Try again."; }
  };
}

// ---------- tabs ----------
const meM = () => st.crew.members.find((m) => m.id === st.crew.me);
const others = () => st.crew.members.filter((m) => m.id !== st.crew.me);
const TABS = { today: ["🔥", "Today"], couple: ["💞", "Couple"], challenges: ["🏆", "Challenges"], sync: ["⇪", "Sync"], me: ["👤", "Me"] };

function today_() {
  const me = meM(), a = me.acts, w = inWeek(a), ws = weekStart(), p = avgPace(a);
  const dots = [...Array(7)].map((_, i) => { const d = new Date(ws); d.setDate(d.getDate() + i); const k = d.toISOString().slice(0, 10); return `<i class="${a.some((x) => day(x.d) === k) ? "on" : ""}">${"MTWTFSS"[i]}</i>`; }).join("");
  return `<h1>Hey ${esc(me.name)} 👋</h1><p class="m">${me.syncedAt ? `Synced with Strava ${ago(me.syncedAt)}` : "Sync your workouts to get started →"}</p>
    <div class="row"><div class="card"><div class="big">🔥 ${streak(a)}</div><span class="s m">day streak</span></div><div class="card"><div class="big">${KM(sumKm(w)).toFixed(1)}</div><span class="s m">${U()} this week</span></div></div>
    <div class="card"><b>This week</b><div class="dots">${dots}</div><div class="row s m"><span>⏱ ${fmtT(w.reduce((t, x) => t + x.mt, 0))}</span><span>🏃 ${p ? fmtP(p) + "/" + U() : "–"} avg*</span><span>${w.length} workouts</span></div>
    <p class="s m">*Runs ≥1 km between 5:00 and 7:00/km, so treadmill and GPS glitches don't count.</p></div>
    <h2>Recent</h2>${a.slice(0, 8).map((x) => `<div class="card row" style="align-items:center"><span style="flex:0">${EM[x.s]}</span><span>${dt(x.d).toLocaleDateString(undefined, { weekday: "short", month: "short", day: "numeric" })}<br><span class="s m">${fmtT(x.mt)}</span></span><b style="text-align:right">${x.km ? KM(x.km).toFixed(2) + " " + U() : ""}</b></div>`).join("") || `<p class="m">No workouts yet.</p>`}`;
}

function couple_() {
  const ms = st.crew.members, me = st.crew.me;
  const people = ms.map((m, i) => { const c = i % 2 ? "var(--p)" : "var(--b)", w = inWeek(m.acts), last = m.acts[0];
    return `<div class="card"><div class="who"><span class="av" style="background:${c}">${esc(m.name[0])}</span><span><b>${esc(m.name)}${m.id === me ? " (you)" : ""}</b><br><span class="s m">${m.id !== me && ms.length === 2 && meM().label ? "your " + esc(meM().label.toLowerCase()) : ""}</span></span>
      <span style="margin-left:auto;text-align:right"><b>🔥 ${streak(m.acts)}</b><br><span class="s m">${KM(sumKm(w)).toFixed(1)} ${U()} this week</span></span></div>
      ${last ? `<p class="s m" style="margin:8px 0 0">Last: ${EM[last.s]} ${fmtT(last.mt)} · ${ago(last.d + ":00")}</p>` : ""}</div>`; }).join("");
  const msgs = st.crew.messages.map((m) => `<div class="msg ${m.from === me ? "me" : ""}">${m.from === me ? "" : `<small>${esc(m.name)}</small>`}${esc(m.text)}
      ${m.from === me ? "" : `<button class="x" data-menu="${m.id}" aria-label="Report or block">⋯</button>`}</div>`).join("");
  return `<h1>${others().length ? "Your crew" : "Invite your person 💞"}</h1>
    ${others().length ? "" : `<p class="m">They'll get a private link. They see your streak, weekly distance and last workouts — never routes, heart rate or places.</p>`}
    <button class="go" id="invite">${others().length ? "Invite someone else" : "Create invite link"}</button><p class="s ok" id="inv"></p>
    ${others().length ? `<div class="card" style="text-align:center"><div class="big">💞 ${coupleStreak(st.crew)}</div><span class="s m">couple streak · days you all showed up</span></div>` : ""}
    <div class="card"><b>📸 Daily check-in</b><p class="s m">A photo a day keeps the streak alive. Only your crew sees it, location data is removed, and it disappears after 7 days.</p>
      <label class="btn go" style="margin:0" for="ph">Post today's photo</label><input id="ph" type="file" accept="image/*" capture="user" hidden><div class="err" id="pherr"></div>
      <div class="pics">${(st.crew.photos || []).slice().reverse().map((p) => { const m = ms.find((x) => x.id === p.from); return `<figure><img data-pid="${p.id}" alt="Check-in from ${esc(m?.name)}"><figcaption>${esc(m?.name)} · ${ago(p.at)} ${p.from === me ? `<button class="x" data-delph="${p.id}" aria-label="Delete photo">🗑</button>` : `<button class="x" data-repph="${p.id}" aria-label="Report photo">⚑</button>`}</figcaption></figure>`; }).join("")}</div></div>
    ${people}<h2>Messages</h2>${msgs || `<p class="m s">Say hi 👋</p>`}
    <div class="chips">${["🔒 lock in", "💪 go!", "🏃 run today?", "❤️ proud of you"].map((q) => `<button data-q="${q}">${q}</button>`).join("")}</div>
    <div class="row"><input id="draft" maxlength="500" placeholder="Message" aria-label="Message"><button id="send" style="flex:0">Send</button></div><div class="err" id="merr"></div>`;
}

function challenges_() {
  return `<h1>Challenges</h1><p class="m">Your crew, racing the same goals.</p>` + CH.map((c) => {
    const rows = st.crew.members.map((m) => ({ m, p: chProg(c, m.acts) })).sort((x, y) => y.p - x.p);
    const mine = chProg(c, meM().acts);
    return `<div class="card"><b>${c.e} ${c.t}</b> <span class="s m">${c.sub || ""}</span><div class="bar" style="margin:10px 0"><i style="width:${Math.min(100, (mine / c.target) * 100)}%"></i></div>
      <table>${rows.map(({ m, p }, i) => `<tr><td>${i + 1}. ${esc(m.name)}</td><td>${c.id === "1000" ? Math.round(KM(p)) + " / " + Math.round(KM(c.target)) + " " + U() : p + " / " + c.target}</td></tr>`).join("")}</table></div>`;
  }).join("");
}

function sync_() {
  const bm = `javascript:${encodeURIComponent(`(()=>{if(!/strava\\.com\\/athlete\\/training/.test(location.href)){location.href='https://www.strava.com/athlete/training';return}const r=[...document.querySelectorAll('tr')].map(t=>{const a=t.querySelector("a[href*='/activities/']"),i=a&&(a.getAttribute('href').match(/activities\\/(\\d+)/)||[])[1],c=[...t.querySelectorAll('td')].map(d=>d.innerText.trim().replace(/\\s+/g,' '));return i&&c.length>=5?[i,...c.slice(0,6)].join('\\t'):null}).filter(Boolean);if(!r.length){alert('No activities on this page.');return}window.open('${location.origin}/app#import='+btoa(unescape(encodeURIComponent(r.join('\\n')))),'_blank')})()`)}`;
  return `<h1>Sync from Strava</h1><p class="m">Strava's API is paid, so PowerCouple reads the training page in <b>your</b> browser — the same way as the auto-report dashboard. Nothing is sent to Strava, and your Strava login never touches us.</p>
    <div class="card"><b>Fastest: one-click button</b><ol class="s m"><li>Drag this button to your bookmarks bar: <a class="btn" style="padding:6px 12px;background:var(--g)" href="${esc(bm)}">⇪ PowerCouple sync</a></li><li>Open <a style="color:var(--b)" href="https://www.strava.com/athlete/training" target="_blank" rel="noopener">strava.com/athlete/training</a> (logged in, on a computer).</li><li>Click the bookmark. Done.</li></ol></div>
    <div class="card"><b>Or copy & paste</b><p class="s m">Select the whole list on the training page, copy, paste here.</p><textarea id="paste" rows="6" placeholder="Paste the list here"></textarea>
    <div class="err" id="serr"></div><p class="s ok" id="sok"></p><button class="go" id="sync">Sync</button></div>
    <p class="s m">Only sport, date, time, distance and climb are saved. Garmin duplicates are removed.</p>`;
}

function me_() {
  const me = meM();
  return `<h1>Me</h1><div class="card"><label for="nm">Name</label><input id="nm" maxlength="30" value="${esc(me.name)}">
    <label for="un">Units</label><select id="un"><option value="km" ${U() === "km" ? "selected" : ""}>Kilometers</option><option value="mi" ${U() === "mi" ? "selected" : ""}>Miles</option></select></div>
    <div class="card"><b>PowerCouple Pro</b> ${st.crew.pro ? `<span class="ok">· active ✓</span>` : ""}<p class="s m">A personalized training week and race predictions. US$19.99/month, cancel anytime. Have a code? Enter it at checkout.</p>
      ${st.crew.pro ? "" : `<button class="go" id="pro">Start Pro</button>`}<div class="err" id="perr"></div></div>
    ${st.crew.pro ? plan() : ""}
    <div class="card s"><a style="color:var(--b)" href="/legal/privacy">Privacy Policy</a> · <a style="color:var(--b)" href="/legal/terms">Terms</a> · <a style="color:var(--b)" href="mailto:support@powercouple.app">Support</a></div>
    <button id="del" style="width:100%;background:#2a1014;color:#ff8a8a">Delete my account and data</button>
    <p class="s m">Removes you, your workouts and your messages from the crew right away.</p>`;
}

function plan() {
  const a = meM().acts, easy = avgPace(a) || 400, long = Math.min(18, Math.max(3, Math.round(Math.max(3, ...a.filter(valid).map((x) => x.km)) * 1.1 * 2) / 2));
  const P = (s) => fmtP(s) + "/" + U(), K = (k) => KM(k).toFixed(1) + " " + U();
  const d = [["Mon", "🏃 Easy run", `${K(long * 0.45)} at ${P(easy + 20)}`], ["Tue", "🏋️ Strength", "30 min legs + core"], ["Wed", "🏃 Intervals", `6 × 400 m at ${P(easy - 50)}`], ["Thu", "😴 Rest", ""], ["Fri", "🏃 Tempo", `${K(long * 0.4)}, middle third at ${P(easy - 25)}`], ["Sat", "🏃 Long run", `${K(long)} at ${P(easy + 25)}`], ["Sun", "🧘 Mobility", "20 min"]];
  return `<div class="card"><b>Your week</b><table>${d.map(([x, t, s]) => `<tr><td><b>${x}</b> ${t}<br><span class="s m">${s}</span></td><td></td></tr>`).join("")}</table></div>`;
}

function ago(iso) { const m = (Date.now() - Date.parse(iso)) / 6e4; return m < 2 ? "just now" : m < 90 ? `${Math.round(m)} min ago` : m < 2880 ? `${Math.round(m / 60)} h ago` : `${Math.round(m / 1440)} days ago`; }

async function doSync(text) {
  const L = parseTraining(text); if (!L.length) return 0;
  const prev = meM().acts.filter((p) => !L.some((a) => (a.id && a.id === p.id) || (day(a.d) === day(p.d) && a.s === p.s && Math.abs(a.km - p.km) < 0.1)));
  st.crew = await api("PUT", { acts: [...L, ...prev] }); return L.length;
}

function render() {
  if (!st.token) return onboarding();
  if (!st.crew) { api("GET").then((c) => { st.crew = c; render(); }).catch(() => render()); $("#root").innerHTML = `<p class="m">Loading…</p>`; return; }
  $("#root").innerHTML = { today: today_, couple: couple_, challenges: challenges_, sync: sync_, me: me_ }[st.tab]();
  const nav = $("#nav"); nav.hidden = false;
  nav.innerHTML = Object.entries(TABS).map(([k, [i, t]]) => `<button class="${st.tab === k ? "on" : ""}" data-tab="${k}"><b>${i}</b>${t}</button>`).join("");
  nav.querySelectorAll("button").forEach((b) => (b.onclick = async () => { st.tab = b.dataset.tab; render(); scrollTo(0, 0); if (st.tab !== "sync") { st.crew = await api("GET").catch(() => st.crew); render(); } }));
  wire();
}

function wire() {
  $("#invite")?.addEventListener("click", async () => { const r = await api("POST", { action: "invite" }); const url = `${location.origin}/app#join=${r.crew}.${r.join}`;
    $("#inv").textContent = "Link ready (it replaces any older link): " + url;
    if (navigator.share) navigator.share({ title: "PowerCouple", text: "Lock in with me 💞", url }).catch(() => {}); else navigator.clipboard?.writeText(url).catch(() => {}); });
  const send = async (t) => { try { st.crew = await api("POST", { action: "message", text: t }); render(); } catch (e) { $("#merr").textContent = { contact: "Keep phone numbers and e-mails out of chat.", too_long: "Keep it under 500 characters.", blocked: "Let's keep it kind." }[e.message] || ""; } };
  document.querySelectorAll("[data-q]").forEach((b) => (b.onclick = () => send(b.dataset.q)));
  $("#send")?.addEventListener("click", () => send($("#draft").value));
  $("#draft")?.addEventListener("keydown", (e) => e.key === "Enter" && send(e.target.value));
  document.querySelectorAll("[data-menu]").forEach((b) => (b.onclick = async () => {
    const m = st.crew.messages.find((x) => x.id === b.dataset.menu);
    const c = prompt(`Message from ${m.name}:\n“${m.text}”\n\nType 1 to report it, 2 to block ${m.name}, 3 to block and remove ${m.name} from the crew.`);
    if (c === "1") { await api("POST", { action: "report", message: m.id }); alert("Thanks. We review reports within 24 hours."); }
    if (c === "2" || c === "3") { st.crew = await api("POST", { action: "block", member: m.from }); if (c === "3") st.crew = await api("POST", { action: "remove", member: m.from }); render(); }
  }));
  document.querySelectorAll("img[data-pid]").forEach(async (im) => { const u = await photoURL(im.dataset.pid); if (u) im.src = u; else im.closest("figure").remove(); });
  $("#ph")?.addEventListener("change", async (e) => {
    const f = e.target.files[0]; if (!f) return; $("#pherr").textContent = "Uploading…";
    try { const jpg = await toSafeJpeg(f);
      const r = await fetch("/api/photo", { method: "POST", headers: { authorization: `Bearer ${st.token}`, "content-type": "image/jpeg" }, body: jpg });
      const j = await r.json().catch(() => ({}));
      if (!r.ok) return ($("#pherr").textContent = { limit: "That's 3 today — come back tomorrow 📸", too_big: "That photo is too big.", jpeg_only: "Use a photo (JPEG/PNG/HEIC)." }[j.error] || "Couldn't upload. Try again.");
      st.crew = await api("GET"); render();
    } catch { $("#pherr").textContent = "Couldn't read that photo."; }
  });
  document.querySelectorAll("[data-delph]").forEach((b) => (b.onclick = async () => { if (!confirm("Delete this photo?")) return; await fetch(`/api/photo?id=${b.dataset.delph}`, { method: "DELETE", headers: { authorization: `Bearer ${st.token}` } }); st.crew = await api("GET"); render(); }));
  document.querySelectorAll("[data-repph]").forEach((b) => (b.onclick = async () => { if (!confirm("Report this photo? We review reports within 24 hours.")) return; await api("POST", { action: "report", photo: b.dataset.repph }); alert("Thanks for reporting."); }));
  $("#sync")?.addEventListener("click", async () => { $("#serr").textContent = ""; const n = await doSync($("#paste").value).catch(() => -1);
    if (n > 0) $("#sok").textContent = `${n} workouts synced ✓`; else $("#serr").textContent = n < 0 ? "Couldn't save. Try again." : "No workouts found. Copy the rows of the training table."; });
  $("#nm")?.addEventListener("change", async (e) => { st.crew = await api("PUT", { name: e.target.value }); });
  $("#un")?.addEventListener("change", (e) => { st.units = e.target.value; localStorage.setItem("pc.units", st.units); render(); });
  $("#pro")?.addEventListener("click", async () => { try { const r = await fetch("/api/checkout", { method: "POST", headers: { authorization: `Bearer ${st.token}` } }).then((r) => r.json()); if (r.url) location.href = r.url; else $("#perr").textContent = "Pro on the web isn't open yet. Use the iPhone app."; } catch { $("#perr").textContent = "Try again."; } });
  $("#del")?.addEventListener("click", async () => { if (!confirm("Delete your account and data? This can't be undone.")) return; await api("DELETE"); localStorage.removeItem("pc.token"); st.token = null; st.crew = null; st.ob = { step: 0 }; render(); });
}

// bookmarklet landing: #import=<base64 rows "id\tsport\tdate\tname\ttime\tdist\telev">
const imp = /#import=([^&]+)/.exec(location.hash);
if (imp && st.token) {
  history.replaceState(null, "", "/app");
  try {
    const txt = decodeURIComponent(escape(atob(imp[1])));
    const md = txt.split("\n").map((l) => { const [i, ...c] = l.split("\t"); c[2] = `[${c[2]}](https://www.strava.com/activities/${i})`; return c.join("\t"); }).join("\n");
    st.crew = await api("GET"); const n = await doSync(md); st.tab = "today"; render(); if (n) setTimeout(() => alert(`${n} workouts synced from Strava ✓`), 50);
  } catch { render(); }
} else render();
setInterval(() => { if (st.token && st.crew && st.tab === "couple" && document.visibilityState === "visible" && !document.activeElement?.matches("input")) api("GET").then((c) => { st.crew = c; render(); }).catch(() => {}); }, 20000);
