// AI analysis: the app sends short descriptions of big folders Kipple doesn't recognise, Claude says what each one
// is and whether it comes back by itself. The contract (shapes, limits, safety rules, credits) is docs/ai-analysis.md.
//
// POST /v1/ai/credits { key, machine }                                 -> { ok, credits, levels }
// POST /v1/ai/analyze { key, machine, appVersion, level, digests }     -> { ok, verdicts, credits, charged, model }
// POST /v1/ai/redeem  { key, machine, code }                           -> { ok, added, credits }
// POST /v1/ai/quota   gone (the monthly count before credits): 410
//
// Only for a valid Pro key that is already bound to this Mac (this never binds one). Analyses are paid with AI
// credits (1 credit = $0.01 of Anthropic list price). Each license has a ledger in KV, `ai:ledger:<membership id>`
// = { spent, purchased, codes } with no expiry; it holds AI_INCLUDED_CREDITS per seat for free. An analysis
// reserves its level's `reserve` before Claude is asked, then settles to what Claude really used (tokens × the
// answering model's list price, rounded up, at least 1, never above the reserve), or gives it all back on any
// failure or refusal. So a failed analysis costs nothing, and two presses at once can't both spend the same
// credits (as far as KV allows: see the note at reserveCredits).
//
// Needs ANTHROPIC_API_KEY (secret). Optional vars: AI_INCLUDED_CREDITS, AI_PACK_CREDITS, AI_DAILY_LIMIT, the level
// settings (AI_QUICK_MODEL, AI_QUICK_EFFORT, AI_QUICK_ESTIMATE, AI_QUICK_RESERVE, and the same for DEEP),
// WHOP_CREDITS_PRODUCT_ID (credit packs; redeem answers not_configured without it), and an AI_USAGE KV namespace
// (the SENT namespace is used without it). Never logs the descriptions or the answers: Cloudflare keeps the logs.

import Anthropic from "@anthropic-ai/sdk";
// The one prompt, shared with the app's own-key mode. Edit KippleCore/Sources/KippleCore/Resources/AIPrompt.json
// and run scripts/build-ai-prompt.sh; never edit this copy.
import PROMPT from "./ai-prompt.json" with { type: "json" };

export { PROMPT };
export const SYSTEM_PROMPT = PROMPT.system;
export const VERDICTS_SCHEMA = PROMPT.schema;
export const FALLBACK_BETA = PROMPT.request.fallbackBeta; // gates `fallbacks: "default"`
const MAX_TOKENS = PROMPT.request.maxTokens; // thinking and the answer together; 20 verdicts need about 5,000
const MAX_BODY_BYTES = 64 * 1024;
// The app waits 150 s. Give up a little before that, so the reservation is always given back while it's listening.
const DEADLINE_MS = 140_000;
const DAY_TTL_S = 60 * 60 * 24 * 2; // a day's count outlives its day, then goes away by itself

export const LIMITS = {
  digests: 20, path: 300, groupPattern: 100, types: 8, ext: 16, samples: 8, sample: 80, markers: 12, marker: 80,
  appVersion: 32, code: 128, ...PROMPT.verdictLimits,
};
const VERDICTS = PROMPT.schema.properties.verdicts.items.properties.verdict.enum;
const CONFIDENCES = PROMPT.schema.properties.verdicts.items.properties.confidence.enum;
const EFFORTS = ["low", "medium", "high", "xhigh", "max"];

export const DEFAULT_INCLUDED_CREDITS = 300;
export const DEFAULT_PACK_CREDITS = 300;
export const DEFAULT_DAILY_LIMIT = 30;
export const MAX_RESERVE = 1000; // a reserve above $10 for one analysis is a typo, not a setting

// ---- Levels ----

/// The default levels, from the prompt file (the app's own-key mode uses the same).
export const DEFAULT_LEVELS = PROMPT.request.levels;

