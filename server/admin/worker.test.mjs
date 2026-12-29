// The counter and the dashboard's server (D1 on node's SQLite, the license server faked). Run: node --test
import { test, beforeEach } from "node:test";
import assert from "node:assert/strict";
import { handle, tidy, data, forgetSales } from "./worker.js";
import { forgetSalt, browserOf, osOf, deviceOf } from "./count.js";
import { fakeD1 } from "./fake-d1.mjs";

const NOW = Date.parse("2026-12-28T12:00:00Z"), MIN = 60_000, DAY = 86_400_000;
const MAC = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/27.0 Safari/605.1.15";
const SITE = "https://kippleclean.app";
const SECRET = "d00r".repeat(10), DOOR = `/admin/${SECRET}`;
let env, links;
beforeEach(() => {
  forgetSalt(); forgetSales(); links = [];
  env = {
    DOOR: SECRET,
    DB: fakeD1(),
    ASSETS: { fetch: async () => new Response("code") },
    LICENSE: { fetch: async (url, init) => {
      if (url.endsWith("/sales")) return Response.json({ sales: [{ at: NOW, amount: 27, refunded: false }, { at: NOW - 90 * DAY, amount: 27, refunded: false }] });
      links.push(JSON.parse(init.body).link);
      return Response.json({ ok: true });
    } },
  };
});
const rows = (sql) => env.DB.db.prepare(sql).all().map((r) => ({ ...r }));
function send(body, { now = NOW, ip = "203.0.113.7", ua = MAC, site = "same-origin", cf = { country: "SE", regionCode: "AB", city: "Stockholm" } } = {}) {
  const request = new Request(`${SITE}/api/hit`, { method: "POST", body: typeof body === "string" ? body : JSON.stringify(body), headers: { "User-Agent": ua, "CF-Connecting-IP": ip, "Sec-Fetch-Site": site } });
  Object.defineProperty(request, "cf", { value: cf });
  return handle(request, env, now);
}

test("a visit: pages, clicks and time together, without the address", async () => {
  assert.equal((await send({ k: "view", p: "/", r: "google.com", us: "", uc: "Launch" })).status, 204);
  await send({ k: "leave", p: "/", s: 40 }, { now: NOW + MIN });
  await send({ k: "view", p: "/guides/system-data-mac?x=1#top" }, { now: NOW + 2 * MIN });
  await send({ k: "download", p: "/" }, { now: NOW + 3 * MIN });
  const [visit, ...more] = rows("SELECT * FROM visits");
  assert.equal(more.length, 0);
  assert.deepEqual([visit.source, visit.campaign, visit.entry, visit.country, visit.region, visit.city, visit.browser, visit.os, visit.device, visit.seconds, visit.hits, visit.last],
    ["google.com", "Launch", "/", "SE", "AB", "Stockholm", "Safari", "macOS", "desktop", 40, 3, NOW + 3 * MIN]);
  assert.deepEqual(rows("SELECT kind, detail FROM events ORDER BY id"), [{ kind: "view", detail: "/" }, { kind: "view", detail: "/guides/system-data-mac" }, { kind: "download", detail: "/" }]);
  assert.ok(!JSON.stringify(rows("SELECT * FROM visits")).includes("203.0.113"), "the IP address is never stored");
});

test("another person, 30 quiet minutes or another day make a new visit; the day's number can't be linked to the next", async () => {
  await send({ k: "view", p: "/" });
  await send({ k: "view", p: "/" }, { ip: "203.0.113.8" });
  await send({ k: "view", p: "/about" }, { now: NOW + 31 * MIN });
  forgetSalt();
  await send({ k: "view", p: "/" }, { now: NOW + DAY });
  const visits = rows("SELECT visitor FROM visits ORDER BY id").map((v) => v.visitor);
  assert.equal(visits.length, 4);
  assert.equal(visits[0], visits[2], "the same person later that day");
  assert.equal(new Set(visits).size, 3);
  await tidy(env, NOW + DAY);
  assert.deepEqual(rows("SELECT day FROM salts"), [{ day: "2026-12-29" }], "yesterday's secret is gone");
});

