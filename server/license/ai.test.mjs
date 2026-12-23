// Tests for AI analysis (ai.js), with Whop, Anthropic and KV faked: no network. Run: node --test
import { test } from "node:test";
import assert from "node:assert/strict";
import worker from "./worker.js";
import { readFileSync } from "node:fs";
import { SYSTEM_PROMPT, VERDICTS_SCHEMA, FALLBACK_BETA, LIMITS, buildRequest, cleanDigest, resetsAt, monthOf } from "./ai.js";

const MACHINE = "a".repeat(64);
const OTHER = "b".repeat(64);
const KEY = "K-ABCDE-12345";
const PRODUCT = "prod_kipple";
const NOW = "2026-12-23T10:00:00.000Z";
const USAGE = `ai:mem_1:${MACHINE}:2026-12`;

/// In-memory KV with the two calls the Worker uses; records every write.
function fakeKV(initial = {}) {
  const data = new Map(Object.entries(initial));
  const puts = [];
  return {
    data, puts,
    async get(key) { return data.has(key) ? data.get(key) : null; },
    async put(key, value, options) { puts.push({ key, value, options }); data.set(key, String(value)); },
  };
}

const member = (extra = {}) => ({
  id: "mem_1", status: "completed", metadata: { kipple_machine: MACHINE }, product: { id: PRODUCT }, ...extra,
});

const digest = (id = "c1", extra = {}) => ({
  id, path: "~/Projects/ai-animations/out", kind: "group", groupPattern: "bundle-*", memberCount: 232,
  bytes: 93633044480, fileCount: 1050000, folderCount: 4300,
  types: [{ ext: "js", share: 0.31, count: 520000 }, { ext: "map", share: 0.6, count: 520000 }],
  newest: "2026-11-20", oldest: "2026-10-23", samples: ["129.bundle.js", "129.bundle.js.map"],
  markers: ["../../package.json", "../../remotion.config.ts", "../../.git"], inCloud: false, ...extra,
});

const verdict = (id = "c1", extra = {}) => ({
  id, title: "Remotion render bundles", whatItIs: "Copies of the project that Remotion builds before each render.",
  verdict: "rebuildable", confidence: "high", comesBack: "Remotion builds a fresh one the next time you render.",
  advice: "Safe to remove.", ...extra,
});

/// What the Messages API answers: thinking first (empty, as by default), then the JSON text.
const message = (verdicts, extra = {}) => ({
  id: "msg_1", type: "message", role: "assistant", model: "claude-opus-5-5",
  content: [{ type: "thinking", thinking: "", signature: "sig" }, { type: "text", text: JSON.stringify({ verdicts }) }],
  stop_reason: "end_turn", stop_details: null, usage: { input_tokens: 100, output_tokens: 100 }, ...extra,
});

/// Fake Whop and Anthropic behind one fetch, routed by host. `claude` is a message, or { status, body } for an error.
function fakeUpstream({ membership = member(), whopStatus = 200, claude = message([verdict()]) } = {}) {
  const calls = { whop: [], claude: [] };
  globalThis.fetch = async (input, init = {}) => {
    const request = new Request(input, init);
    const url = new URL(request.url);
    if (url.host === "whop.test") {
      calls.whop.push({ url: request.url, method: request.method });
      if (request.method !== "GET") return new Response("{}", { status: 200 });
      if (whopStatus !== 200) return new Response("{}", { status: whopStatus });
      return membership ? new Response(JSON.stringify(membership), { status: 200 }) : new Response("{}", { status: 404 });
    }
    if (url.host === "api.anthropic.com") {
      calls.claude.push({ url, headers: request.headers, body: await request.json() });
      const answer = typeof claude === "function" ? claude() : claude;
      if (answer.status) {
        return new Response(JSON.stringify(answer.body), {
          status: answer.status, headers: { "Content-Type": "application/json", "x-should-retry": "false" },
        });
      }
      return new Response(JSON.stringify(answer), { status: 200, headers: { "Content-Type": "application/json" } });
    }
    throw new Error(`unexpected fetch to ${request.url}`);
  };
  return calls;
}