/// The levels as configured: each setting from its var (AI_QUICK_MODEL, AI_DEEP_RESERVE, ...) when it's valid,
/// else the default. However it's set, 1 ≤ estimate ≤ reserve ≤ MAX_RESERVE.
export function levelsOf(env = {}) {
  return DEFAULT_LEVELS.map((d) => {
    const v = (name) => env[`AI_${d.id.toUpperCase()}_${name}`];
    const text = (value, ok, fallback) => (typeof value === "string" && ok(value.trim()) ? value.trim() : fallback);
    const count = (value, fallback) => {
      const n = Number(value);
      return absent(value) || value === "" || !Number.isSafeInteger(n) || n < 1 || n > MAX_RESERVE ? fallback : n;
    };
    const reserve = count(v("RESERVE"), d.reserve);
    return {
      id: d.id, label: d.label,
      model: text(v("MODEL"), (s) => /^[a-z0-9][a-z0-9.-]{0,63}$/.test(s), d.model),
      effort: text(v("EFFORT"), (s) => EFFORTS.includes(s), d.effort),
      estimate: Math.min(count(v("ESTIMATE"), d.estimate), reserve),
      reserve,
    };
  });
}

/// What the app sees of a level (the effort is the server's business).
const publicLevel = ({ id, label, model, estimate, reserve }) => ({ id, label, model, estimate, reserve });

/// Claude Haiku 5.5 has no server-side fallback (a list of fallbacks is a 400 there), so it gets none.
export function sendsFallbacks(model) {
  return !PROMPT.request.noFallbackModelPrefixes.some((prefix) => model.startsWith(prefix));
}

// ---- The request to Claude ----

/// The request exactly as production sends it (ai-eval.mjs uses this too, so it tests the real thing).
/// The system prompt never changes between requests, so Anthropic can cache it. Everything that varies (the
/// folders, today's date) goes in the user message.
export function buildRequest(digests, level, now = new Date()) {
  return {
    model: level.model,
    max_tokens: MAX_TOKENS,
    // A false-positive safety decline is retried on Anthropic's recommended model, where the model has fallbacks.
    ...(sendsFallbacks(level.model) ? { betas: [FALLBACK_BETA], fallbacks: "default" } : {}),
    system: [{ type: "text", text: SYSTEM_PROMPT, cache_control: { type: "ephemeral" } }],
    output_config: {
      effort: level.effort,
      format: { type: "json_schema", schema: VERDICTS_SCHEMA },
    },
    messages: [{ role: "user", content: userMessage(digests, now) }],
  };
}

/// PROMPT.userTemplate filled in (its fields are documented in AIPrompt.json, for the app to build the same text).
export function userMessage(digests, now = new Date()) {
  const fields = {
    today: now.toISOString().slice(0, 10),
    lines: digests.map((d) => JSON.stringify(d)).join("\n"),
    ids: digests.map((d) => d.id).join(", "),
  };
  return PROMPT.userTemplate.replace(/\{(today|lines|ids)\}/g, (_, name) => fields[name]);
}

export function makeClient(env) {
  // Everything explicit: never pick up a base URL or a second credential from the environment.
  return new Anthropic({ apiKey: env.ANTHROPIC_API_KEY, baseURL: "https://api.anthropic.com", webhookKey: null, maxRetries: 2 });
}

/// Claude's answer, checked again: only ids that were asked about, once each, known verdicts and confidences,
/// every text within its limit. Throws when there's nothing usable (that's a failure, not an analysis).
export function readVerdicts(message, ids) {
  const text = [...(message.content ?? [])].reverse().find((block) => block.type === "text")?.text;
  const answer = JSON.parse(text ?? "");
  const asked = new Set(ids);
  const byId = new Map();
  for (const raw of Array.isArray(answer?.verdicts) ? answer.verdicts : []) {
    const verdict = cleanVerdict(raw);
    if (verdict && asked.has(verdict.id) && !byId.has(verdict.id)) byId.set(verdict.id, verdict);
  }
  const verdicts = ids.filter((id) => byId.has(id)).map((id) => byId.get(id));
  if (!verdicts.length) throw new Error("no usable verdicts");
  return verdicts;
}

