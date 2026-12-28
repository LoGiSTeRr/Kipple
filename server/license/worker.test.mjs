// Tests for the license Worker, with Whop faked. Run: node --test (Node 18+).
import { test } from "node:test";
import assert from "node:assert/strict";
import worker from "./worker.js";

const MACHINE = "a".repeat(64);
const OTHER = "b".repeat(64);
const KEY = "K-ABCDE-12345";
const PRODUCT = "prod_kipple";
const env = { WHOP_API_KEY: "secret-key", WHOP_PRODUCT_ID: PRODUCT, WHOP_API_BASE: "https://whop.test/api/v1" };

/// Fake Whop: one membership (or none), records every call.
function fakeWhop({ membership = null, status = 200, patchStatus = 200 } = {}) {
  const calls = [];
  globalThis.fetch = async (url, init = {}) => {
    calls.push({ url, method: init.method ?? "GET", headers: init.headers, body: init.body ? JSON.parse(init.body) : null });
    if ((init.method ?? "GET") === "PATCH") return new Response("{}", { status: patchStatus });
    if (status !== 200) return new Response("{}", { status });
    if (!membership) return new Response("{}", { status: 404 });
    return new Response(JSON.stringify(membership), { status: 200 });
  };
  return calls;
}

function call(path, body, method = "POST") {
  return worker.fetch(new Request(`https://license.test${path}`, {
    method, body: method === "POST" ? JSON.stringify(body) : undefined,
  }), env);
}

const member = (extra = {}) => ({
  id: "mem_1", status: "completed", metadata: {}, license_key: KEY, product: { id: PRODUCT, title: "Kipple Pro" }, ...extra,
});

test("a new key binds to this Mac", async () => {
  const calls = fakeWhop({ membership: member() });
  const res = await call("/v1/activate", { key: KEY, machine: MACHINE });
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { ok: true, status: "completed", expiresAt: null });
  assert.equal(calls.length, 2);
  assert.equal(calls[0].url, `https://whop.test/api/v1/memberships/${KEY}`);
  assert.equal(calls[0].headers.Authorization, "Bearer secret-key");
  assert.ok(calls[0].headers["Api-Version-Date"]);
  assert.equal(calls[1].method, "PATCH");
  assert.equal(calls[1].url, "https://whop.test/api/v1/memberships/mem_1");
  assert.deepEqual(calls[1].body, { metadata: { kipple_machine: MACHINE } });
});

test("a Whop that hangs is given up on, and the app is told to try again", async () => {
  const calls = fakeWhop({ membership: member() });
  const inner = globalThis.fetch, waits = [], timeout = AbortSignal.timeout;
  globalThis.fetch = async (url, init = {}) => {
    assert.ok(init.signal instanceof AbortSignal, "every call to Whop has a time limit");
    if ((init.method ?? "GET") === "GET") return new Promise((_, no) => init.signal.addEventListener("abort", () => no(init.signal.reason)));
    return inner(url, init);
  };
  AbortSignal.timeout = (ms) => { waits.push(ms); return timeout.call(AbortSignal, 20); };
  const alive = setTimeout(() => {}, 5_000); // the timeout alone doesn't keep Node running
  try {
    const res = await call("/v1/activate", { key: KEY, machine: MACHINE });
    assert.equal(res.status, 502);
    assert.deepEqual(await res.json(), { ok: false, reason: "upstream" });
    assert.deepEqual(waits, [8_000]);
    assert.equal(calls.length, 0, "nothing was bound");
  } finally {
    clearTimeout(alive);
    AbortSignal.timeout = timeout;
  }
});

test("the same Mac again is fine and changes nothing", async () => {
  const calls = fakeWhop({ membership: member({ metadata: { kipple_machine: MACHINE } }) });
  const res = await call("/v1/activate", { key: KEY, machine: MACHINE });
  assert.equal(res.status, 200);
  assert.equal((await res.json()).ok, true);
  assert.equal(calls.length, 1, "no write when already bound here");
});

