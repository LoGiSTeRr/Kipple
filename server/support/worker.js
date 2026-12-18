// Kipple "Talk to Daniel": a small Cloudflare Worker between the app's Support tab and the founder's inbox.
//
// The app (no account, nothing to fill in but the message):
//   GET  /v1/threads/:id            -> { ok, messages: [{ id, from: "you" | "daniel", text, at }], email }
//   POST /v1/threads/:id/messages   { text, email?, info? } -> same, with the new message
// `:id` is 32 random hex characters the app makes once and keeps: knowing it is what lets you read a conversation.
//
// The founder: every message arrives by email (Reply-To: reply+<id>@MAIL_DOMAIN). Replying from any mail app sends
// the answer here (Email Routing → this Worker's email handler): it shows in the app's Support tab, and a copy goes
// to the person's own inbox when they left an email. If they answer that email, it joins the same conversation.
// Any other mail sent to the domain (hello@…) is forwarded to the founder unchanged.
//
// Settings (wrangler.toml): FOUNDER_EMAIL (verified in Email Routing), FOUNDER_NAME, MAIL_DOMAIN, the THREADS KV
// namespace. Secret: RESEND_API_KEY (sends the emails). Without it, nothing is emailed; the app still works.

const ID = /^[a-f0-9]{32}$/;
const MAX_TEXT = 5000;
const MAX_MESSAGES = 400;
const WINDOW_MS = 60_000;
const MAX_PER_WINDOW = 30;
const recent = new Map();

function limited(request, now = Date.now()) {
  const ip = request.headers.get("CF-Connecting-IP");
  if (!ip) return false;
  const hits = (recent.get(ip) || []).filter((t) => now - t < WINDOW_MS);
  hits.push(now);
  recent.set(ip, hits);
  if (recent.size > 10_000) recent.clear();
  return hits.length > MAX_PER_WINDOW;
}

function reply(body, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json; charset=utf-8" } });
}

const founderName = (env) => env.FOUNDER_NAME || "Daniel";
const domain = (env) => env.MAIL_DOMAIN || "kippleclean.app";
const KEEP_SECONDS = 365 * 86_400; // a conversation is deleted a year after its last message

/// The address replies go to. With REPLY_SECRET set, it carries a tag saying who it was sent to (the founder's
/// copy and the user's copy differ), so a forged sender can't post as Daniel: only his inbox ever sees his tag.
export async function replyAddress(id, env, role) {
  if (!env.REPLY_SECRET || !role) return `reply+${id}@${domain(env)}`;
  return `reply+${id}-${await tagFor(env, id, role)}@${domain(env)}`;
}