function makeEnv(extra = {}) {
  return {
    WHOP_API_KEY: "secret-key", WHOP_PRODUCT_ID: PRODUCT, WHOP_API_BASE: "https://whop.test/api/v1",
    ANTHROPIC_API_KEY: "sk-ant-test", SENT: fakeKV(), ...extra,
  };
}

function call(path, body, env, headers = {}) {
  return worker.fetch(new Request(`https://license.test${path}`, {
    method: "POST", headers, body: typeof body === "string" ? body : JSON.stringify(body),
  }), env);
}

const analyze = (env, digests = [digest()], extra = {}) =>
  call("/v1/ai/analyze", { key: KEY, machine: MACHINE, appVersion: "1.1.0", digests, ...extra }, env);

function freeze(t, iso = NOW) {
  t.mock.timers.enable({ apis: ["Date"], now: new Date(iso) });
}

test("quota: how many analyses this Mac has left this month", async (t) => {
  freeze(t);
  const calls = fakeUpstream();
  const env = makeEnv({ SENT: fakeKV({ [USAGE]: "1" }) });
  const res = await call("/v1/ai/quota", { key: KEY, machine: MACHINE }, env);
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { ok: true, quota: { limit: 3, used: 1, remaining: 2, resetsAt: "2027-01-01T00:00:00Z" } });
  assert.equal(calls.claude.length, 0);
  assert.equal(env.SENT.puts.length, 0, "asking costs nothing");
});

test("quota: a Mac that never analyzed has the full month", async (t) => {
  freeze(t);
  fakeUpstream();
  const res = await call("/v1/ai/quota", { key: KEY, machine: MACHINE }, makeEnv());
  assert.deepEqual((await res.json()).quota, { limit: 3, used: 0, remaining: 3, resetsAt: "2027-01-01T00:00:00Z" });
});

test("analyze: verdicts come back checked, and one analysis is used", async (t) => {
  freeze(t);
  fakeUpstream({
    claude: message([
      verdict("c1", { extra: "dropped" }),
      verdict("c1", { title: "A second answer for c1" }),                    // duplicate: the first one wins
      verdict("c9"),                                                          // never asked about
      verdict("c2", { title: "T".repeat(80), whatItIs: "W".repeat(500), comesBack: "C".repeat(250), advice: "  " + "A".repeat(350) }),
      verdict("c3", { verdict: "delete" }),                                   // not a verdict
      verdict("c4", { confidence: "certain" }),                               // not a confidence
      verdict("c5", { title: 42 }),                                           // wrong type
      verdict("c6", { verdict: "keep", confidence: "medium", comesBack: "" }),
    ]),
  });
  const env = makeEnv();
  const digests = ["c1", "c2", "c3", "c4", "c5", "c6"].map((id) => digest(id));
  const res = await analyze(env, digests);
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.deepEqual(Object.keys(body), ["ok", "verdicts", "quota", "model"]);
  assert.equal(body.ok, true);
  assert.equal(body.model, "claude-opus-5-5");
  assert.deepEqual(body.quota, { limit: 3, used: 1, remaining: 2, resetsAt: "2027-01-01T00:00:00Z" });
  assert.deepEqual(body.verdicts.map((v) => v.id), ["c1", "c2", "c6"]);
  assert.deepEqual(body.verdicts[0], verdict("c1"), "only the contract's fields");
  const long = body.verdicts[1];
  assert.equal(long.title.length, 60);
  assert.ok(long.title.endsWith("…"));
  assert.equal(long.whatItIs.length, 400);
  assert.equal(long.comesBack.length, 200);
  assert.equal(long.advice.length, 300);
  assert.ok(long.advice.startsWith("A"), "trimmed");
  assert.deepEqual(body.verdicts[2], verdict("c6", { verdict: "keep", confidence: "medium", comesBack: "" }));

  assert.equal(env.SENT.data.get(USAGE), "1");
  assert.equal(env.SENT.puts.length, 1);
  const ttl = env.SENT.puts[0].options.expirationTtl;
  assert.ok(ttl >= 60 * 60 * 24 * 35 && ttl <= 60 * 60 * 24 * 45, "the counter goes away by itself after about 40 days");
});

