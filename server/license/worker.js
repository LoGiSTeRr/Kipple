// Kipple license server: a tiny Cloudflare Worker between the app and Whop.
//
// Whop's rule: check keys from your own server, never from the software you ship, because the
// account API key can read and change every membership. So the key lives here as a secret
// (WHOP_API_KEY) and the app only ever talks to this Worker.
//
// POST /v1/activate   { key, machine }  -> { ok, status, expiresAt } or { ok: false, reason }
// POST /v1/deactivate { key, machine }  -> { ok }
// POST /v1/whop-webhook                  Whop, after a purchase: emails the buyer their key (keymail.js)
// POST /v1/ai/credits, /v1/ai/analyze, /v1/ai/redeem
//                                        AI analysis of folders Kipple doesn't recognise, paid with AI credits (ai.js,
//                                        ledger.js)
// POST /v1/ai/free                       the one analysis every Mac may try without Pro (no key)
//
// `machine` is a SHA-256 hash of the Mac's hardware UUID (the app hashes it; the UUID itself never
// leaves the Mac). A key is bound to the first Mac that activates it (the first three on the family plan),
// through the membership's metadata, and each Mac can free its own seat again (Deactivate).
//
// Only memberships of Kipple's own product count (WHOP_PRODUCT_ID, "prod_..."): the API key sees every
// membership in the Whop business, so a key for anything else sold there must not unlock Kipple.

import { handleWebhook } from "./keymail.js";
import { handleAI } from "./ai.js";
import { packsPaid } from "./packs.js";

export { AILedger } from "./ledger.js"; // the Durable Object that holds the AI credits (wrangler.toml)
export { inside } from "./inside.js"; // for the admin dashboard only (server/admin), not reachable from outside

const VALID_STATUSES = new Set(["active", "trialing", "completed"]);
const MACHINE_FIELD = "kipple_machine";
const DEFAULT_BASE = "https://api.whop.com/api/v1";
const DEFAULT_VERSION = "2026-12-13"; // Whop's current API version when this was written; pins the response shape

// Best-effort rate limit per client address (per Worker instance): plenty for real use (a Mac checks about once
// a week), and it stops a script from burning through Whop's API quota by guessing keys.
const WINDOW_MS = 60_000;
const MAX_PER_WINDOW = 20;
const recent = new Map();

function limited(request, now = Date.now()) {
  const ip = request.headers.get("CF-Connecting-IP");
  if (!ip) return false; // always set on Cloudflare; missing only in local runs
  const hits = (recent.get(ip) || []).filter((t) => now - t < WINDOW_MS);
  hits.push(now);
  recent.set(ip, hits);
  if (recent.size > 10_000) recent.clear(); // never grows without bound
  return hits.length > MAX_PER_WINDOW;
}

export default {
  async fetch(request, env, ctx) {
    if (request.method !== "POST") return reply({ ok: false, reason: "method" }, 405);
    const url = new URL(request.url);
    // Whop's webhook is signed, and Whop may send bursts: it skips the per-address limit.
    if (url.pathname === "/v1/whop-webhook") return handleWebhook(request, env, ctx, (path, init) => whop(env, path, init));
    if (limited(request)) return reply({ ok: false, reason: "slow_down" }, 429);
    if (url.pathname.startsWith("/v1/ai/")) {
      return handleAI(url.pathname, request, env, {
        findMembership, machinesOf, seatsFor, validStatuses: VALID_STATUSES,
        packsPaid: (id, e) => packsPaid(id, e, (path) => whop(e, path)),
      }, ctx);
    }
    if (url.pathname !== "/v1/activate" && url.pathname !== "/v1/deactivate") {
      return reply({ ok: false, reason: "not_found" }, 404);
    }

    let body;
    try {
      body = await request.json();
    } catch {
      return reply({ ok: false, reason: "bad_request" }, 400);
    }
    const key = typeof body?.key === "string" ? body.key.trim() : "";
    const machine = typeof body?.machine === "string" ? body.machine.trim().toLowerCase() : "";
    if (!/^[A-Za-z0-9_-]{6,128}$/.test(key) || !/^[a-f0-9]{64}$/.test(machine)) {
      return reply({ ok: false, reason: "bad_request" }, 400);
    }
    if (!env.WHOP_API_KEY || !env.WHOP_PRODUCT_ID) return reply({ ok: false, reason: "not_configured" }, 503);

    try {
      return url.pathname === "/v1/activate"
        ? await activate(key, machine, env)
        : await deactivate(key, machine, env);
    } catch {
      return reply({ ok: false, reason: "upstream" }, 502);
    }
  },
};