async function tagFor(env, id, role) {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(env.REPLY_SECRET), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`${id}:${role}`)));
  return [...mac.slice(0, 8)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function log(message, fields = {}) {
  console.log(JSON.stringify({ message, ...fields }));
}

export function validEmail(s) {
  return typeof s === "string" && s.length <= 200 && /^[^\s@<>(),;:"]+@[^\s@<>(),;:"]+\.[^\s@<>(),;:"]{2,}$/.test(s);
}

/// What the app sends about the Mac (shown to the founder, never to anyone else): short strings only.
function cleanInfo(info) {
  if (!info || typeof info !== "object") return null;
  const out = {};
  for (const [k, v] of Object.entries(info).slice(0, 12)) {
    if (typeof v === "string" || typeof v === "number" || typeof v === "boolean") out[String(k).slice(0, 40)] = String(v).slice(0, 200);
  }
  return Object.keys(out).length ? out : null;
}

async function load(env, id) {
  return (await env.THREADS.get(id, "json")) || { id, messages: [], email: null, created: Date.now() };
}

async function save(env, thread) {
  thread.messages = thread.messages.slice(-MAX_MESSAGES);
  thread.updated = Date.now();
  await env.THREADS.put(thread.id, JSON.stringify(thread), { expirationTtl: KEEP_SECONDS });
}

function view(thread) {
  return { ok: true, email: thread.email || null, messages: thread.messages.map(({ id, from, text, at }) => ({ id, from, text, at })) };
}

function append(thread, from, text) {
  const message = { id: crypto.randomUUID(), from, text, at: new Date().toISOString() };
  thread.messages.push(message);
  return message;
}

// ---- email out (Resend's HTTP API)

export async function sendMail(env, { to, fromName, replyTo, subject, text }, fetcher = fetch) {
  if (!env.RESEND_API_KEY || !to) return false;
  const res = await fetcher("https://api.resend.com/emails", {
    method: "POST",
    headers: { authorization: `Bearer ${env.RESEND_API_KEY}`, "content-type": "application/json" },
    body: JSON.stringify({ from: `${fromName} <hello@${domain(env)}>`, to: [to], reply_to: replyTo, subject, text }),
  });
  return res.ok;
}

async function founderEmailFor(thread, message, info, env) {
  const who = thread.email || "someone using Kipple";
  const earlier = thread.messages.slice(-6, -1)
    .map((m) => `${m.from === "daniel" ? founderName(env) : "They"}: ${m.text}`).join("\n\n");
  const details = info ? Object.entries(info).map(([k, v]) => `${k}: ${v}`).join("\n") : "";
  return {
    to: env.FOUNDER_EMAIL,
    fromName: "Kipple",
    replyTo: await replyAddress(thread.id, env, "daniel"),
    subject: `Kipple · ${who}: ${message.text.replace(/\s+/g, " ").slice(0, 60)}`,
    text: [
      message.text,
      "",
      "— Reply to this email: your answer appears in their Kipple" + (thread.email ? " and in their inbox." : "."),
      details && `\n${details}`,
      earlier && `\nEarlier in this conversation:\n\n${earlier}`,
    ].filter(Boolean).join("\n"),
  };
}

async function userEmailFor(thread, message, env) {
  return {
    to: thread.email,
    fromName: `${founderName(env)} from Kipple`,
    replyTo: await replyAddress(thread.id, env, "you"),
    subject: `${founderName(env)} replied to your message`,
    text: `${message.text}\n\n— ${founderName(env)}\n\nYou can reply to this email, or in Kipple › Talk to ${founderName(env)}.`,
  };
}

// ---- email in: a minimal MIME reader (the text/plain part of a reply) and quote stripping

function splitHead(raw) {
  const at = raw.search(/\r?\n\r?\n/);
  const head = at < 0 ? raw : raw.slice(0, at);
  const body = at < 0 ? "" : raw.slice(at).replace(/^\r?\n\r?\n/, "");
  const headers = {};
  for (const line of head.replace(/\r?\n[ \t]+/g, " ").split(/\r?\n/)) {
    const i = line.indexOf(":");
    if (i > 0) headers[line.slice(0, i).trim().toLowerCase()] = line.slice(i + 1).trim();
  }
  return { headers, body };
}

function bytesToText(bytes, charset) {
  try {
    return new TextDecoder(charset || "utf-8").decode(bytes);
  } catch {
    return new TextDecoder("utf-8").decode(bytes);
  }
}

function decodeBody(body, encoding, charset) {
  const enc = (encoding || "").toLowerCase();
  if (enc === "base64") {
    const bin = atob(body.replace(/\s+/g, ""));
    return bytesToText(Uint8Array.from(bin, (c) => c.charCodeAt(0)), charset);
  }
  if (enc === "quoted-printable") {
    const soft = body.replace(/=\r?\n/g, "");
    const bytes = [];
    for (let i = 0; i < soft.length; i++) {
      if (soft[i] === "=" && /^[0-9A-Fa-f]{2}$/.test(soft.slice(i + 1, i + 3))) {
        bytes.push(parseInt(soft.slice(i + 1, i + 3), 16));
        i += 2;
      } else {
        const code = soft.charCodeAt(i);
        if (code < 128) bytes.push(code);
        else bytes.push(...new TextEncoder().encode(soft[i]));
      }
    }
    return bytesToText(Uint8Array.from(bytes), charset);
  }
  return body;
}

/// The readable text of an email: its text/plain part (or its HTML, stripped of tags).
export function textOfEmail(raw) {
  const { headers, body } = splitHead(raw);
  const type = headers["content-type"] || "text/plain";
  const charset = /charset="?([^";\s]+)"?/i.exec(type)?.[1];
  if (/^multipart\//i.test(type)) {
    const boundary = /boundary="?([^";]+)"?/i.exec(type)?.[1];
    if (!boundary) return "";
    const parts = body.split(`--${boundary}`).slice(1).filter((p) => !p.startsWith("--"));
    const texts = parts.map((p) => ({ type: splitHead(p.replace(/^\r?\n/, "")).headers["content-type"] || "text/plain", part: p.replace(/^\r?\n/, "") }));
    const plain = texts.find((t) => /^text\/plain/i.test(t.type)) || texts.find((t) => /^multipart\//i.test(t.type)) || texts.find((t) => /^text\/html/i.test(t.type));
    return plain ? textOfEmail(plain.part) : "";
  }
  const text = decodeBody(body, headers["content-transfer-encoding"], charset);
  return /^text\/html/i.test(type)
    ? text.replace(/<br\s*\/?>/gi, "\n").replace(/<\/p>/gi, "\n\n").replace(/<[^>]+>/g, "").replace(/&nbsp;/g, " ")
        .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&#39;/g, "'").replace(/&quot;/g, '"')
        .replace(/[ \t]+\n/g, "\n").replace(/\n{3,}/g, "\n\n").trim()
    : text;
}