test("analyze: the request to Anthropic is the one the contract describes", async (t) => {
  freeze(t);
  const calls = fakeUpstream();
  const sent = digest("c1", { unknownField: "never sent" });
  await analyze(makeEnv(), [sent, digest("c2", { kind: "folder", groupPattern: undefined, memberCount: undefined })]);
  assert.equal(calls.claude.length, 1);
  const { url, headers, body } = calls.claude[0];
  assert.equal(url.pathname, "/v1/messages");
  assert.ok([...headers.values()].some((v) => v.includes("sk-ant-test")), "the API key goes with it");
  assert.ok(headers.get("anthropic-beta").split(",").map((s) => s.trim()).includes("server-side-fallback-2026-07-01"));
  assert.equal(FALLBACK_BETA, "server-side-fallback-2026-07-01");
  assert.equal(body.model, "claude-opus-5-5");
  assert.equal(body.fallbacks, "default");
  assert.deepEqual(body.output_config, { effort: "medium", format: { type: "json_schema", schema: VERDICTS_SCHEMA } });
  assert.equal(body.system[0].text, SYSTEM_PROMPT);
  for (const field of ["thinking", "temperature", "top_p", "top_k", "tool_choice", "tools", "betas"]) {
    assert.equal(body[field], undefined, `${field} is not sent`);
  }
  assert.equal(body.messages.length, 1, "no assistant prefill");
  assert.equal(body.messages[0].role, "user");

  // The digests travel as data, one JSON object per line, rebuilt from the contract's fields only.
  const text = body.messages[0].content;
  assert.ok(text.includes("Today is 2026-12-23"));
  const lines = text.split("<folders>\n")[1].split("\n</folders>")[0].split("\n").map((line) => JSON.parse(line));
  const { unknownField, ...expected } = sent;
  assert.deepEqual(lines[0], expected);
  assert.equal(lines[1].kind, "folder");
  assert.equal("groupPattern" in lines[1], false);
  assert.equal(JSON.stringify(body).includes("never sent"), false);
});

test("analyze: AI_MODEL and AI_EFFORT change the model and effort", async () => {
  const calls = fakeUpstream({ claude: message([verdict()], { model: "claude-haiku-5-5" }) });
  const res = await analyze(makeEnv({ AI_MODEL: "claude-haiku-5-5", AI_EFFORT: "low" }));
  assert.equal(calls.claude[0].body.model, "claude-haiku-5-5");
  assert.equal(calls.claude[0].body.output_config.effort, "low");
  assert.equal((await res.json()).model, "claude-haiku-5-5");
});

test("analyze: the model that actually answered is reported (a fallback may have)", async () => {
  fakeUpstream({ claude: message([verdict()], { model: "claude-opus-5" }) });
  assert.equal((await (await analyze(makeEnv())).json()).model, "claude-opus-5");
});

test("analyze: minimal digests are filled in with the contract's defaults", async () => {
  const calls = fakeUpstream();
  const minimal = { id: "c1", path: "~/Big", kind: "folder", bytes: 2e9, fileCount: 10, folderCount: 1 };
  const res = await analyze(makeEnv(), [minimal]);
  assert.equal(res.status, 200);
  const line = calls.claude[0].body.messages[0].content.split("<folders>\n")[1].split("\n")[0];
  assert.deepEqual(JSON.parse(line), { ...minimal, types: [], newest: null, oldest: null, samples: [], markers: [], inCloud: false });
});

test("an unknown key is a 404, and nothing is used", async () => {
  const calls = fakeUpstream({ membership: null });
  const env = makeEnv();
  const res = await analyze(env);
  assert.equal(res.status, 404);
  assert.deepEqual(await res.json(), { ok: false, reason: "unknown_key" });
  assert.equal(calls.claude.length, 0);
  assert.equal(env.SENT.puts.length, 0);
});

test("a key for another product is unknown too", async () => {
  fakeUpstream({ membership: member({ product: { id: "prod_other" } }) });
  assert.equal((await call("/v1/ai/quota", { key: KEY, machine: MACHINE }, makeEnv())).status, 404);
});

