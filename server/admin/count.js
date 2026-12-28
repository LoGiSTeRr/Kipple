// Counts a page view, a click or the time on a page (POST /api/hit, sent by site/count.js).
//
// No cookies and nothing stored on the visitor's device. The IP address isn't stored: it only goes into a number made
// with a secret that changes every day and is deleted the day after. So one person's pages can be put together within a
// day, and never across days. Bots aren't counted.

const VISIT_GAP = 30 * 60_000;   // quiet for longer: a new visit
const LEAVE_GAP = 4 * 3_600_000; // someone who read for an hour still ends the same visit
const MAX_HITS = 400;            // per visit; more isn't a person
const KINDS = new Set(["view", "leave", "demo", "download", "buy", "paid", "exit"]);
const BOTS = /bot|crawl|spider|slurp|headless|lighthouse|pagespeed|preview|prerender|scrap|python|curl|wget|axios|node-fetch|go-http|java\/|okhttp|monitor|uptime|externalhit|whatsapp|telegram|embedly|phantom|puppeteer|playwright|gptbot|claude|perplexity|archive/i;

export const clean = (v, max = 120) => (typeof v === "string" ? v.replace(/[\u0000-\u001f\u007f]/g, "").trim().slice(0, max) : "");

export function browserOf(ua) {
  if (/edg(e|a|ios)?\//i.test(ua)) return "Edge";
  if (/opr\/|opera/i.test(ua)) return "Opera";
  if (/samsungbrowser/i.test(ua)) return "Samsung";
  if (/firefox|fxios/i.test(ua)) return "Firefox";
  if (/chrome|crios/i.test(ua)) return "Chrome";
  if (/safari/i.test(ua)) return "Safari";
  return "Other";
}
export function osOf(ua) {
  if (/iphone|ipad|ipod/i.test(ua)) return "iOS";
  if (/android/i.test(ua)) return "Android";
  if (/macintosh|mac os x/i.test(ua)) return "macOS";
  if (/windows/i.test(ua)) return "Windows";
  if (/cros/i.test(ua)) return "ChromeOS";
  if (/linux/i.test(ua)) return "Linux";
  return "Other";
}
export function deviceOf(ua, touch) {
  // An iPad says it's a Mac; only the touch screen gives it away.
  if (/ipad|tablet/i.test(ua) || (/macintosh/i.test(ua) && touch) || (/android/i.test(ua) && !/mobile/i.test(ua))) return "tablet";
  return /iphone|ipod|android|mobile/i.test(ua) ? "mobile" : "desktop";
}

const hex = (bytes) => [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");
export const sha256 = async (text) => hex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)));
export const randomHex = (n = 32) => hex(crypto.getRandomValues(new Uint8Array(n)));

let salt = { day: "", value: "" };
async function saltOf(db, now) {
  const day = new Date(now).toISOString().slice(0, 10);
  if (salt.day === day) return salt.value;
  await db.prepare("INSERT OR IGNORE INTO salts (day, salt) VALUES (?, ?)").bind(day, randomHex()).run();
  const row = await db.prepare("SELECT salt FROM salts WHERE day = ?").bind(day).first();
  salt = { day, value: row.salt };
  return salt.value;
}
export function forgetSalt() { salt = { day: "", value: "" }; }

/// Always the same empty answer: the page that sent it doesn't look, and nobody can probe what counts.
export async function hit(request, env, now = Date.now()) {
  const done = new Response(null, { status: 204, headers: { "Cache-Control": "no-store" } });
  if (request.method !== "POST") return new Response(null, { status: 405 });
  const site = request.headers.get("Sec-Fetch-Site");
  if (site && site !== "same-origin") return done;
  const ua = request.headers.get("User-Agent") || "";
  if (!ua || BOTS.test(ua)) return done;
  const ip = request.headers.get("CF-Connecting-IP") || "";
  if (env.HITS && !(await env.HITS.limit({ key: ip })).success) return done;
  if (Number(request.headers.get("Content-Length") || 0) > 4096) return done;

  let b;
  try { b = JSON.parse((await request.text()).slice(0, 4096)); } catch { return done; }
  const kind = b?.k;
  if (!KINDS.has(kind)) return done;
  const path = clean(b.p, 160).split(/[?#]/)[0];
  if (!path.startsWith("/") || path.startsWith("/admin")) return done;

  const db = env.DB;
  const visitor = (await sha256(`${await saltOf(db, now)}|${ip}|${ua}`)).slice(0, 16);
  const open = await db.prepare("SELECT id, hits FROM visits WHERE visitor = ? AND last > ? ORDER BY last DESC LIMIT 1")
    .bind(visitor, now - (kind === "view" ? VISIT_GAP : LEAVE_GAP)).first();

  if (kind === "leave") {
    const seconds = Math.min(3600, Math.max(0, Math.round(Number(b.s) || 0)));
    if (open && seconds) await db.prepare("UPDATE visits SET seconds = seconds + ?, last = ? WHERE id = ?").bind(seconds, now, open.id).run();
    return done;
  }

  const detail = kind === "exit" ? clean(b.d, 80).toLowerCase() : path;
  let visit = open?.id;
  if (!open) {
    const cf = request.cf || {};
    // kippleclean.app/buy is where the app's own Buy button goes: nothing on the site links there.
    const source = clean(b.us, 80) || clean(b.r, 80) || (path === "/buy" ? "kipple app" : "");
    const row = await db.prepare(`INSERT INTO visits (visitor, start, last, entry, source, medium, campaign, term, country, region, city, browser, os, device)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) RETURNING id`)
      .bind(visitor, now, now, path, source.toLowerCase(), clean(b.um, 40).toLowerCase(), clean(b.uc), clean(b.ut),
        clean(cf.country, 2), clean(cf.regionCode || cf.region, 40), clean(cf.city, 80), browserOf(ua), osOf(ua), deviceOf(ua, b.t === 1)).first();
    visit = row.id;
  } else if (open.hits >= MAX_HITS) {
    return done;
  }
  await db.batch([
    db.prepare("INSERT INTO events (visit, at, kind, detail) VALUES (?, ?, ?, ?)").bind(visit, now, kind, detail),
    ...(open ? [db.prepare("UPDATE visits SET last = ?, hits = hits + 1 WHERE id = ?").bind(now, visit)] : []),
  ]);
  return done;
}