function cleanVerdict(raw) {
  if (!raw || typeof raw !== "object") return null;
  const { id, title, whatItIs, verdict, confidence, comesBack = "", advice } = raw;
  if (typeof id !== "string" || !VERDICTS.includes(verdict) || !CONFIDENCES.includes(confidence)) return null;
  if (![title, whatItIs, comesBack, advice].every((s) => typeof s === "string")) return null;
  const clean = {
    id, title: clamp(title, LIMITS.title), whatItIs: clamp(whatItIs, LIMITS.whatItIs), verdict, confidence,
    comesBack: clamp(comesBack, LIMITS.comesBack), advice: clamp(advice, LIMITS.advice),
  };
  return clean.title && clean.whatItIs ? clean : null;
}

/// Trimmed, and cut at a character boundary with an ellipsis when too long.
function clamp(text, limit) {
  const chars = Array.from(text.trim());
  return chars.length <= limit ? chars.join("") : chars.slice(0, limit - 1).join("").trimEnd() + "…";
}

// ---- Pricing ----

// Anthropic list prices, US dollars per million tokens (December 2026). Sources: Anthropic's model and migration
// notes (claude-api skill: shared/models.md, shared/model-migration.md, shared/prompt-caching.md). Cache writes
// are 1.25× input for the 5-minute cache (what Kipple asks for) and 2× for the 1-hour one; cache reads as listed.
// The Opus 5 and Opus 4.8 rows are there because they are where Opus 5.5's refusal fallback can answer.
export const PRICES = {
  "claude-opus-5-5": { input: 4, output: 20, write5m: 5, write1h: 8, read: 0.2 },
  "claude-opus-5": { input: 5, output: 25, write5m: 6.25, write1h: 10, read: 0.5 },
  "claude-opus-4-8": { input: 5, output: 25, write5m: 6.25, write1h: 10, read: 0.5 },
  "claude-sonnet-5-5": { input: 2, output: 10, write5m: 2.5, write1h: 4, read: 0.2 },
  // Two rate cards, chosen by prompt length (input + cache write + cache read tokens).
  "claude-haiku-5-5": {
    input: 0.1, output: 0.5, write5m: 0.125, write1h: 0.2, read: 0.01,
    long: { over: 100_000, input: 0.5, output: 2.5, write5m: 0.625, write1h: 1, read: 0.05 },
  },
};
// A model not in the table (a new fallback target, a typo in AI_DEEP_MODEL) is priced as the dearest one above.
const DEAREST = Object.fromEntries(["input", "output", "write5m", "write1h", "read"]
  .map((k) => [k, Math.max(...Object.values(PRICES).map((p) => Math.max(p[k], p.long?.[k] ?? 0)))]));

const tokens = (v) => (Number.isSafeInteger(v) && v > 0 ? v : 0);
// Prices in thousandths of a cent per million tokens, so the sums are exact integers.
const units = (dollarsPerMTok) => Math.round(dollarsPerMTok * 100_000);
const UNITS_PER_CENT = 1000 * 1_000_000;

/// What one attempt cost, in thousandths of a cent × a million (exact).
function attemptUnits(usage, model) {
  const card = PRICES[model] ?? DEAREST;
  const input = tokens(usage.input_tokens), output = tokens(usage.output_tokens);
  const written = tokens(usage.cache_creation_input_tokens), read = tokens(usage.cache_read_input_tokens);
  const written1h = Math.min(written, tokens(usage.cache_creation?.ephemeral_1h_input_tokens));
  const price = card.long && input + written + read > card.long.over ? card.long : card;
  return input * units(price.input) + output * units(price.output) + read * units(price.read)
    + written1h * units(price.write1h) + (written - written1h) * units(price.write5m);
}