/// Just what was written now: no quoted earlier message, no "On … wrote:", no signature.
export function stripQuoted(text) {
  let t = text.replace(/\r\n/g, "\n");
  const cuts = [
    /\n[^\n]*\bOn\b[^\n]*(\n[^\n]*)?\bwrote:[ \t]*(\n|$)/, // Gmail / Apple Mail, sometimes over two lines
    /\n-{2,}\s*Original Message\s*-{2,}/i,
    /\nFrom: [^\n]+\n(Sent|Date): /,
    /\n>[^\n]*/,
    /\n-- \n/,                                             // signature
  ];
  for (const re of cuts) {
    const m = re.exec("\n" + t);
    if (m) t = ("\n" + t).slice(0, m.index).replace(/^\n/, "");
  }
  return t.trim();
}

export default {
  async fetch(request, env) {
    if (limited(request)) return reply({ ok: false, reason: "slow_down" }, 429);
    const url = new URL(request.url);
    const m = /^\/v1\/threads\/([a-f0-9]{32})(\/messages)?$/.exec(url.pathname);
    if (!m) return reply({ ok: false, reason: "not_found" }, 404);
    const id = m[1];
    if (!env.THREADS) return reply({ ok: false, reason: "not_configured" }, 503);

    if (request.method === "GET" && !m[2]) {
      return reply(view(await load(env, id)));
    }
    if (request.method !== "POST" || !m[2]) return reply({ ok: false, reason: "method" }, 405);

    let body;
    try {
      body = await request.json();
    } catch {
      return reply({ ok: false, reason: "bad_request" }, 400);
    }
    const text = typeof body?.text === "string" ? body.text.trim() : "";
    if (!text || text.length > MAX_TEXT) return reply({ ok: false, reason: "bad_request" }, 400);
    const email = typeof body?.email === "string" ? body.email.trim().toLowerCase() : "";
    if (email && !validEmail(email)) return reply({ ok: false, reason: "bad_email" }, 400);

    const thread = await load(env, id);
    if (thread.messages.length >= MAX_MESSAGES) return reply({ ok: false, reason: "full" }, 429);
    if (email) thread.email = email;
    const message = append(thread, "you", text);
    await save(env, thread);
    // The founder hears about it right away; a failed email never loses the message (it's saved already).
    try {
      if (!(await sendMail(env, await founderEmailFor(thread, message, cleanInfo(body.info), env)))) log("founder email not sent", { thread: id });
    } catch {}
    return reply(view(thread));
  },

  /// Email Routing sends every address of the domain here.
  async email(message, env) {
    const to = String(message.to || "").toLowerCase();
    const match = /^reply\+([a-f0-9]{32})(?:-([a-f0-9]{16}))?@/.exec(to);
    const id = match?.[1];
    if (!id) {
      // hello@ and anything else: straight to the founder.
      if (env.FOUNDER_EMAIL) await message.forward(env.FOUNDER_EMAIL);
      return;
    }
    const thread = await env.THREADS.get(id, "json");
    if (!thread) return message.setReject("Unknown conversation");
    const from = String(message.from || "").toLowerCase();
    const founder = String(env.FOUNDER_EMAIL || "").toLowerCase();
    let role = null;
    if (env.REPLY_SECRET) {
      // Who the address was sent to decides who is speaking; the sender must match that person too.
      const tag = match[2] ?? "";
      if (tag && tag === (await tagFor(env, id, "daniel")) && from === founder) role = "daniel";
      else if (tag && tag === (await tagFor(env, id, "you"))) {
        if (thread.email && from === thread.email) role = "you";
        else if (env.FOUNDER_EMAIL) {
          // The user replied from another address (an alias, a forward): don't lose it, hand it to Daniel.
          log("reply from another address, forwarded", { thread: id });
          return message.forward(env.FOUNDER_EMAIL);
        }
      }
    } else {
      role = from && from === founder ? "daniel" : thread.email && from === thread.email ? "you" : null;
    }
    if (!role) {
      log("reply refused", { thread: id, tagged: Boolean(match[2]) });
      return message.setReject("This address only takes replies from the conversation");
    }

    const raw = await new Response(message.raw).text();
    const text = stripQuoted(textOfEmail(raw)).slice(0, MAX_TEXT);
    if (!text) return;
    const added = append(thread, role, text);
    await save(env, thread);
    try {
      const sent = role === "daniel"
        ? await sendMail(env, await userEmailFor(thread, added, env))
        : await sendMail(env, await founderEmailFor(thread, added, null, env));
      if (!sent && (role === "you" || thread.email)) log("reply email not sent", { thread: id, role });
    } catch {}
  },
};
