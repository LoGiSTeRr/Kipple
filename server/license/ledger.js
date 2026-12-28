// AI credits, one Durable Object per license ("license:<membership id>"), plus one per credit pack
// ("code:<membership id>", which license redeemed it) and one for everyone ("today": what the AI cost today, and
// which alerts Daniel already got). A Mac without Pro that tried AI analysis for free has "free:<scrambled ID>", where
// one credit is one analysis, and "free today" is what those cost all together. A Durable Object handles one request at a time, so two Macs on a family key
// can't spend the same credits, and one code can't be redeemed twice.
//
// An analysis first holds its level's `reserve`. When Claude has answered, the hold becomes what the answer really
// cost; when anything goes wrong, the hold is let go. A hold nobody comes back for (the app was closed, the
// connection dropped, a server was replaced) lets go by itself after HOLD_MS. So an analysis without an answer
// never costs credits, whatever happened to it. When the answer was lost on its way (the Mac fell asleep, the Wi-Fi
// changed), the app says so later, and gets the price back: at most MAX_RETURNS times in the last HISTORY changes, so
// it's no way to analyze for free.
//
// What a license's object stores: credits spent and bought, the packs redeemed, holds, today's count, the last few
// cancelled requests, and the last HISTORY changes (when, what, how many) for support. Never folders, answers, names
// or keys.

export const HOLD_MS = 5 * 60_000; // longer than the longest analysis (ai.js › DEADLINE_MS)
export const HISTORY = 20;
export const MAX_RETURNS = 3;
const CANCELLED = 5;
const FAILURES = 20;

const count = (v) => (Number.isSafeInteger(v) && v > 0 ? v : 0);

/// Missing or unreadable parts read as nothing.
function tidy(raw, now) {
  const s = raw && typeof raw === "object" ? raw : {};
  const list = (v) => (Array.isArray(v) ? v : []);
  return {
    spent: count(s.spent), purchased: count(s.purchased),
    codes: list(s.codes).filter((c) => typeof c === "string"),
    holds: list(s.holds).filter((h) => h && typeof h.id === "string" && count(h.credits) && now - h.at < HOLD_MS && h.at <= now + HOLD_MS),
    day: s.day && typeof s.day.date === "string" ? { date: s.day.date, count: count(s.day.count) } : null,
    history: list(s.history).slice(-HISTORY),
    cancelled: list(s.cancelled).slice(-CANCELLED),
    ...(typeof s.owner === "string" ? { owner: s.owner } : {}),
    ...(typeof s.cents === "number" ? { cents: s.cents } : {}),
    ...(s.alerts && typeof s.alerts === "object" ? { alerts: s.alerts } : {}),
    ...(Array.isArray(s.failures) ? { failures: s.failures.filter((at) => typeof at === "number").slice(-FAILURES) } : {}),
  };
}

const heldBy = (s) => s.holds.reduce((n, h) => n + h.credits, 0);
const note = (s, now, what, credits, id) => {
  s.history = [...s.history, { at: new Date(now).toISOString(), what, credits, ...(id ? { id } : {}) }].slice(-HISTORY);
};