test("a refunded key is inactive", async () => {
  for (const status of ["canceled", "expired"]) {
    const calls = fakeUpstream({ membership: member({ status }) });
    for (const path of ["/v1/ai/quota", "/v1/ai/analyze"]) {
      const res = await call(path, { key: KEY, machine: MACHINE, digests: [digest()] }, makeEnv());
      assert.equal(res.status, 403);
      assert.deepEqual(await res.json(), { ok: false, reason: "inactive" });
    }
    assert.equal(calls.claude.length, 0);
  }
});

test("a Mac the key isn't bound to is refused, and never gets bound", async () => {
  for (const metadata of [{ kipple_machine: OTHER }, {}]) {
    const calls = fakeUpstream({ membership: member({ metadata }) });
    const env = makeEnv();
    for (const path of ["/v1/ai/quota", "/v1/ai/analyze"]) {
      const res = await call(path, { key: KEY, machine: MACHINE, digests: [digest()] }, env);
      assert.equal(res.status, 403);
      assert.deepEqual(await res.json(), { ok: false, reason: "not_this_mac" });
    }
    assert.ok(calls.whop.every((c) => c.method === "GET"), "no binding write");
    assert.equal(calls.claude.length, 0);
    assert.equal(env.SENT.puts.length, 0);
  }
});

test("each Mac on a family key has its own count", async (t) => {
  freeze(t);
  fakeUpstream({ membership: member({ metadata: { kipple_machine: `${OTHER},${MACHINE}` } }) });
  const env = makeEnv({ SENT: fakeKV({ [`ai:mem_1:${OTHER}:2026-12`]: "3" }) });
  const res = await analyze(env);
  assert.equal(res.status, 200);
  assert.equal((await res.json()).quota.used, 1);
  assert.equal(env.SENT.data.get(USAGE), "1");
});

test("a used-up month is a 429 with the quota, and Claude isn't asked", async (t) => {
  freeze(t);
  const calls = fakeUpstream();
  const env = makeEnv({ SENT: fakeKV({ [USAGE]: "3" }) });
  const res = await analyze(env);
  assert.equal(res.status, 429);
  assert.deepEqual(await res.json(), {
    ok: false, reason: "quota", quota: { limit: 3, used: 3, remaining: 0, resetsAt: "2027-01-01T00:00:00Z" },
  });
  assert.equal(calls.claude.length, 0);
  assert.equal(env.SENT.puts.length, 0);
});

test("a refusal is a 422 and gives the analysis back", async (t) => {
  freeze(t);
  fakeUpstream({ claude: message([], { content: [], stop_reason: "refusal", stop_details: { type: "refusal", category: "cyber" } }) });
  const env = makeEnv({ SENT: fakeKV({ [USAGE]: "1" }) });
  const res = await analyze(env);
  assert.equal(res.status, 422);
  assert.deepEqual(await res.json(), { ok: false, reason: "refused" });
  assert.deepEqual(env.SENT.puts.map((p) => p.value), ["2", "1"], "reserved, then given back");
});

test("a refusal is caught before the content is read, even with a partial answer", async (t) => {
  freeze(t);
  fakeUpstream({ claude: message([verdict()], { stop_reason: "refusal" }) });
  const env = makeEnv();
  assert.equal((await analyze(env)).status, 422);
  assert.equal(env.SENT.data.get(USAGE), "0");
});

test("Anthropic errors are a 502 and give the analysis back", async (t) => {
  freeze(t);
  const errors = [
    { status: 400, body: { type: "error", error: { type: "invalid_request_error", message: "bad" } } },
    { status: 401, body: { type: "error", error: { type: "authentication_error", message: "bad key" } } },
    { status: 429, body: { type: "error", error: { type: "rate_limit_error", message: "slow" } } },
    { status: 529, body: { type: "error", error: { type: "overloaded_error", message: "busy" } } },
  ];
  for (const error of errors) {
    const calls = fakeUpstream({ claude: error });
    const env = makeEnv();
    const res = await analyze(env);
    assert.equal(res.status, 502, String(error.status));
    assert.deepEqual(await res.json(), { ok: false, reason: "upstream" });
    assert.equal(calls.claude.length, 1);
    assert.deepEqual(env.SENT.puts.map((p) => p.value), ["1", "0"]);
  }
});