test("a key bound to another Mac is refused", async () => {
  const calls = fakeWhop({ membership: member({ metadata: { kipple_machine: OTHER } }) });
  const res = await call("/v1/activate", { key: KEY, machine: MACHINE });
  assert.equal(res.status, 409);
  assert.deepEqual(await res.json(), { ok: false, reason: "other_mac" });
  assert.equal(calls.length, 1, "never overwrites another Mac's binding");
});

test("an unknown key is a 404", async () => {
  fakeWhop({ membership: null });
  const res = await call("/v1/activate", { key: KEY, machine: MACHINE });
  assert.equal(res.status, 404);
  assert.equal((await res.json()).reason, "unknown_key");
});

test("refunded or ended purchases are inactive", async () => {
  for (const status of ["canceled", "expired", "past_due", "unresolved"]) {
    const calls = fakeWhop({ membership: member({ status }) });
    const res = await call("/v1/activate", { key: KEY, machine: MACHINE });
    assert.equal(res.status, 403, status);
    assert.deepEqual(await res.json(), { ok: false, reason: "inactive", status });
    assert.equal(calls.length, 1, "no binding for an inactive key");
  }
});

test("active and trialing count as valid too", async () => {
  for (const status of ["active", "trialing"]) {
    fakeWhop({ membership: member({ status }) });
    const res = await call("/v1/activate", { key: KEY, machine: MACHINE });
    assert.equal(res.status, 200, status);
  }
});

test("bad input never reaches Whop", async () => {
  const calls = fakeWhop({ membership: member() });
  for (const body of [{ key: KEY, machine: "not-a-hash" }, { key: "", machine: MACHINE }, { key: "x/../y", machine: MACHINE }, {}]) {
    const res = await call("/v1/activate", body);
    assert.equal(res.status, 400);
  }
  const notJSON = await worker.fetch(new Request("https://license.test/v1/activate", { method: "POST", body: "{" }), env);
  assert.equal(notJSON.status, 400);
  assert.equal(calls.length, 0);
});

test("only POST to the two routes", async () => {
  fakeWhop({ membership: member() });
  assert.equal((await call("/v1/activate", null, "GET")).status, 405);
  assert.equal((await call("/v1/other", { key: KEY, machine: MACHINE })).status, 404);
});

test("without the Whop key the server says so", async () => {
  fakeWhop({ membership: member() });
  const res = await worker.fetch(new Request("https://license.test/v1/activate", {
    method: "POST", body: JSON.stringify({ key: KEY, machine: MACHINE }),
  }), {});
  assert.equal(res.status, 503);
});

test("Whop trouble is a 502, never a false 'invalid key'", async () => {
  fakeWhop({ status: 500 });
  const res = await call("/v1/activate", { key: KEY, machine: MACHINE });
  assert.equal(res.status, 502);
  assert.equal((await res.json()).reason, "upstream");
  fakeWhop({ membership: member(), patchStatus: 500 });
  assert.equal((await call("/v1/activate", { key: KEY, machine: MACHINE })).status, 502);
});

test("deactivate frees the key only from its own Mac", async () => {
  let calls = fakeWhop({ membership: member({ metadata: { kipple_machine: MACHINE } }) });
  let res = await call("/v1/deactivate", { key: KEY, machine: MACHINE });
  assert.equal(res.status, 200);
  assert.deepEqual(calls[1].body, { metadata: {} });

  calls = fakeWhop({ membership: member({ metadata: { kipple_machine: OTHER } }) });
  res = await call("/v1/deactivate", { key: KEY, machine: MACHINE });
  assert.equal(res.status, 200);
  assert.equal(calls.length, 1, "another Mac's binding is left alone");
});

test("the license key is URL-encoded on the way to Whop", async () => {
  const calls = fakeWhop({ membership: member() });
  await call("/v1/activate", { key: "K_abc-123", machine: MACHINE });
  assert.ok(calls[0].url.endsWith("/memberships/K_abc-123"));
});