/// Each operation changes `s` and returns its answer; `false` as the second value means nothing changed.
const OPERATIONS = {
  read: () => [{}, false],

  hold(s, { id, credits, included, limit, date }, now) {
    // Cancelled before it got here, or the same request twice.
    if ([...s.cancelled, ...[...s.holds, ...s.history].map((h) => h.id)].includes(id)) return [{ refused: "cancelled" }, false];
    if (included + s.purchased - s.spent - heldBy(s) < credits) return [{ refused: "no_credits" }, false];
    const used = s.day?.date === date ? s.day.count : 0;
    if (used >= limit) return [{ refused: "slow_down" }, false];
    s.day = { date, count: used + 1 };
    s.holds.push({ id, credits, at: now });
    return [{}, true];
  },

  /// The answer is in: the hold becomes its price. Without a hold (settled before, or cancelled) nothing is charged.
  settle(s, { id, credits, what }, now) {
    if (!s.holds.some((h) => h.id === id)) return [{ charged: 0 }, false];
    s.holds = s.holds.filter((h) => h.id !== id);
    s.spent += count(credits);
    note(s, now, what || "analysis", -count(credits), id);
    return [{ charged: count(credits) }, true];
  },

  /// No answer: the hold is let go. Without `countsAsTry` the day's try comes back too (it was our trouble, not a refusal).
  release(s, { id, countsAsTry }) {
    const held = s.holds.some((h) => h.id === id);
    s.holds = s.holds.filter((h) => h.id !== id);
    if (held && !countsAsTry && s.day?.count) s.day = { ...s.day, count: s.day.count - 1 };
    return [{}, held];
  },

  /// The app never got this answer: lets its hold go, or gives its price back when it was already paid.
  cancel(s, { id, most = MAX_RETURNS }, now) {
    if (s.cancelled.includes(id)) return [{ returned: 0 }, false];
    s.cancelled = [...s.cancelled, id].slice(-CANCELLED);
    s.holds = s.holds.filter((h) => h.id !== id);
    const paid = s.history.find((h) => h.id === id && h.credits < 0);
    if (!paid || s.history.filter((h) => h.what === "returned").length >= Math.min(most, MAX_RETURNS)) return [{ returned: 0 }, true];
    s.spent = Math.max(0, s.spent + paid.credits);
    note(s, now, "returned", -paid.credits);
    return [{ returned: -paid.credits }, true];
  },

  /// The credits of the packs behind one code (`packs`, 1 unless said), each pack once: the first is remembered as
  /// "mem_x", the others as "mem_x#2", "mem_x#3"...
  add(s, { pack, packs = 1, credits }, now) {
    const fresh = Array.from({ length: count(packs) }, (_, i) => (i ? `${pack}#${i + 1}` : pack)).filter((c) => !s.codes.includes(c));
    if (!fresh.length) return [{ added: 0 }, false];
    s.codes.push(...fresh);
    const added = fresh.length * count(credits);
    s.purchased += added;
    note(s, now, "pack", added);
    return [{ added }, true];
  },

  /// Credits given (or taken back) by hand, for support.
  adjust(s, { credits }, now) {
    if (!Number.isSafeInteger(credits)) return [{}, false];
    s.purchased = Math.max(0, s.purchased + credits);
    note(s, now, "support", credits);
    return [{}, true];
  },

  /// The first license to ask owns the code.
  claim(s, { owner }) {
    if (s.owner) return [{}, false];
    s.owner = owner;
    return [{}, true];
  },

  /// What the AI cost today, all licenses together.
  cost(s, { date, cents }) {
    s.cents = (s.day?.date === date ? s.cents ?? 0 : 0) + Math.max(0, cents);
    s.day = { date, count: (s.day?.date === date ? s.day.count : 0) + 1 };
    return [{}, true];
  },

  /// An analysis that failed for no reason Daniel could fix. Says how many did in the last `withinMs`.
  failed(s, { withinMs }, now) {
    s.failures = [...(s.failures ?? []).filter((at) => now - at < withinMs), now].slice(-FAILURES);
    return [{ failures: s.failures.length }, true];
  },

  /// Whether to send this alert now: at most one of a kind every `everyMs`.
  alert(s, { kind, everyMs }, now) {
    const last = s.alerts?.[kind];
    if (typeof last === "number" && now - last < everyMs) return [{ send: false }, false];
    s.alerts = { ...s.alerts, [kind]: now };
    return [{ send: true }, true];
  },
};

export class AILedger {
  constructor(state) {
    this.storage = state.storage;
    this.last = Promise.resolve();
  }

  /// One operation at a time, in the order they came.
  fetch(request) {
    const answer = this.last.then(() => this.run(request));
    this.last = answer.catch(() => {});
    return answer;
  }

  async run(request) {
    const { op, ...args } = await request.json();
    if (!Object.hasOwn(OPERATIONS, op)) return new Response("{}", { status: 400 });
    const now = Date.now();
    const state = tidy(await this.storage.get("state"), now);
    const [answer, changed] = OPERATIONS[op](state, args, now);
    if (changed) await this.storage.put("state", state);
    return Response.json({ ...answer, state: { ...state, held: heldBy(state) } });
  }
}

/// One operation on one object. Throws when the object can't be reached or can't store it.
export async function ledger(env, name, op, args = {}) {
  const object = env.AI_LEDGER.get(env.AI_LEDGER.idFromName(name));
  const res = await object.fetch("https://ledger/", { method: "POST", body: JSON.stringify({ op, ...args }) });
  if (!res.ok) throw new Error(`ledger ${res.status}`);
  return res.json();
}

export const licenseLedger = (membershipId) => `license:${membershipId}`;
export const codeLedger = (packId) => `code:${packId}`;
export const freeLedger = (machine) => `free:${machine}`;
export const TODAY = "today";
export const FREE_TODAY = "free today";