test("an answer that isn't usable is a 502 and gives the analysis back", async (t) => {
  freeze(t);
  const broken = [
    message([], { content: [{ type: "text", text: "{\"verdicts\": [" }], stop_reason: "max_tokens" }), // cut off
    message([verdict("c7")]),                                                                         // nothing asked about
    message([], { content: [] }),
  ];
  for (const claude of broken) {
    fakeUpstream({ claude });
    const env = makeEnv();
    const res = await analyze(env);
    assert.equal(res.status, 502);
    assert.equal(env.SENT.data.get(USAGE), "0");
  }
});

test("Whop trouble is a 502, and nothing is used", async () => {
  const calls = fakeUpstream({ whopStatus: 500 });
  const env = makeEnv();
  const res = await analyze(env);
  assert.equal(res.status, 502);
  assert.deepEqual(await res.json(), { ok: false, reason: "upstream" });
  assert.equal(calls.claude.length, 0);
  assert.equal(env.SENT.puts.length, 0);
});

test("without ANTHROPIC_API_KEY both endpoints say not_configured, before Whop or Claude", async () => {
  const calls = fakeUpstream();
  const env = makeEnv({ ANTHROPIC_API_KEY: undefined });
  for (const path of ["/v1/ai/quota", "/v1/ai/analyze"]) {
    const res = await call(path, { key: KEY, machine: MACHINE, digests: [digest()] }, env);
    assert.equal(res.status, 503);
    assert.deepEqual(await res.json(), { ok: false, reason: "not_configured" });
  }
  assert.equal(calls.whop.length + calls.claude.length, 0);
  assert.equal(env.SENT.puts.length, 0);
});

test("without Whop or a KV namespace the endpoints say not_configured too", async () => {
  const calls = fakeUpstream();
  for (const env of [makeEnv({ WHOP_API_KEY: undefined }), makeEnv({ WHOP_PRODUCT_ID: "" }), makeEnv({ SENT: undefined })]) {
    assert.equal((await analyze(env)).status, 503);
  }
  assert.equal(calls.whop.length + calls.claude.length, 0);
});

test("bad requests are a 400, and nothing is asked or used", async () => {
  const calls = fakeUpstream();
  const env = makeEnv();
  const ids = (n) => Array.from({ length: n }, (_, i) => digest(`c${i + 1}`));
  const bad = {
    "no digests": [],
    "too many digests": ids(21),
    "bad id": [digest("x1")],
    "id too long": [digest("c123")],
    "duplicate ids": [digest("c1"), digest("c1")],
    "path too long": [digest("c1", { path: "~/" + "a".repeat(299) })],
    "empty path": [digest("c1", { path: "" })],
    "unknown kind": [digest("c1", { kind: "file" })],
    "group without a pattern": [digest("c1", { groupPattern: undefined })],
    "folder with a pattern": [digest("c1", { kind: "folder" })],
    "bytes as text": [digest("c1", { bytes: "93633044480" })],
    "negative count": [digest("c1", { fileCount: -1 })],
    "fractional count": [digest("c1", { folderCount: 1.5 })],
    "too many types": [digest("c1", { types: Array(9).fill({ ext: "js", share: 0.1, count: 1 }) })],
    "share over 1": [digest("c1", { types: [{ ext: "js", share: 1.5, count: 1 }] })],
    "extension too long": [digest("c1", { types: [{ ext: "x".repeat(17), share: 0.5, count: 1 }] })],
    "bad date": [digest("c1", { newest: "20 Nov 2026" })],
    "too many samples": [digest("c1", { samples: Array(9).fill("a.js") })],
    "sample too long": [digest("c1", { samples: ["a".repeat(81)] })],
    "too many markers": [digest("c1", { markers: Array(13).fill("package.json") })],
    "marker four levels up": [digest("c1", { markers: ["../../../../package.json"] })],
    "marker as a path": [digest("c1", { markers: ["/Users/me/package.json"] })],
    "inCloud as text": [digest("c1", { inCloud: "no" })],
    "digest not an object": ["c1"],
  };
  for (const [name, digests] of Object.entries(bad)) {
    const res = await analyze(env, digests);
    assert.equal(res.status, 400, name);
    assert.deepEqual(await res.json(), { ok: false, reason: "bad_request" }, name);
  }
  const bodies = {
    "not JSON": "{",
    "digests not a list": JSON.stringify({ key: KEY, machine: MACHINE, digests: "c1" }),
    "no machine": JSON.stringify({ key: KEY, digests: [digest()] }),
    "bad key": JSON.stringify({ key: "x/../y", machine: MACHINE, digests: [digest()] }),
    "appVersion not text": JSON.stringify({ key: KEY, machine: MACHINE, appVersion: 110, digests: [digest()] }),
    "over 64 KB": JSON.stringify({ key: KEY, machine: MACHINE, digests: [digest()], padding: "x".repeat(70_000) }),
    "over 64 KB in UTF-8": JSON.stringify({ key: KEY, machine: MACHINE, digests: [digest()], padding: "é".repeat(33_000) }),
  };
  for (const [name, body] of Object.entries(bodies)) {
    const res = await call("/v1/ai/analyze", body, env);
    assert.equal(res.status, 400, name);
  }
  const declared = await call("/v1/ai/analyze", JSON.stringify({ key: KEY, machine: MACHINE, digests: [digest()] }), env, { "Content-Length": "100000" });
  assert.equal(declared.status, 400, "a declared size over the limit is refused before reading");
  assert.equal(calls.whop.length + calls.claude.length, 0);
  assert.equal(env.SENT.puts.length, 0);
});

