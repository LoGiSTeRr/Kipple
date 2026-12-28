// AI analysis: the app sends short descriptions of big folders Kipple doesn't recognise, Claude says what each one
// is and whether it comes back by itself. The contract (shapes, limits, safety rules, credits) is docs/ai-analysis.md.
//
// POST /v1/ai/credits { key, machine }                                 -> { ok, credits, levels }
// POST /v1/ai/analyze { key, machine, appVersion, level, request, digests } -> { ok, verdicts, credits, charged, model }
// POST /v1/ai/cancel  { key, machine, request }                        -> { ok, returned, credits }
// POST /v1/ai/free    { machine, appVersion, request, digests }        -> { ok, verdicts, model }  (no key: one for every Mac)
//                     its cancel is /v1/ai/cancel without a key         -> { ok, returned }
// POST /v1/ai/redeem  { key, machine, code }                           -> { ok, added, credits }
// POST /v1/ai/quota   gone (the monthly count before credits): 410
//
// POST /v1/ai/support { key, add? }  with "Authorization: Bearer <AI_SUPPORT_TOKEN>"  -> { ok, state }  (credits.mjs)
//
// Only for a valid Pro key that is already bound to this Mac (this never binds one). Analyses are paid with AI
// credits (1 credit = $0.01 of Anthropic list price); every license gets AI_INCLUDED_CREDITS per seat for free. The
// credits live in a Durable Object per license (ledger.js): an analysis holds its level's `reserve` before Claude is
// asked, then pays what Claude really used (tokens x the answering model's list price, rounded up, at least 1, never
// above the reserve), or nothing when there's no answer, or when the app hung up before it came. A hold nobody
// comes back for lets go by itself. When an answer got lost on its way, the app says so with `cancel` and the
// `request` id it had made up for it.
//
// Without Pro, a Mac gets AI_FREE_ANALYSES (1) Quick analysis to see what it's like. It's remembered by the Mac's
// scrambled ID alone, in a ledger of its own ("free:<machine>"). Anyone can make up such an ID, so all free analyses
// together have their own daily budget (AI_FREE_DAILY_BUDGET), inside the one for everyone: whatever happens there,
// customers keep theirs.
//
// Folders Claude leaves out (or that didn't fit into its answer) are asked about once more. When it declines the
// whole list, both halves are asked on their own, so one odd name can't cost the user every answer. What's still
// missing is named in `missing`.
//
// Needs ANTHROPIC_API_KEY (secret) and the AI_LEDGER Durable Object binding. Optional vars: AI_INCLUDED_CREDITS,
// AI_PACK_CREDITS, AI_DAILY_LIMIT, AI_DAILY_BUDGET (dollars a day for everyone together; then 429 until tomorrow),
// AI_PAUSED ("1" switches only the AI off: 429), the level settings (AI_QUICK_MODEL, AI_QUICK_EFFORT,
// AI_QUICK_ESTIMATE, AI_QUICK_RESERVE, and the same for DEEP), WHOP_CREDITS_PRODUCT_ID (credit packs; redeem answers
// not_configured without it) and AI_SUPPORT_TOKEN (secret; without it there is no support route). Trouble with
// Anthropic (key, balance, limits, the daily budget) is mailed to FOUNDER_EMAIL, at most once in six hours each.
// Never logs the descriptions or the answers: Cloudflare keeps the logs.

import Anthropic from "@anthropic-ai/sdk";
// The one prompt, shared with the app's own-key mode. Edit KippleCore/Sources/KippleCore/Resources/AIPrompt.json
// and run scripts/build-ai-prompt.sh; never edit this copy.
import PROMPT from "./ai-prompt.json" with { type: "json" };
import { FREE_TODAY, TODAY, codeLedger, freeLedger, ledger, licenseLedger } from "./ledger.js";
import { alertFounder } from "./keymail.js";