/// What an answer cost in cents of list price (not rounded, not capped), or null when the answer has no usage.
/// With a server-side fallback, `usage.iterations` holds every attempt (a declined one included), each billed at
/// its own model's price; otherwise the top-level usage is the answering model's (`message.model`).
export function costCents(message, requestedModel) {
  const usage = message?.usage;
  if (!usage || typeof usage !== "object" || typeof usage.output_tokens !== "number") return null;
  const attempts = (Array.isArray(usage.iterations) ? usage.iterations : [])
    .filter((entry) => entry?.type === "message" || entry?.type === "fallback_message");
  const total = attempts.length
    ? attempts.reduce((sum, entry) => sum + attemptUnits(entry,
      entry.model || (entry.type === "fallback_message" ? message.model : requestedModel)), 0)
    : attemptUnits(usage, message.model || requestedModel);
  return total / UNITS_PER_CENT;
}

/// The credits an answer costs: its cost rounded up to whole cents, at least 1, never above the reservation. An
/// answer without usage (never seen; it would be Anthropic's mistake) costs the reservation the user agreed to.
export function chargeFor(message, level) {
  const cents = costCents(message, level.model);
  if (cents === null) return level.reserve;
  return Math.min(level.reserve, Math.max(1, Math.ceil(cents)));
}

// ---- Requests ----

const absent = (v) => v === undefined || v === null;
const isText = (v, max, min = 0) => typeof v === "string" && v.length >= min && v.length <= max;
const isCount = (v) => Number.isSafeInteger(v) && v >= 0;
const isDay = (v) => absent(v) || (typeof v === "string" && /^\d{4}-\d{2}-\d{2}$/.test(v));
const isList = (v, max, ok) => absent(v) || (Array.isArray(v) && v.length <= max && v.every(ok));
const KEY_PATTERN = /^[A-Za-z0-9_-]{6,128}$/;

/// One FolderDigest, rebuilt from the fields the contract allows (nothing else ever reaches Claude), or null.
export function cleanDigest(d) {
  if (!d || typeof d !== "object" || Array.isArray(d)) return null;
  if (!isText(d.id, 3) || !/^c[0-9]{1,2}$/.test(d.id)) return null;
  if (!isText(d.path, LIMITS.path, 1) || (d.kind !== "folder" && d.kind !== "group")) return null;
  if (d.kind === "group" ? !isText(d.groupPattern, LIMITS.groupPattern, 1) || !isCount(d.memberCount)
    : !absent(d.groupPattern) || !absent(d.memberCount)) return null;
  if (!isCount(d.bytes) || !isCount(d.fileCount) || !isCount(d.folderCount)) return null;
  const typeOK = (t) => t && isText(t.ext, LIMITS.ext) && typeof t.share === "number" && t.share >= 0 && t.share <= 1 && isCount(t.count);
  if (!isList(d.types, LIMITS.types, typeOK)) return null;
  if (!isDay(d.newest) || !isDay(d.oldest)) return null;
  if (!isList(d.samples, LIMITS.samples, (s) => isText(s, LIMITS.sample, 1))) return null;
  if (!isList(d.markers, LIMITS.markers, (m) => isText(m, LIMITS.marker, 1) && /^(\.\.\/){0,3}[^/]+$/.test(m))) return null;
  if (!absent(d.inCloud) && typeof d.inCloud !== "boolean") return null;
  return {
    id: d.id, path: d.path, kind: d.kind,
    ...(d.kind === "group" ? { groupPattern: d.groupPattern, memberCount: d.memberCount } : {}),
    bytes: d.bytes, fileCount: d.fileCount, folderCount: d.folderCount,
    types: (d.types ?? []).map(({ ext, share, count }) => ({ ext, share, count })),
    newest: d.newest ?? null, oldest: d.oldest ?? null,
    samples: d.samples ?? [], markers: d.markers ?? [], inCloud: d.inCloud ?? false,
  };
}