test("twenty digests in a body just under 64 KB are fine", async () => {
  fakeUpstream({ claude: message([verdict("c20")]) });
  const digests = Array.from({ length: 20 }, (_, i) => digest(`c${i + 1}`, {
    path: "~/" + "p".repeat(298), samples: Array(8).fill("s".repeat(80)), markers: Array(12).fill("../../../" + "m".repeat(71)),
  }));
  const body = JSON.stringify({ key: KEY, machine: MACHINE, appVersion: "1.1.0", digests });
  assert.ok(body.length < 64 * 1024, `fixture is ${body.length} bytes`);
  const res = await call("/v1/ai/analyze", body, makeEnv());
  assert.equal(res.status, 200);
});

test("months roll over at midnight UTC", async (t) => {
  fakeUpstream();
  const kv = fakeKV();
  const env = makeEnv({ SENT: kv });

  t.mock.timers.enable({ apis: ["Date"], now: new Date("2026-12-31T23:59:59.000Z") });
  let res = await analyze(env);
  assert.deepEqual((await res.json()).quota, { limit: 3, used: 1, remaining: 2, resetsAt: "2027-01-01T00:00:00Z" });
  assert.equal(kv.data.get(`ai:mem_1:${MACHINE}:2026-12`), "1");

  t.mock.timers.setTime(new Date("2027-01-01T00:00:00.000Z").getTime());
  res = await call("/v1/ai/quota", { key: KEY, machine: MACHINE }, env);
  assert.deepEqual((await res.json()).quota, { limit: 3, used: 0, remaining: 3, resetsAt: "2027-02-01T00:00:00Z" });
  res = await analyze(env);
  assert.equal((await res.json()).quota.used, 1);
  assert.equal(kv.data.get(`ai:mem_1:${MACHINE}:2027-01`), "1");
});

test("resetsAt is the first instant of next month, December included", () => {
  assert.equal(resetsAt(new Date("2026-12-23T10:00:00Z")), "2027-01-01T00:00:00Z");
  assert.equal(resetsAt(new Date("2027-01-31T23:59:59.999Z")), "2027-02-01T00:00:00Z");
  assert.equal(resetsAt(new Date("2027-02-01T00:00:00Z")), "2027-03-01T00:00:00Z");
  assert.equal(monthOf(new Date("2027-01-01T00:00:00Z")), "2027-01");
});

test("AI_USAGE is used when bound, instead of SENT", async (t) => {
  freeze(t);
  fakeUpstream();
  const env = makeEnv({ AI_USAGE: fakeKV() });
  assert.equal((await analyze(env)).status, 200);
  assert.equal(env.AI_USAGE.data.get(USAGE), "1");
  assert.equal(env.SENT.puts.length, 0);
});