export { PROMPT };
export const SYSTEM_PROMPT = PROMPT.system;
export const VERDICTS_SCHEMA = PROMPT.schema;
export const FALLBACK_BETA = PROMPT.request.fallbackBeta; // gates `fallbacks: "default"`
const MAX_TOKENS = PROMPT.request.maxTokens; // thinking and the answer together; 20 verdicts need about 5,000
const MAX_BODY_BYTES = 64 * 1024;
// The app waits 150 s. Give up a little before that, so it always hears how it went.
const DEADLINE_MS = 140_000;
// Asking a second time only makes sense with enough of that left for a whole answer.
const SECOND_ASK_MS = 40_000;
const ALERT_EVERY_MS = 6 * 60 * 60 * 1000;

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
export const DEFAULT_DAILY_BUDGET = 25; // dollars, all licenses together
export const DEFAULT_FREE_ANALYSES = 1; // per Mac without Pro
export const DEFAULT_FREE_DAILY_BUDGET = 5; // dollars, all free analyses together, part of the daily budget
const FREE_LEVEL = "quick";
const FREE_TRIES = 5; // a day, for a Mac whose analyses keep failing
const FREE_PER_ADDRESS = 10; // an hour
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
  const text = [...(message.content ?? [])].reverse().find((block) => block.type === "text")?.text ?? "";
  const asked = new Set(ids);
  const byId = new Map();
  for (const raw of rawVerdicts(text)) {
    const verdict = cleanVerdict(raw);
    if (verdict && asked.has(verdict.id) && !byId.has(verdict.id)) byId.set(verdict.id, verdict);
  }
  const verdicts = ids.filter((id) => byId.has(id)).map((id) => byId.get(id));
  if (!verdicts.length) throw new Error("no usable verdicts");
  return verdicts;
}