test("a key for another product in the same Whop business is unknown, and never gets bound", async () => {
  const calls = fakeWhop({ membership: member({ product: { id: "prod_other" } }) });
  const res = await call("/v1/activate", { key: KEY, machine: MACHINE });
  assert.equal(res.status, 404);
  assert.deepEqual(await res.json(), { ok: false, reason: "unknown_key" });
  assert.equal(calls.length, 1, "no write to someone else's membership");
});

test("product_id is read when Whop sends it flat", async () => {
  fakeWhop({ membership: member({ product: undefined, product_id: PRODUCT }) });
  const res = await call("/v1/activate", { key: KEY, machine: MACHINE });
  assert.equal(res.status, 200);
});

test("without the product ID the server refuses to guess", async () => {
  const calls = fakeWhop({ membership: member() });
  const res = await worker.fetch(new Request("https://license.test/v1/activate", {
    method: "POST", body: JSON.stringify({ key: KEY, machine: MACHINE }),
  }), { WHOP_API_KEY: "secret-key", WHOP_API_BASE: "https://whop.test/api/v1" });
  assert.equal(res.status, 503);
  assert.deepEqual(await res.json(), { ok: false, reason: "not_configured" });
  assert.equal(calls.length, 0);
});

test("one address hammering the server is slowed down, others aren't", async () => {
  fakeWhop({ membership: member({ metadata: { kipple_machine: MACHINE } }) });
  const ask = (ip) => worker.fetch(new Request("https://license.test/v1/activate", {
    method: "POST", headers: { "CF-Connecting-IP": ip }, body: JSON.stringify({ key: KEY, machine: MACHINE }),
  }), env);
  let last;
  for (let i = 0; i < 21; i++) last = await ask("203.0.113.9");
  assert.equal(last.status, 429);
  assert.equal((await ask("198.51.100.7")).status, 200);
});

test("a family key covers three Macs, then says it's full", async () => {
  const C = "c".repeat(64), D = "d".repeat(64);
  const family = { ...env, FAMILY_PLAN_IDS: "plan_family" };
  const ask = (machine) => worker.fetch(new Request("https://license.test/v1/activate", {
    method: "POST", body: JSON.stringify({ key: KEY, machine }),
  }), family);
  let calls = fakeWhop({ membership: member({ variant_id: "plan_family", metadata: { kipple_machine: `${MACHINE},${OTHER}` } }) });
  let res = await ask(C);
  assert.equal(res.status, 200);
  assert.deepEqual(calls[1].body, { metadata: { kipple_machine: `${MACHINE},${OTHER},${C}` } });
  fakeWhop({ membership: member({ variant_id: "plan_family", metadata: { kipple_machine: `${MACHINE},${OTHER},${C}` } }) });
  res = await ask(D);
  assert.equal(res.status, 409);
  assert.deepEqual(await res.json(), { ok: false, reason: "other_mac", seats: 3 });
});

test("a single key on a family-enabled server still covers one Mac", async () => {
  fakeWhop({ membership: member({ variant_id: "plan_single", metadata: { kipple_machine: OTHER } }) });
  const res = await worker.fetch(new Request("https://license.test/v1/activate", {
    method: "POST", body: JSON.stringify({ key: KEY, machine: MACHINE }),
  }), { ...env, FAMILY_PLAN_IDS: "plan_family" });
  assert.equal(res.status, 409);
});

test("removing one Mac from a family key frees only that seat", async () => {
  const C = "c".repeat(64);
  const calls = fakeWhop({ membership: member({ variant_id: "plan_family", metadata: { kipple_machine: `${MACHINE},${OTHER},${C}` } }) });
  const res = await worker.fetch(new Request("https://license.test/v1/deactivate", {
    method: "POST", body: JSON.stringify({ key: KEY, machine: OTHER }),
  }), { ...env, FAMILY_PLAN_IDS: "plan_family" });
  assert.equal(res.status, 200);
  assert.deepEqual(calls[1].body, { metadata: { kipple_machine: `${MACHINE},${C}` } });
});