test("bots, other sites, nonsense and the admin page aren't counted", async () => {
  await send({ k: "view", p: "/" }, { ua: "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)" });
  await send({ k: "view", p: "/" }, { ua: "" });
  await send({ k: "view", p: "/" }, { site: "cross-site" });
  for (const body of ["", "not json", "null", "[]", { k: "drop", p: "/" }, { k: "view" }, { k: "view", p: "evil" }, { k: "view", p: "/admin" }, { k: "leave", p: "/", s: 10 }]) assert.equal((await send(body)).status, 204);
  assert.equal((await handle(new Request(`${SITE}/api/hit`), env, NOW)).status, 405);
  env.HITS = { limit: async () => ({ success: false }) };
  await send({ k: "view", p: "/" });
  assert.equal(rows("SELECT * FROM visits").length, 0);
});

test("the app's Buy button is its own source; a leave can't be longer than an hour", async () => {
  await send({ k: "view", p: "/buy" });
  await send({ k: "leave", p: "/buy", s: 1e9 });
  assert.deepEqual(rows("SELECT source, seconds FROM visits"), [{ source: "kipple app", seconds: 3600 }]);
});

test("which browser, system and device", () => {
  const iphone = "Mozilla/5.0 (iPhone; CPU iPhone OS 27_0 like Mac OS X) AppleWebKit/605.1.15 Version/27.0 Mobile/15E148 Safari/604.1";
  const edge = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/143.0.0.0 Safari/537.36 Edg/143.0.0.0";
  assert.deepEqual([browserOf(iphone), osOf(iphone), deviceOf(iphone)], ["Safari", "iOS", "mobile"]);
  assert.deepEqual([browserOf(edge), osOf(edge), deviceOf(edge)], ["Edge", "Windows", "desktop"]);
  assert.equal(deviceOf(MAC, true), "tablet", "an iPad says it's a Mac");
});

// ---- Signing in ----

const page = (path, init = {}) => handle(new Request(SITE + path, init), env, init.now ?? NOW);
const form = (path, body = "", more = {}) => page(path, { method: "POST", body: body ? new URLSearchParams(body) : undefined, headers: { "Sec-Fetch-Site": "same-origin", ...more.headers }, now: more.now });
async function signIn() {
  await form(DOOR);
  const t = new URL(links.at(-1)).searchParams.get("t");
  const res = await form("/admin/open", { t });
  return res.headers.get("Set-Cookie").split(";")[0];
}

test("without signing in there's nothing to see", async () => {
  const res = await page("/admin");
  assert.equal(res.status, 404);
  assert.doesNotMatch(await res.text(), /<form|<button|sign-in/i, "no button for strangers");
  assert.match(res.headers.get("X-Robots-Tag"), /noindex/);
  for (const path of ["/admin/api/data?from=1&to=2", "/admin/api/online", "/admin/api/nope"]) assert.equal((await page(path)).status, 401);
  assert.equal((await page("/admin/api/online", { headers: { Cookie: `kipple_admin=${"a".repeat(64)}` } })).status, 401);
  assert.equal((await page("/adminx")).status, 404);
});

test("the sign-in button is only at the private address", async () => {
  const door = await page(DOOR);
  assert.equal(door.status, 200);
  assert.match(await door.text(), /Email me a sign-in link/);
  for (const path of ["/admin", "/admin/login", `${DOOR}x`, "/admin/undefined", "/admin/"]) {
    const res = await form(path);
    assert.ok([401, 404].includes(res.status), path);
    assert.doesNotMatch(await res.text(), /<form/, path);
  }
  assert.equal(links.length, 0, "no email went out");
  const cookie = await signIn();
  const again = await page(DOOR, { headers: { Cookie: cookie } });
  assert.deepEqual([again.status, again.headers.get("Location")], [303, "/admin"], "signed in already: straight to the numbers");
  for (const secret of [undefined, "", "short"]) {
    env.DOOR = secret;
    assert.ok([401, 404].includes((await form(`/admin/${secret}`)).status), "without the secret the door is shut");
  }
  assert.equal(links.length, 1);
});