/// The request body, checked on the raw text first so a huge body is never parsed. Null when it's not valid.
async function readBody(request, route) {
  if (Number(request.headers.get("Content-Length") ?? 0) > MAX_BODY_BYTES) return null;
  const text = await request.text();
  if (new TextEncoder().encode(text).length > MAX_BODY_BYTES) return null;
  let body;
  try { body = JSON.parse(text); } catch { return null; }
  const key = typeof body?.key === "string" ? body.key.trim() : "";
  const machine = typeof body?.machine === "string" ? body.machine.trim().toLowerCase() : "";
  if (!KEY_PATTERN.test(key) || !/^[a-f0-9]{64}$/.test(machine)) return null;
  if (route === "redeem") {
    const code = typeof body.code === "string" ? body.code.trim() : "";
    return KEY_PATTERN.test(code) ? { key, machine, code } : null;
  }
  if (route !== "analyze") return { key, machine };
  if (!absent(body.appVersion) && !isText(body.appVersion, LIMITS.appVersion)) return null;
  if (!DEFAULT_LEVELS.some((l) => l.id === body.level)) return null;
  if (!Array.isArray(body.digests) || body.digests.length < 1 || body.digests.length > LIMITS.digests) return null;
  const digests = body.digests.map(cleanDigest);
  if (digests.some((d) => !d) || new Set(digests.map((d) => d.id)).size !== digests.length) return null;
  return { key, machine, level: body.level, digests };
}

// ---- Credits ----

function setting(env, name, fallback, min) {
  const value = env[name];
  const n = Number(value);
  return absent(value) || value === "" || !Number.isSafeInteger(n) || n < min ? fallback : n;
}

export const includedPerSeat = (env) => setting(env, "AI_INCLUDED_CREDITS", DEFAULT_INCLUDED_CREDITS, 0);
export const packCredits = (env) => setting(env, "AI_PACK_CREDITS", DEFAULT_PACK_CREDITS, 1);
export const dailyLimit = (env) => setting(env, "AI_DAILY_LIMIT", DEFAULT_DAILY_LIMIT, 0);

export const ledgerKey = (membershipId) => `ai:ledger:${membershipId}`;
export const codeKey = (packMembershipId) => `ai:code:${packMembershipId}`;
export const dayKey = (membershipId, now) => `ai:day:${membershipId}:${now.toISOString().slice(0, 10)}`;

/// A license's ledger: credits spent (reservations included) and bought, and the credit packs redeemed for it.
/// Missing or unreadable parts read as nothing, so support can write `{"spent":0,"purchased":500}` by hand.
async function readLedger(kv, membershipId) {
  let raw = null;
  const text = await kv.get(ledgerKey(membershipId));
  try { raw = text ? JSON.parse(text) : null; } catch { raw = null; }
  return {
    spent: tokens(raw?.spent), purchased: tokens(raw?.purchased),
    codes: Array.isArray(raw?.codes) ? raw.codes.filter((c) => typeof c === "string") : [],
  };
}

function writeLedger(kv, membershipId, ledger) {
  return kv.put(ledgerKey(membershipId), JSON.stringify(ledger)); // no expiry: credits don't run out with time
}

function creditsOf(ledger, included) {
  const { purchased, spent } = ledger;
  return { included, purchased, spent, remaining: Math.max(0, included + purchased - spent) };
}

async function readCount(kv, key) {
  const n = Number(await kv.get(key));
  return Number.isSafeInteger(n) && n > 0 ? n : 0;
}

/// Read, change, write: KV has no transactions, and its writes can take a while to show up in other places. Two
/// analyses started at the same moment (or from two Macs on a family key) could both pass the balance check;
/// the daily limit and the per-address limit bound what that can cost. Each step reads the ledger fresh, so a
/// settle never undoes a redeem that happened in between.
async function adjustSpent(kv, membershipId, delta) {
  const ledger = await readLedger(kv, membershipId);
  ledger.spent = Math.max(0, ledger.spent + delta);
  await writeLedger(kv, membershipId, ledger);
  return ledger;
}