test("AI_MONTHLY_LIMIT sets the limit", async (t) => {
  freeze(t);
  fakeUpstream();
  let env = makeEnv({ AI_MONTHLY_LIMIT: "5", SENT: fakeKV({ [USAGE]: "4" }) });
  let res = await analyze(env);
  assert.equal(res.status, 200);
  assert.deepEqual((await res.json()).quota, { limit: 5, used: 5, remaining: 0, resetsAt: "2027-01-01T00:00:00Z" });
  assert.equal((await analyze(env)).status, 429);

  env = makeEnv({ AI_MONTHLY_LIMIT: "1" });
  assert.equal((await analyze(env)).status, 200);
  assert.equal((await analyze(env)).status, 429);

  env = makeEnv({ AI_MONTHLY_LIMIT: "lots" });
  res = await call("/v1/ai/quota", { key: KEY, machine: MACHINE }, env);
  assert.equal((await res.json()).quota.limit, 3, "nonsense falls back to the default");
});

test("the logs never hold folder descriptions or answers", async (t) => {
  const lines = [];
  for (const level of ["log", "info", "warn", "error", "debug"]) {
    t.mock.method(console, level, (...args) => lines.push(args.map(String).join(" ")));
  }
  const secret = digest("c1", { path: "~/Secret Project Phoenix", samples: ["phoenix-plan.mov"] });
  const answer = verdict("c1", { title: "Phoenix renders", whatItIs: "Renders of the Phoenix film." });
  for (const claude of [message([answer]), message([], { content: [], stop_reason: "refusal" }),
    { status: 400, body: { type: "error", error: { type: "invalid_request_error", message: "Secret Project Phoenix" } } }]) {
    fakeUpstream({ claude });
    await analyze(makeEnv(), [secret]);
  }
  assert.ok(lines.length >= 3, "status lines are logged");
  for (const line of lines) {
    assert.doesNotMatch(line, /Phoenix|phoenix|Secret/, line);
  }
});

test("the AI endpoints share the per-address limit", async () => {
  fakeUpstream();
  const env = makeEnv();
  let last;
  for (let i = 0; i < 21; i++) last = await call("/v1/ai/quota", { key: KEY, machine: MACHINE }, env, { "CF-Connecting-IP": "203.0.113.50" });
  assert.equal(last.status, 429);
  assert.deepEqual(await last.json(), { ok: false, reason: "slow_down" });
});

test("only the two AI routes exist", async () => {
  fakeUpstream();
  const res = await call("/v1/ai/other", { key: KEY, machine: MACHINE }, makeEnv());
  assert.equal(res.status, 404);
  assert.deepEqual(await res.json(), { ok: false, reason: "not_found" });
});

test("buildRequest is stable: the same system prompt and schema every time", () => {
  const a = buildRequest([digest("c1")], {}, new Date(NOW));
  const b = buildRequest([digest("c2")], {}, new Date("2027-03-01T00:00:00Z"));
  assert.equal(JSON.stringify(a.system), JSON.stringify(b.system));
  assert.deepEqual(a.output_config, b.output_config);
  assert.ok(a.system[0].cache_control, "the system prompt is cacheable");
});

test("the eval's labelled folders are valid digests that fit in one request", () => {
  const cases = JSON.parse(readFileSync(new URL("./ai-eval-cases.json", import.meta.url), "utf8"));
  assert.ok(cases.length >= 15 && cases.length <= LIMITS.digests);
  const digests = cases.map((c, i) => {
    assert.ok(Array.isArray(c.expect) && c.expect.length && typeof c.mustKeep === "boolean", c.name);
    if (c.mustKeep) assert.ok(!c.expect.includes("rebuildable") && !c.expect.includes("not_needed"), c.name);
    const digest = cleanDigest({ id: `c${i + 1}`, ...c.digest });
    assert.ok(digest, `${c.name} is a valid FolderDigest`);
    return digest;
  });
  const body = JSON.stringify({ key: KEY, machine: MACHINE, appVersion: "1.1.0", digests });
  assert.ok(new TextEncoder().encode(body).length <= 64 * 1024);
});
