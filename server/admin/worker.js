// kippleclean.app/admin: who visits the site, from where, and what they do. And /api/hit, which counts it (count.js).
//
// Signing in: /admin itself shows strangers nothing. The button is at a private address, /admin/<DOOR> (a secret of this
// Worker: the repo is public). It emails a link to Daniel's address (the license server knows it and sends it). The link
// works once, for 15 minutes, and signs that browser in for 90 days. No password exists. Tokens are stored only as SHA-256.

import { hit, randomHex, sha256 } from "./count.js";
import { loginPage, privatePage, appPage } from "./pages.js";

const COOKIE = "kipple_admin";
const LINK_MS = 15 * 60_000;
const SESSION_MS = 90 * 86_400_000;
const LINKS_PER_HOUR = 5;
const KEEP_MS = 730 * 86_400_000;
const MAX_VISITS = 40_000;
const SALES_MS = 5 * 60_000;

const HEADERS = {
  "Cache-Control": "no-store",
  "X-Robots-Tag": "noindex, nofollow",
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "no-referrer",
  "X-Frame-Options": "DENY",
  // The map's country shapes and the flags come from these two addresses; everything else is ours.
  "Content-Security-Policy": "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; font-src 'self'; img-src 'self' data: https://flagcdn.com; connect-src 'self' https://cdn.jsdelivr.net; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
};
const html = (body, status = 200, extra = {}) => new Response(body, { status, headers: { ...HEADERS, "Content-Type": "text/html; charset=utf-8", ...extra } });
const json = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { ...HEADERS, "Content-Type": "application/json" } });
const go = (to, extra = {}) => new Response(null, { status: 303, headers: { ...HEADERS, Location: to, ...extra } });

async function signedIn(request, env, now) {
  const token = (request.headers.get("Cookie") || "").match(new RegExp(`(?:^|;\\s*)${COOKIE}=([a-f0-9]{64})(?:;|$)`))?.[1];
  if (!token) return null;
  const hash = await sha256(token);
  return (await env.DB.prepare("SELECT token FROM logins WHERE token = ? AND kind = 'browser' AND expires > ?").bind(hash, now).first()) ? hash : null;
}

/// The private address with the sign-in button. Without the secret there's no such address, and nobody new gets in.
const DOOR = /^[a-z0-9]{32,64}$/;
const atDoor = async (path, env) => DOOR.test(env.DOOR || "") && (await sha256(path)) === (await sha256(`/admin/${env.DOOR}`));

/// A form only counts when it was sent from our own page.
function ownForm(request) {
  const site = request.headers.get("Sec-Fetch-Site"), origin = request.headers.get("Origin");
  return site ? site === "same-origin" : origin === new URL(request.url).origin;
}

export async function handle(request, env, now = Date.now()) {
  const url = new URL(request.url);
  const path = url.pathname.replace(/\/+$/, "") || "/";
  if (path === "/api/hit") return hit(request, env, now);
  if (path !== "/admin" && !path.startsWith("/admin/")) return new Response("Not found", { status: 404 });

  if (/^\/admin\/app\.(js|css)$/.test(path) && request.method === "GET") {
    const file = await env.ASSETS.fetch(new Request(`${url.origin}${path}`));
    const out = new Response(file.body, file);
    out.headers.set("X-Content-Type-Options", "nosniff"); out.headers.set("Cache-Control", "no-cache"); out.headers.set("X-Robots-Tag", "noindex");
    return out;
  }

  if (await atDoor(path, env)) {
    if (request.method !== "POST") return (await signedIn(request, env, now)) ? go("/admin") : html(loginPage("", { door: path }));
    if (!ownForm(request)) return html(loginPage("Please try again from this page.", { door: path }), 403);
    const recent = await env.DB.prepare("SELECT COUNT(*) AS n FROM logins WHERE kind = 'link' AND created > ?").bind(now - 3_600_000).first();
    if (recent.n >= LINKS_PER_HOUR) return html(loginPage("Five links went out in the last hour. Use the newest one, or wait a little.", { door: path }), 429);
    const token = randomHex();
    await env.DB.prepare("INSERT INTO logins (token, kind, created, expires) VALUES (?, 'link', ?, ?)").bind(await sha256(token), now, now + LINK_MS).run();
    const sent = await env.LICENSE.fetch("https://inside/login-link", { method: "POST", body: JSON.stringify({ link: `${url.origin}/admin/open?t=${token}` }) })
      .then((r) => r.ok, () => false);
    return sent ? html(loginPage("Sent. Open the link in your email within 15 minutes.")) : html(loginPage("The email couldn't go out. Try again in a minute.", { door: path }), 502);
  }

  if (path === "/admin/open") {
    // Mail programs open links to check them: only the click on the button uses the link up.
    const token = request.method === "POST" ? String((await request.formData()).get("t") || "") : url.searchParams.get("t") || "";
    if (!/^[a-f0-9]{64}$/.test(token)) return html(loginPage("That link isn't complete."), 400);
    if (request.method !== "POST") return html(loginPage("", { token }));
    if (!ownForm(request)) return html(loginPage("Please try again from the link in your email."), 403);
    const used = await env.DB.prepare("UPDATE logins SET kind = 'used' WHERE token = ? AND kind = 'link' AND expires > ? RETURNING token").bind(await sha256(token), now).first();
    if (!used) return html(loginPage("That link has been used or is too old."), 401);
    const browser = randomHex();
    await env.DB.prepare("INSERT INTO logins (token, kind, created, expires) VALUES (?, 'browser', ?, ?)").bind(await sha256(browser), now, now + SESSION_MS).run();
    return go("/admin", { "Set-Cookie": `${COOKIE}=${browser}; Path=/admin; Max-Age=${SESSION_MS / 1000}; HttpOnly; Secure; SameSite=Lax` });
  }

  const me = await signedIn(request, env, now);
  if (path === "/admin") return me ? html(appPage()) : html(privatePage(), 404);
  if (!me) return json({ error: "Sign in again" }, 401);

  if (path === "/admin/logout" && request.method === "POST" && ownForm(request)) {
    await env.DB.prepare("DELETE FROM logins WHERE token = ?").bind(me).run();
    return go("/admin", { "Set-Cookie": `${COOKIE}=; Path=/admin; Max-Age=0; HttpOnly; Secure; SameSite=Lax` });
  }
  if (path === "/admin/api/online") {
    const row = await env.DB.prepare("SELECT COUNT(DISTINCT visitor) AS n FROM visits WHERE last > ?").bind(now - 5 * 60_000).first();
    return json({ online: row.n });
  }
  if (path === "/admin/api/data") {
    const from = Number(url.searchParams.get("from")), to = Number(url.searchParams.get("to"));
    if (!(from > 0) || !(to > from)) return json({ error: "Which days?" }, 400);
    return json(await data(env, from, to, now));
  }
  return json({ error: "Not found" }, 404);
}