/// The Macs a key is on: one hash, or several separated by commas (family plan).
function machinesOf(membership) {
  return String(membership.metadata?.[MACHINE_FIELD] ?? "").split(",").filter(Boolean);
}

/// How many Macs this purchase covers: the family plan(s) in FAMILY_PLAN_IDS cover FAMILY_SEATS (3),
/// everything else one.
function seatsFor(membership, env) {
  const family = String(env.FAMILY_PLAN_IDS ?? "").split(",").map((s) => s.trim()).filter(Boolean);
  const plan = membership.variant_id ?? membership.plan?.id ?? membership.plan_id ?? null;
  return plan && family.includes(plan) ? Number(env.FAMILY_SEATS ?? 3) : 1;
}

function bind(membership, machines, env) {
  // An empty metadata object clears it (Kipple stores nothing else there).
  const metadata = machines.length ? { [MACHINE_FIELD]: machines.join(",") } : {};
  return whop(env, `/memberships/${encodeURIComponent(membership.id)}`, { method: "PATCH", body: JSON.stringify({ metadata }) });
}

/// Check the key with Whop, and bind it to this Mac if there's a free seat (one Mac, or three on a family plan).
async function activate(key, machine, env) {
  const membership = await findMembership(key, env);
  if (!membership) return reply({ ok: false, reason: "unknown_key" }, 404);
  if (!VALID_STATUSES.has(membership.status)) {
    return reply({ ok: false, reason: "inactive", status: membership.status ?? null }, 403);
  }
  const bound = machinesOf(membership);
  const seats = seatsFor(membership, env);
  if (!bound.includes(machine)) {
    if (bound.length >= seats) {
      return reply({ ok: false, reason: "other_mac", ...(seats > 1 ? { seats } : {}) }, 409);
    }
    const res = await bind(membership, [...bound, machine], env);
    if (!res.ok) throw new Error(`whop ${res.status}`);
  }
  return reply({ ok: true, status: membership.status, expiresAt: membership.expires_at ?? null, ...(seats > 1 ? { seats } : {}) }, 200);
}

/// Free this Mac's seat, and only this Mac's.
async function deactivate(key, machine, env) {
  const membership = await findMembership(key, env);
  if (membership) {
    const bound = machinesOf(membership);
    if (bound.includes(machine)) {
      const res = await bind(membership, bound.filter((m) => m !== machine), env);
      if (!res.ok) throw new Error(`whop ${res.status}`);
    }
  }
  return reply({ ok: true }, 200);
}

/// Whop accepts a license key in place of a membership ID. An unknown key is a 404, and so is a key
/// for another product in the same Whop business (it says nothing about what else is sold there).
/// `product` is Kipple Pro unless asked otherwise (AI analysis looks up credit packs, WHOP_CREDITS_PRODUCT_ID).
async function findMembership(key, env, product = env.WHOP_PRODUCT_ID) {
  const res = await whop(env, `/memberships/${encodeURIComponent(key)}`);
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`whop ${res.status}`);
  const membership = await res.json();
  const found = membership?.product?.id ?? membership?.product_id ?? null;
  // No product at all means Whop's answer changed shape, not that the key is bad: never tell the app "unknown key".
  if (!found) throw new Error("whop answer without a product");
  return product && found === product ? membership : null;
}

/// Whop hanging must not keep the app waiting: after a few seconds the call fails, and the app says to try again.
const WHOP_TIMEOUT_MS = 8_000;

export function whop(env, path, init = {}) {
  return fetch((env.WHOP_API_BASE || DEFAULT_BASE) + path, {
    signal: AbortSignal.timeout(WHOP_TIMEOUT_MS),
    ...init,
    headers: {
      Authorization: `Bearer ${env.WHOP_API_KEY}`,
      "Api-Version-Date": env.WHOP_API_VERSION || DEFAULT_VERSION,
      Accept: "application/json",
      "Content-Type": "application/json",
    },
  });
}

function reply(body, status) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}