/// The verdict objects in an answer. One that was cut off in the middle still counts for the verdicts it finished.
function rawVerdicts(text) {
  try {
    const answer = JSON.parse(text);
    return Array.isArray(answer?.verdicts) ? answer.verdicts : [];
  } catch { /* cut off: read it object by object */ }
  const out = [];
  const list = /"verdicts"\s*:\s*\[/.exec(text);
  if (!list) return out;
  let depth = 0, start = -1, quoted = false;
  for (let i = list.index + list[0].length; i < text.length; i++) {
    const ch = text[i];
    if (quoted) {
      if (ch === "\\") i++;
      else if (ch === '"') quoted = false;
    } else if (ch === '"') quoted = true;
    else if (ch === "{") { if (depth++ === 0) start = i; }
    else if (ch === "}" && depth > 0 && --depth === 0) {
      try { out.push(JSON.parse(text.slice(start, i + 1))); } catch { /* not one */ }
    } else if (ch === "]" && depth === 0) break;
  }
  return out;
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
  "claude-opus-5-6": { input: 4, output: 20, write5m: 5, write1h: 8, read: 0.2 },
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

/// The credits an analysis costs (one answer, or all of them when Claude was asked again): its cost rounded up to
/// whole cents, at least 1, never above the reservation. An answer without usage (never seen; it would be
/// Anthropic's mistake) costs the reservation the user agreed to.
export function chargeFor(answers, level) {
  const costs = [answers].flat().map((message) => costCents(message, level.model));
  if (costs.includes(null)) return level.reserve;
  const cents = costs.reduce((sum, c) => sum + c, 0);
  return Math.min(level.reserve, Math.max(1, Math.ceil(cents)));
}

// ---- Requests ----

const absent = (v) => v === undefined || v === null;
const isText = (v, max, min = 0) => typeof v === "string" && v.length >= min && v.length <= max;
const isCount = (v) => Number.isSafeInteger(v) && v >= 0;
const isDay = (v) => absent(v) || (typeof v === "string" && /^\d{4}-\d{2}-\d{2}$/.test(v));
const isList = (v, max, ok) => absent(v) || (Array.isArray(v) && v.length <= max && v.every(ok));
const KEY_PATTERN = /^[A-Za-z0-9_-]{6,128}$/;
const REQUEST_PATTERN = /^[A-Za-z0-9-]{16,64}$/; // a UUID the app makes up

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
  if (!isList(d.markers, LIMITS.markers, (m) => isText(m, 1024, 1) && /^(\.\.\/){0,3}[^/]+$/.test(m))) return null;
  if (![d.inCloud, d.partial, d.holdsLibrary].every((v) => absent(v) || typeof v === "boolean")) return null;
  return {
    id: d.id, path: d.path, kind: d.kind,
    ...(d.kind === "group" ? { groupPattern: d.groupPattern, memberCount: d.memberCount } : {}),
    bytes: d.bytes, fileCount: d.fileCount, folderCount: d.folderCount,
    types: (d.types ?? []).map(({ ext, share, count }) => ({ ext, share, count })),
    newest: d.newest ?? null, oldest: d.oldest ?? null,
    // A project file with a very long name is left out, never a reason to refuse the whole request.
    samples: d.samples ?? [], markers: (d.markers ?? []).filter((m) => m.length <= LIMITS.marker), inCloud: d.inCloud ?? false,
    ...(d.partial ? { partial: true } : {}), ...(d.holdsLibrary ? { holdsLibrary: true } : {}),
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
  const free = route === "free" || (route === "cancel" && absent(body?.key));
  if (!(free || KEY_PATTERN.test(key)) || !/^[a-f0-9]{64}$/.test(machine)) return null;
  if (route === "redeem") {
    const code = typeof body.code === "string" ? body.code.trim() : "";
    return KEY_PATTERN.test(code) ? { key, machine, code } : null;
  }
  if (route === "cancel") return isText(body.request, 64) && REQUEST_PATTERN.test(body.request) ? { key, machine, free, request: body.request } : null;
  if (route !== "analyze" && !free) return { key, machine };
  if (!absent(body.request) && !(isText(body.request, 64) && REQUEST_PATTERN.test(body.request))) return null;
  if (!absent(body.appVersion) && !isText(body.appVersion, LIMITS.appVersion)) return null;
  const level = free ? FREE_LEVEL : body.level;
  if (!DEFAULT_LEVELS.some((l) => l.id === level)) return null;
  if (!Array.isArray(body.digests) || body.digests.length < 1 || body.digests.length > LIMITS.digests) return null;
  const digests = body.digests.map(cleanDigest);
  if (digests.some((d) => !d) || new Set(digests.map((d) => d.id)).size !== digests.length) return null;
  return { key, machine, free, level, digests, request: body.request ?? crypto.randomUUID() };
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
export const dailyBudgetCents = (env) => setting(env, "AI_DAILY_BUDGET", DEFAULT_DAILY_BUDGET, 0) * 100;
export const freeAnalyses = (env) => setting(env, "AI_FREE_ANALYSES", DEFAULT_FREE_ANALYSES, 0);
export const freeBudgetCents = (env) => setting(env, "AI_FREE_DAILY_BUDGET", DEFAULT_FREE_DAILY_BUDGET, 0) * 100;

const dateOf = (now) => now.toISOString().slice(0, 10);

/// What the app shows. Credits on hold for an analysis that's still running aren't free, but aren't spent either.
function creditsOf(state, included) {
  const { purchased, spent, held = 0 } = state;
  return { included, purchased, spent, remaining: Math.max(0, included + purchased - spent - held) };
}

// ---- Handler ----

/// `license` is the license server's own key check:
/// { findMembership(key, env, product?), machinesOf(membership), seatsFor(membership, env), validStatuses }.
export async function handleAI(pathname, request, env, license, ctx) {
  const note = {}; // what the log line may say besides the status: counts and error classes, never content
  // Kept alive when the app hangs up, so an analysis that's nearly done can still tidy up after itself.
  const work = answer(pathname, request, env, license, note, ctx);
  ctx?.waitUntil?.(work.catch(() => {}));
  const response = await work;
  console.log(JSON.stringify({ message: "ai", route: pathname, status: response.status, ...note }));
  return response;
}

const ROUTES = {
  "/v1/ai/credits": "credits", "/v1/ai/analyze": "analyze", "/v1/ai/redeem": "redeem", "/v1/ai/cancel": "cancel", "/v1/ai/free": "free",
};

// Best effort, per Worker instance: one address can't use up everyone's free analyses in a minute.
const freeAsks = new Map();
function tooManyFree(request, now = Date.now()) {
  const address = request.headers.get("CF-Connecting-IP");
  if (!address) return false;
  const asks = (freeAsks.get(address) ?? []).filter((at) => now - at < 3_600_000);
  asks.push(now);
  if (freeAsks.size > 10_000) freeAsks.clear();
  freeAsks.set(address, asks);
  return asks.length > FREE_PER_ADDRESS;
}

async function answer(pathname, request, env, license, note, ctx) {
  if (pathname === "/v1/ai/quota") return reply({ ok: false, reason: "gone" }, 410); // the app before credits
  if (pathname === "/v1/ai/support" && env.AI_SUPPORT_TOKEN) return support(request, env, license);
  const route = ROUTES[pathname];
  if (!route) return reply({ ok: false, reason: "not_found" }, 404);
  const body = await readBody(request, route);
  if (!body) return reply({ ok: false, reason: "bad_request" }, 400);
  if (body.free) {
    if (!env.ANTHROPIC_API_KEY || !env.AI_LEDGER || !freeAnalyses(env)) return reply({ ok: false, reason: "not_configured" }, 503);
    const account = { free: true, ledger: freeLedger(body.machine), included: freeAnalyses(env) };
    if (route === "cancel") return cancel(body, account, env, note);
    if (tooManyFree(request)) return reply({ ok: false, reason: "slow_down" }, 429);
    return analyze(body, account, levelsOf(env), env, note, ctx, request.signal);
  }
  if (!env.ANTHROPIC_API_KEY || !env.WHOP_API_KEY || !env.WHOP_PRODUCT_ID || !env.AI_LEDGER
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
  const account = { free: false, ledger: licenseLedger(membership.id), included };
  if (route === "credits") {
    try {
      const { state } = await ledger(env, licenseLedger(membership.id), "read");
      return reply({ ok: true, credits: creditsOf(state, included), levels: levels.map(publicLevel) }, 200);
    } catch {
      return reply({ ok: false, reason: "upstream" }, 502);
    }
  }
  if (route === "cancel") return cancel(body, account, env, note);
  if (route === "redeem") return redeem(body.code, membership, included, env, license, note, ctx);
  return analyze(body, account, levels, env, note, ctx, request.signal);
}

/// The app never got the answer to `request`: its price goes back. A free analysis comes back once.
async function cancel(body, account, env, note) {
  try {
    const { returned, state } = await ledger(env, account.ledger, "cancel", { id: body.request, ...(account.free ? { most: 1 } : {}) });
    note.returned = returned;
    return reply({ ok: true, returned, ...(account.free ? {} : { credits: creditsOf(state, account.included) }) }, 200);
  } catch {
    return reply({ ok: false, reason: "upstream" }, 502);
  }
}

/// `account` says who pays: a license with its credits, or a Mac with its free analysis, where one analysis is one.
async function analyze(body, account, levels, env, note, ctx, connection) {
  const { free, included, ledger: mine } = account;
  const level = levels.find((l) => l.id === body.level);
  const reserve = free ? 1 : level.reserve;
  note.level = level.id;
  if (free) note.free = true;
  note.digests = body.digests.length;
  if (["1", "true", "yes", "on"].includes(String(env.AI_PAUSED ?? "").trim().toLowerCase())) {
    note.paused = true;
    return reply({ ok: false, reason: "slow_down" }, 429);
  }
  const now = new Date();
  const hold = body.request;
  let held;
  try {
    const { state: today } = await ledger(env, TODAY, "read");
    if (today.day?.date === dateOf(now) && (today.cents ?? 0) >= dailyBudgetCents(env)) {
      note.budget = "used up";
      later(ctx, alertOnce(env, "budget"));
      return reply({ ok: false, reason: "slow_down" }, 429);
    }
    if (free) {
      const { state: tries } = await ledger(env, FREE_TODAY, "read");
      if (tries.day?.date === dateOf(now) && (tries.cents ?? 0) >= freeBudgetCents(env)) {
        note.budget = "free used up";
        later(ctx, alertOnce(env, "freeBudget"));
        return reply({ ok: false, reason: "slow_down" }, 429);
      }
    }
    held = await ledger(env, mine, "hold", { id: hold, credits: reserve, included, limit: free ? FREE_TRIES : dailyLimit(env), date: dateOf(now) });
  } catch {
    return reply({ ok: false, reason: "upstream" }, 502); // before Claude was asked
  }
  if (held.refused === "no_credits" && free) return reply({ ok: false, reason: "free_used" }, 402);
  if (held.refused === "no_credits") {
    return reply({ ok: false, reason: "no_credits", credits: creditsOf(held.state, included), levels: levels.map(publicLevel) }, 402);
  }
  if (held.refused === "cancelled") return reply({ ok: false, reason: "cancelled" }, 409);
  if (held.refused) return reply({ ok: false, reason: "slow_down" }, 429);
  note.reserved = reserve;

  const result = await consult(body.digests, level, env, now, note, connection);
  // The app is gone (cancelled, asleep, offline): nobody gets an answer, so nobody pays for one.
  const gone = Boolean(connection?.aborted);
  if (gone) note.gone = true;
  // An analysis that was stopped cost Anthropic money too, how much nobody says: about the usual.
  const cents = result.answers.reduce((sum, message) => sum + (costCents(message, level.model) ?? level.reserve), 0)
    + (result.stopped ? level.estimate : 0);
  if (cents > 0) later(ctx, ledger(env, TODAY, "cost", { date: dateOf(now), cents }));
  if (cents > 0 && free) later(ctx, ledger(env, FREE_TODAY, "cost", { date: dateOf(now), cents }));
  if (result.trouble) later(ctx, alertOnce(env, result.trouble));
  else if (!gone && !result.verdicts.length && result.reason !== "refused") later(ctx, countFailure(env));

  if (gone || !result.verdicts.length) {
    const refused = result.reason === "refused";
    // If this can't be stored, the hold lets go by itself in a few minutes.
    try { await ledger(env, mine, "release", { id: hold, countsAsTry: gone || refused }); } catch { note.release = "failed"; }
    return reply({ ok: false, reason: refused ? "refused" : "upstream" }, refused ? 422 : 502);
  }

  let charged, state;
  try {
    ({ charged, state } = await ledger(env, mine, "settle", { id: hold, credits: free ? 1 : chargeFor(result.answers, level), what: free ? "free" : level.id }));
  } catch {
    // The user has the answers and pays nothing: the hold lets go by itself.
    note.settle = "failed";
    [charged, state] = [0, { ...held.state, held: held.state.held - reserve }];
  }
  const answered = new Set(result.verdicts.map((v) => v.id));
  const missing = body.digests.map((d) => d.id).filter((id) => !answered.has(id));
  note.charged = charged;
  note.verdicts = result.verdicts.length;
  if (missing.length) note.missing = missing.length;
  return reply({
    ok: true, verdicts: result.verdicts, ...(free ? {} : { credits: creditsOf(state, included), charged }), model: result.model,
    ...(missing.length ? { missing } : {}),
  }, 200);
}

/// Ask Claude, and once more for what it left out. { verdicts, answers (every message, for the price), model }, and
/// when there are no verdicts `reason` ("refused" or "upstream"); `trouble` names what Daniel should hear about.
async function consult(digests, level, env, now, note, connection) {
  const client = makeClient(env);
  const deadline = Date.now() + DEADLINE_MS;
  const found = new Map();
  const answers = [];
  let trouble = null;
  let stopped = false;
  note.asked = 0;

  async function ask(list) {
    note.asked += 1;
    let message;
    try {
      message = await client.beta.messages.create(buildRequest(list, level, now),
        { signal: AbortSignal.any([AbortSignal.timeout(Math.max(1000, deadline - Date.now())), connection].filter(Boolean)) });
    } catch (error) {
      if (connection?.aborted) { stopped = true; return "failed"; }
      // Status and error class only: an API error message could quote the request.
      note.anthropicStatus = error instanceof Anthropic.APIError ? error.status ?? null : null;
      note.error = error?.constructor?.name ?? "Error";
      trouble = troubleOf(error) ?? trouble;
      return "failed";
    }
    answers.push(message);
    note.stopReason = message.stop_reason ?? null;
    note.model = message.model ?? null;
    // A decline (after the fallback model declined too, where there is one) has no answer to read, or only part.
    if (message.stop_reason === "refusal") {
      note.category = message.stop_details?.category ?? null;
      return "refused";
    }
    // Claude couldn't keep to the format: whatever text there is doesn't count. Asking again usually works.
    if (message.stop_reason === "schema_enforcement_failed") return "unusable";
    try {
      for (const v of readVerdicts(message, list.map((d) => d.id))) found.set(v.id, v);
      return "answered";
    } catch {
      return "unusable";
    }
  }

  let outcome = await ask(digests);
  const again = !connection?.aborted && deadline - Date.now() > SECOND_ASK_MS;
  if (again && outcome === "refused" && digests.length > 1) {
    const middle = Math.ceil(digests.length / 2);
    const halves = await Promise.all([ask(digests.slice(0, middle)), ask(digests.slice(middle))]);
    outcome = halves.find((h) => h !== "refused") ?? "refused";
  } else if (again && (outcome === "answered" || outcome === "unusable")) {
    const missing = digests.filter((d) => !found.has(d.id));
    if (missing.length) await ask(missing);
  }
  const verdicts = digests.filter((d) => found.has(d.id)).map((d) => found.get(d.id));
  return {
    verdicts, answers, trouble, stopped, model: answers.at(-1)?.model || level.model,
    ...(verdicts.length ? {} : { reason: outcome === "refused" ? "refused" : "upstream" }),
  };
}

// ---- Telling Daniel ----

/// What went wrong with Anthropic, when it's something only the owner can fix.
function troubleOf(error) {
  const status = error instanceof Anthropic.APIError ? error.status : null;
  if (status === 401 || status === 403) return "key";
  if (status === 402 || (status === 400 && /credit balance|billing/i.test(String(error.message)))) return "balance";
  if (status === 429) return "limit";
  return status === 400 || status === 404 ? "request" : null;
}

const ALERTS = {
  key: ["Kipple's AI is down: Anthropic refuses the key", "Anthropic doesn't accept Kipple's API key any more. Make a new one on platform.claude.com, then run `npm run connect-ai` in server/license."],
  balance: ["Kipple's AI is down: the Anthropic balance is empty", "Anthropic says there's no credit left. Add some on platform.claude.com (Billing), and look at the monthly limit there."],
  limit: ["Kipple's AI is at Anthropic's limit", "Anthropic is slowing Kipple down: too many analyses at the same time for this account. If it keeps happening, ask for a higher limit on platform.claude.com (Limits)."],
  request: ["Kipple's AI is down: Anthropic refuses the request", "Anthropic answers that the request is wrong. Most likely a model name or setting changed. Look in Cloudflare > Workers > kipple-license > Logs."],
  failing: ["Kipple's AI keeps failing", "At least 5 analyses failed in the last half hour. Look at status.claude.com first. If Claude is fine, look in Cloudflare > Workers > kipple-license > Logs."],
  freeBudget: ["Kipple's free AI analyses reached today's budget", "So many people tried the AI for free today that AI_FREE_DAILY_BUDGET is used up. Free ones rest until midnight UTC; customers with Pro aren't affected. If these are real people, raise it in server/license/wrangler.toml."],
  budget: ["Kipple's AI reached today's budget", "All analyses together cost more than AI_DAILY_BUDGET today, so the AI rests until midnight UTC. Raise it in server/license/wrangler.toml if these are real customers."],
};

/// One failure is bad luck. Several within half an hour are an outage: Daniel should know before his customers write.
const FAILURES_TO_TELL = 5;
const FAILURES_WITHIN_MS = 30 * 60_000;
async function countFailure(env) {
  const { failures } = await ledger(env, TODAY, "failed", { withinMs: FAILURES_WITHIN_MS });
  if (failures >= FAILURES_TO_TELL) await alertOnce(env, "failing");
}

async function alertOnce(env, kind) {
  const { send } = await ledger(env, TODAY, "alert", { kind, everyMs: ALERT_EVERY_MS });
  if (send) await alertFounder(env, ALERTS[kind][0], `${ALERTS[kind][1]}\n\nCustomers see "busy, try again later" and pay nothing. You get this at most once in six hours.`);
}

/// Work the user doesn't have to wait for. It never fails the request.
function later(ctx, promise) {
  const quiet = promise.catch(() => {});
  if (ctx?.waitUntil) ctx.waitUntil(quiet);
  return quiet;
}

/// A credit pack's code is the license key of a membership of WHOP_CREDITS_PRODUCT_ID. The first license to redeem it
/// owns it, and its ledger remembers the packs it got, so a retry after a failure in between adds them once. An order of
/// several packs is one code that adds them all (packs.js).
async function redeem(code, membership, included, env, license, note, ctx) {
  let pack, valid, packs = 1;
  try {
    pack = await license.findMembership(code, env, env.WHOP_CREDITS_PRODUCT_ID);
    valid = pack && license.validStatuses.has(pack.status);
    if (valid) packs = await license.packsPaid(pack.id, env);
  } catch {
    return reply({ ok: false, reason: "upstream" }, 502);
  }
  if (!pack) return reply({ ok: false, reason: "unknown_code" }, 404);
  try {
    let { state: { owner } } = await ledger(env, codeLedger(pack.id), "read");
    // A refunded pack can't be redeemed. One already claimed by this license was valid then: finish the job.
    if (!owner && (!valid || packs === 0)) return reply({ ok: false, reason: "unknown_code" }, 404);
    if (!owner) ({ state: { owner } } = await ledger(env, codeLedger(pack.id), "claim", { owner: membership.id }));
    if (owner !== membership.id) return reply({ ok: false, reason: "code_used" }, 409);
    const { added, state } = await ledger(env, licenseLedger(membership.id), "add", { pack: pack.id, packs: packs || 1, credits: packCredits(env) });
    if (added && packs === null) {
      later(ctx, alertFounder(env, `Kipple: check a credit code (${pack.id})`,
        `Someone redeemed a credit code, but Whop shows no payment for it, so it counted as one pack (${packCredits(env)} credits).\n\n` +
        `Did you give the pack away for free? Then all is well. Otherwise look at the order in Whop: if it has more packs, add the rest by hand (server/license/README.md, "npm run credits").\n\nLicense: ${membership.id}`));
    }
    note.added = added;
    return reply({ ok: true, added, credits: creditsOf(state, included) }, 200);
  } catch {
    return reply({ ok: false, reason: "upstream" }, 502);
  }
}

/// For Daniel (credits.mjs): a license's credits and their last changes, and credits given or taken back by hand.
async function support(request, env, license) {
  const given = (request.headers.get("Authorization") ?? "").replace(/^Bearer /, "");
  if (!(await sameText(given, env.AI_SUPPORT_TOKEN))) return reply({ ok: false, reason: "not_found" }, 404);
  const body = await request.json().catch(() => null);
  const key = typeof body?.key === "string" ? body.key.trim() : "";
  if (!KEY_PATTERN.test(key) || !(absent(body.add) || (Number.isSafeInteger(body.add) && Math.abs(body.add) <= 10_000))) {
    return reply({ ok: false, reason: "bad_request" }, 400);
  }
  try {
    const membership = await license.findMembership(key, env);
    if (!membership) return reply({ ok: false, reason: "unknown_key" }, 404);
    const { state } = await ledger(env, licenseLedger(membership.id), body.add ? "adjust" : "read", { credits: body.add });
    return reply({ ok: true, credits: creditsOf(state, includedPerSeat(env) * license.seatsFor(membership, env)), state }, 200);
  } catch {
    return reply({ ok: false, reason: "upstream" }, 502);
  }
}

/// Compared by hash, so the time it takes says nothing about how much of the token was right.
async function sameText(a, b) {
  const digest = async (text) => new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)));
  const [x, y] = await Promise.all([digest(a), digest(b)]);
  return x.reduce((diff, byte, i) => diff | (byte ^ y[i]), 0) === 0;
}

function reply(body, status) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}