/// Everything in a period, as plain rows: the dashboard adds up and filters in the browser (ui/stats.js), so a filter
/// is instant and this stays small.
export async function data(env, from, to, now = Date.now()) {
  const visits = await env.DB.prepare(`SELECT id, visitor, start, last, seconds, entry, source, medium, campaign, term, country, region, city, browser, os, device
    FROM visits WHERE start >= ? AND start <= ? ORDER BY start DESC LIMIT ?`).bind(from, to, MAX_VISITS + 1).raw();
  const cut = visits.length > MAX_VISITS;
  if (cut) visits.length = MAX_VISITS;
  const since = visits.length ? visits[visits.length - 1][2] : from;
  const events = await env.DB.prepare(`SELECT e.visit, e.at, e.kind, e.detail FROM visits v JOIN events e ON e.visit = v.id
    WHERE v.start >= ? AND v.start <= ? ORDER BY e.id`).bind(since, to).raw();
  const first = await env.DB.prepare("SELECT MIN(start) AS at FROM visits").first();
  const sales = await salesOf(env, now);
  return { visits, events, cut, since: first?.at ?? null, sales: sales ? sales.filter((s) => s.at >= from && s.at <= to) : null };
}

let sales = { at: 0, list: null };
export function forgetSales() { sales = { at: 0, list: null }; }
async function salesOf(env, now) {
  if (sales.list && now - sales.at < SALES_MS) return sales.list;
  try {
    const res = await env.LICENSE.fetch("https://inside/sales");
    if (res.ok) sales = { at: now, list: (await res.json()).sales };
  } catch { /* Whop is slow or down: the last list, or none, and the dashboard says so */ }
  return sales.list;
}

export async function tidy(env, now = Date.now()) {
  const today = new Date(now).toISOString().slice(0, 10);
  await env.DB.batch([
    env.DB.prepare("DELETE FROM salts WHERE day < ?").bind(today),
    env.DB.prepare("DELETE FROM logins WHERE expires < ?").bind(now - 3_600_000),
    env.DB.prepare("DELETE FROM events WHERE visit IN (SELECT id FROM visits WHERE start < ?)").bind(now - KEEP_MS),
    env.DB.prepare("DELETE FROM visits WHERE start < ?").bind(now - KEEP_MS),
  ]);
}

export default {
  async fetch(request, env) {
    try { return await handle(request, env); } catch (error) {
      console.log(JSON.stringify({ message: "admin failed", path: new URL(request.url).pathname, error: String(error?.message || error).slice(0, 200) }));
      return new URL(request.url).pathname === "/api/hit" ? new Response(null, { status: 204 }) : json({ error: "Something went wrong" }, 500);
    }
  },
  async scheduled(_event, env) { await tidy(env); },
};