test("the emailed link signs in once, only by a click, for 15 minutes", async () => {
  assert.match(await (await form(DOOR)).text(), /Sent\./);
  const link = links[0], t = new URL(link).searchParams.get("t");
  assert.match(link, /^https:\/\/kippleclean\.app\/admin\/open\?t=[a-f0-9]{64}$/);
  assert.ok(!JSON.stringify(rows("SELECT * FROM logins")).includes(t), "only its hash is stored");
  const opened = await page(`/admin/open?t=${t}`);
  assert.match(await opened.text(), /Sign in on this browser/);
  assert.equal(opened.headers.get("Set-Cookie"), null, "a mail scanner that opens the link uses nothing up");
  assert.equal((await form("/admin/open", { t }, { now: NOW + 16 * MIN })).status, 401, "too late");
  const res = await form("/admin/open", { t });
  assert.equal(res.status, 303);
  assert.doesNotMatch(await (await page("/admin/open?t=x")).text(), /sign-in link/, "a wrong link brings no button either");
  const cookie = res.headers.get("Set-Cookie");
  for (const part of ["HttpOnly", "Secure", "SameSite=Lax", "Path=/admin"]) assert.ok(cookie.includes(part), part);
  assert.equal((await form("/admin/open", { t })).status, 401, "a second time");
  const me = { headers: { Cookie: cookie.split(";")[0] } };
  assert.match(await (await page("/admin", me)).text(), /id="app"/);
  assert.equal((await page("/admin/api/online", me)).status, 200);
  assert.equal((await page("/admin/api/online", { ...me, now: NOW + 91 * DAY })).status, 401);
  await form("/admin/logout", "", me);
  assert.equal((await page("/admin/api/online", me)).status, 401);
});

test("another site can't start or finish a sign-in, and no more than five links an hour", async () => {
  const foreign = { headers: { "Sec-Fetch-Site": "cross-site" } };
  assert.equal((await form(DOOR, "", foreign)).status, 403);
  assert.equal(links.length, 0);
  for (let i = 0; i < 5; i++) assert.equal((await form(DOOR)).status, 200);
  assert.equal((await form(DOOR)).status, 429);
  assert.equal(links.length, 5);
  const t = new URL(links[0]).searchParams.get("t");
  assert.equal((await form("/admin/open", { t }, foreign)).status, 403);
  for (const bad of ["", "x", "<script>", "A".repeat(64)]) assert.equal((await page(`/admin/open?t=${encodeURIComponent(bad)}`)).status, 400);
});

test("the numbers for a period: only its visits, their events and its sales", async () => {
  await send({ k: "view", p: "/old" }, { now: NOW - 10 * DAY });
  forgetSalt();
  await send({ k: "view", p: "/" });
  await send({ k: "demo", p: "/" });
  const cookie = await signIn();
  const res = await page(`/admin/api/data?from=${NOW - DAY}&to=${NOW + DAY}`, { headers: { Cookie: cookie } });
  const body = await res.json();
  assert.equal(body.visits.length, 1);
  assert.deepEqual(body.events.map((e) => e.slice(2)), [["view", "/"], ["demo", "/"]]);
  assert.deepEqual(body.sales, [{ at: NOW, amount: 27, refunded: false }]);
  assert.deepEqual([body.cut, body.since], [false, NOW - 10 * DAY]);
  assert.equal((await page("/admin/api/data?from=5&to=2", { headers: { Cookie: cookie } })).status, 400);
  forgetSales(); env.LICENSE.fetch = async () => { throw new Error("down"); };
  assert.equal((await data(env, NOW - DAY, NOW + DAY, NOW)).sales, null, "no sales known isn't the same as no sales");
});

test("visits older than two years go", async () => {
  await send({ k: "view", p: "/" }, { now: NOW - 731 * DAY });
  forgetSalt();
  await send({ k: "view", p: "/" });
  await tidy(env, NOW);
  assert.deepEqual([rows("SELECT * FROM visits").length, rows("SELECT * FROM events").length], [1, 1]);
});