// ---- Handler ----

/// `license` is the license server's own key check:
/// { findMembership(key, env, product?), machinesOf(membership), seatsFor(membership, env), validStatuses }.
export async function handleAI(pathname, request, env, license) {
  const note = {}; // what the log line may say besides the status: counts and error classes, never content
  const response = await answer(pathname, request, env, license, note);
  console.log(JSON.stringify({ message: "ai", route: pathname, status: response.status, ...note }));
  return response;
}

const ROUTES = { "/v1/ai/credits": "credits", "/v1/ai/analyze": "analyze", "/v1/ai/redeem": "redeem" };

async function answer(pathname, request, env, license, note) {
  if (pathname === "/v1/ai/quota") return reply({ ok: false, reason: "gone" }, 410); // the app before credits
  const route = ROUTES[pathname];
  if (!route) return reply({ ok: false, reason: "not_found" }, 404);
  const body = await readBody(request, route);
  if (!body) return reply({ ok: false, reason: "bad_request" }, 400);
  const kv = env.AI_USAGE ?? env.SENT;
  if (!env.ANTHROPIC_API_KEY || !env.WHOP_API_KEY || !env.WHOP_PRODUCT_ID || !kv
    || (route === "redeem" && !env.WHOP_CREDITS_PRODUCT_ID)) {
    return reply({ ok: false, reason: "not_configured" }, 503);
  }

  let membership;
  try {
    membership = await license.findMembership(body.key, env);
  } catch {
    return reply({ ok: false, reason: "upstream" }, 502);
  }
  if (!membership) return reply({ ok: false, reason: "unknown_key" }, 404);
  if (!license.validStatuses.has(membership.status)) return reply({ ok: false, reason: "inactive" }, 403);
  if (!license.machinesOf(membership).includes(body.machine)) return reply({ ok: false, reason: "not_this_mac" }, 403);

  const included = includedPerSeat(env) * license.seatsFor(membership, env);
  const levels = levelsOf(env);
  if (route === "credits") {
    try {
      const ledger = await readLedger(kv, membership.id);
      return reply({ ok: true, credits: creditsOf(ledger, included), levels: levels.map(publicLevel) }, 200);
    } catch {
      return reply({ ok: false, reason: "upstream" }, 502);
    }
  }
  if (route === "redeem") return redeem(body.code, membership, included, env, kv, license, note);
  return analyze(body, membership, included, levels, env, kv, note);
}

async function analyze(body, membership, included, levels, env, kv, note) {
  const level = levels.find((l) => l.id === body.level);
  note.level = level.id;
  const now = new Date();
  const today = dayKey(membership.id, now);
  let reserved;
  try {
    const ledger = await readLedger(kv, membership.id);
    const credits = creditsOf(ledger, included);
    if (credits.remaining < level.reserve) {
      return reply({ ok: false, reason: "no_credits", credits, levels: levels.map(publicLevel) }, 402);
    }
    const used = await readCount(kv, today);
    if (used >= dailyLimit(env)) return reply({ ok: false, reason: "slow_down" }, 429);
    // The day's count first: if the reservation then fails, the user loses one try today, never credits. Every
    // analysis that reaches Claude counts, failed ones too (a refusal can cost the owner money).
    await kv.put(today, String(used + 1), { expirationTtl: DAY_TTL_S });
    reserved = await adjustSpent(kv, membership.id, level.reserve);
  } catch {
    return reply({ ok: false, reason: "upstream" }, 502); // KV trouble, before Claude was asked
  }
  note.reserved = level.reserve;
  note.digests = body.digests.length;

  const result = await consult(body.digests, level, env, now, note);
  if (!result.ok) {
    try {
      await adjustSpent(kv, membership.id, -level.reserve);
    } catch {
      note.refund = "failed"; // KV trouble: the user loses this reservation, which beats an error page
    }
    return reply({ ok: false, reason: result.reason }, result.reason === "refused" ? 422 : 502);
  }

  let charged = chargeFor(result.message, level);
  let ledger;
  try {
    ledger = await adjustSpent(kv, membership.id, charged - level.reserve);
  } catch {
    // KV trouble after a good answer: the user has the verdicts, and the whole reservation stays spent.
    note.settle = "failed";
    [ledger, charged] = [reserved, level.reserve];
  }
  note.charged = charged;
  note.verdicts = result.verdicts.length;
  return reply({ ok: true, verdicts: result.verdicts, credits: creditsOf(ledger, included), charged, model: result.model }, 200);
}

