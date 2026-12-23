// Reads the list on strava.com/athlete/training (copied and pasted) into the site's activity shape.
// Works on the HTML from the clipboard (keeps the activity links) or on plain tab-separated text.
const SPORT = { run: "run", "trail run": "run", "virtual run": "run", ride: "ride", "virtual ride": "ride", "e-bike ride": "ride", "mountain bike ride": "ride", "gravel ride": "ride",
  swim: "swim", walk: "walk", hike: "walk", "weight training": "strength", crossfit: "strength", workout: "other", yoga: "other", pilates: "other", elliptical: "other" };
const secs = (t) => t.split(":").reduce((a, b) => a * 60 + +b, 0);
const km = (v, u) => { const n = parseFloat(v.replace(/,/g, "")); return u === "m" ? n / 1000 : u === "mi" ? n * 1.609344 : u === "yd" ? n * 0.0009144 : n; };
const DEFAULT = /^(Morning|Afternoon|Evening|Night|Lunch) (Run|Ride|Walk|Hike|Swim)$/i;

function row(cells, id) {
  // cells: sport, date, name, time, distance, elevation (more columns are ignored)
  const [sp, date, name, time, distTxt, elTxt = "0 m"] = cells.map((c) => c.trim());
  const s = SPORT[sp?.toLowerCase()];
  const dm = /(\d{1,2})\/(\d{1,2})\/(\d{4})/.exec(date || "");
  if (!s || !dm || !/^\d+(:\d+){1,2}$/.test(time || "")) return null;
  const d = `${dm[3]}-${dm[1].padStart(2, "0")}-${dm[2].padStart(2, "0")}`;
  const dist = /([\d.,]+)\s*(km|mi|m|yd)\b/.exec(distTxt || "") || [0, "0", "km"];
  const el = /([\d.,]+)\s*(m|ft)\b/.exec(elTxt) || [0, "0", "m"];
  const mt = secs(time);
  return { id: id ? +id : undefined, url: id ? `https://www.strava.com/activities/${id}` : undefined, n: name, s, d: `${d}T12:00`, day: d,
    km: +km(dist[1], dist[2]).toFixed(2), mt, et: mt, el: Math.round(parseFloat(el[1].replace(/,/g, "")) * (el[2] === "ft" ? 0.3048 : 1)), src: "Strava", raw: sp };
}

export function parseTraining(text = "", html = "") {
  let out = [];
  if (html && /<tr/i.test(html) && typeof DOMParser !== "undefined") {
    const doc = new DOMParser().parseFromString(html, "text/html");
    for (const tr of doc.querySelectorAll("tr")) {
      const tds = [...tr.querySelectorAll("td")];
      const id = /activities\/(\d+)/.exec(tr.innerHTML)?.[1];
      const r = row(tds.map((td) => td.textContent), id);
      if (r) out.push(r);
    }
  }
  if (!out.length) {
    for (const line of text.split(/\r?\n/)) {
      const md = /\[(.+?)\]\(https?:\/\/www\.strava\.com\/activities\/(\d+)\)/.exec(line);
      const cells = (md ? line.replace(md[0], md[1]) : line).split("\t").filter((c, i, a) => c.trim() || i < 6);
      const r = row(cells.length >= 5 ? cells : line.split(/\s{2,}/), md?.[2]);
      if (r) out.push(r);
    }
  }
  return dedupe(out);
}

// Garmin uploads show up twice on Strava: a default-named copy with 0 m climb next to the real one. Keep the real one.
export function dedupe(acts) {
  return acts.filter((a) => !(DEFAULT.test(a.n) && !a.el && acts.some((b) => b !== a && b.day === a.day && b.s === a.s && (b.el > 0 || !DEFAULT.test(b.n)))));
}