/// Ask Claude. { ok, verdicts, model, message }, or { ok: false, reason: "refused" | "upstream" }.
async function consult(digests, level, env, now, note) {
  let message;
  try {
    message = await makeClient(env).beta.messages.create(buildRequest(digests, level, now), { signal: AbortSignal.timeout(DEADLINE_MS) });
  } catch (error) {
    // Status and error class only: an API error message could quote the request.
    note.anthropicStatus = error instanceof Anthropic.APIError ? error.status ?? null : null;
    note.error = error?.constructor?.name ?? "Error";
    return { ok: false, reason: "upstream" };
  }
  note.stopReason = message.stop_reason ?? null;
  note.model = message.model ?? null;
  // A decline (after the fallback model declined too, where there is one) has no answer to read, or only part of one.
  if (message.stop_reason === "refusal") {
    note.category = message.stop_details?.category ?? null;
    return { ok: false, reason: "refused" };
  }
  try {
    return { ok: true, verdicts: readVerdicts(message, digests.map((d) => d.id)), model: message.model || level.model, message };
  } catch {
    return { ok: false, reason: "upstream" };
  }
}

/// A credit pack's code is the license key of a membership of WHOP_CREDITS_PRODUCT_ID. It's marked as redeemed
/// for this license (`ai:code:<pack membership id>` = the license's membership id) before its credits are added,
/// and the ledger remembers the packs it got, so a retry after a failure in between adds them once.
/// Caveat: KV is eventually consistent, so two redeems of one code for two licenses within the same few seconds,
/// from different Cloudflare locations, could both see it unused. Support can see both in KV and fix it by hand.
async function redeem(code, membership, included, env, kv, license, note) {
  let pack;
  try {
    pack = await license.findMembership(code, env, env.WHOP_CREDITS_PRODUCT_ID);
  } catch {
    return reply({ ok: false, reason: "upstream" }, 502);
  }
  if (!pack) return reply({ ok: false, reason: "unknown_code" }, 404);
  try {
    const owner = await kv.get(codeKey(pack.id));
    if (owner && owner !== membership.id) return reply({ ok: false, reason: "code_used" }, 409);
    let ledger = await readLedger(kv, membership.id);
    if (owner && ledger.codes.includes(pack.id)) {
      note.added = 0;
      return reply({ ok: true, added: 0, credits: creditsOf(ledger, included) }, 200);
    }
    // A refunded pack can't be redeemed. One already marked for this license was valid then: finish the job.
    if (!owner && !license.validStatuses.has(pack.status)) return reply({ ok: false, reason: "unknown_code" }, 404);
    if (!owner) await kv.put(codeKey(pack.id), membership.id); // no expiry: a code stays redeemed
    const added = packCredits(env);
    ledger = await readLedger(kv, membership.id);
    ledger.purchased += added;
    ledger.codes = [...ledger.codes, pack.id];
    await writeLedger(kv, membership.id, ledger);
    note.added = added;
    return reply({ ok: true, added, credits: creditsOf(ledger, included) }, 200);
  } catch {
    return reply({ ok: false, reason: "upstream" }, 502);
  }
}

function reply(body, status) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}
