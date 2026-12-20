// Kipple "Talk to Daniel": a small Cloudflare Worker between the app's Support tab and the founder's inbox.
//
// The app (no account, nothing to fill in but the message):
//   GET    /v1/threads/:id            -> { ok, messages: [{ id, from: "you" | "daniel", text, at }], email }
//   POST   /v1/threads/:id/messages   { text, email?, info? } -> same, with the new message
//   DELETE /v1/threads/:id            -> { ok } (the conversation is gone; the founder's mailbox keeps its copies)
// `:id` is 32 random hex characters the app makes once and keeps: knowing it is what lets you read a conversation.
//
// `email` in a POST: missing means "unchanged"; a valid address sets it; "" (or null) removes it, and from then on
// replies are no longer copied to that address.
//
// When a POST is refused, the body is { ok: false, reason } and the app shows a message for that reason:
//   400 too_long    the text is over MAX_TEXT (5,000) characters, counted as Unicode code points; `max` says the limit
//   400 bad_email   the email isn't an address this server accepts
//   400 bad_request the body isn't JSON, or the text is empty
//   429 slow_down   too many requests from this address; `retryAfter` (seconds) says when to try again
//   429 full        the conversation has MAX_MESSAGES messages
//   404 not_found, 405 method, 503 not_configured
//
// The founder: every message arrives by email (Reply-To: reply+<id>@MAIL_DOMAIN). Replying from any mail app sends
// the answer here (Email Routing → this Worker's email handler): it shows in the app's Support tab, and a copy goes
// to the person's own inbox when they left an email. If they answer that email, it joins the same conversation.
// Any other mail sent to the domain (hello@…) is forwarded to the founder unchanged. A reply with nothing left to post
// once the quoted email is taken out is never dropped silently: the founder gets a note with what arrived.
//
// If the email telling the founder about a message fails, the message is kept (it's saved before the email goes
// out), marked `notified: false`, and listed under the KV key `unnotified:<id>`. The cron handler retries those every
// 10 minutes (hourly after the first hour), and once a day emails the founder a digest of every conversation whose
// last message is theirs and has waited more than a day (for up to a week).
//
// Settings (wrangler.toml): FOUNDER_EMAIL (verified in Email Routing), FOUNDER_NAME, MAIL_DOMAIN, the THREADS KV
// namespace, the cron triggers. Secrets: RESEND_API_KEY (sends the emails; without it nothing is emailed and the app
// still works) and REPLY_SECRET (tags reply addresses so a forged From: can't post as the founder).
// Logs never hold message text or email addresses.

const ID = /^[a-f0-9]{32}$/;
const MAX_TEXT = 5000;
const MAX_MESSAGES = 400;
const WINDOW_MS = 60_000;
const MAX_PER_WINDOW = 30;
const HOUR_MS = 3_600_000;
const DAY_MS = 24 * HOUR_MS;
const PENDING = "unnotified:"; // KV prefix: conversations with a message the founder hasn't been emailed about
const DIGEST_CRON = "0 7 * * *"; // must match the daily entry in wrangler.toml [triggers] crons
const DIGEST_AFTER_MS = DAY_MS; // a conversation waiting this long goes in the daily digest…
const DIGEST_UNTIL_MS = 7 * DAY_MS; // …until its last message is this old (a closing "Thanks!" shouldn't nag forever)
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

function reply(body, status = 200, headers = {}) {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json; charset=utf-8", ...headers } });
}

const founderName = (env) => env.FOUNDER_NAME || "Daniel";
const domain = (env) => env.MAIL_DOMAIN || "kippleclean.app";
const mailConfigured = (env) => Boolean(env.RESEND_API_KEY && env.FOUNDER_EMAIL);
const KEEP_SECONDS = 365 * 86_400; // a conversation is deleted a year after its last message
const PENDING_SECONDS = 30 * 86_400; // a notification that still fails after a month is given up (and logged daily)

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

/// An error, for the logs: its kind only (a message could quote an address).
const errorName = (e) => String(e?.name || "Error").slice(0, 40);

export function validEmail(s) {
  return typeof s === "string" && s.length <= 200 && /^[^\s@<>(),;:"]+@[^\s@<>(),;:"]+\.[^\s@<>(),;:"]{2,}$/.test(s);
}

/// Length as people (and Swift's `unicodeScalars.count`) count it, not UTF-16 units: an emoji is one, not two.
const textLength = (s) => [...s].length;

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

/// Who spoke last and when, kept as KV metadata so the daily digest can list conversations without reading each.
function summary(thread) {
  const last = thread.messages.at(-1);
  return last ? { last: last.from, at: Date.parse(last.at) || thread.updated || 0 } : null;
}

async function save(env, thread) {
  thread.messages = thread.messages.slice(-MAX_MESSAGES);
  thread.updated = Date.now();
  const options = { expirationTtl: KEEP_SECONDS };
  const meta = summary(thread);
  if (meta) options.metadata = meta;
  await env.THREADS.put(thread.id, JSON.stringify(thread), options);
}

function view(thread) {
  return { ok: true, email: thread.email || null, messages: thread.messages.map(({ id, from, text, at }) => ({ id, from, text, at })) };
}

function append(thread, from, text) {
  const message = { id: crypto.randomUUID(), from, text, at: new Date().toISOString() };
  thread.messages.push(message);
  return message;
}

async function* listKeys(env, prefix) {
  if (typeof env.THREADS?.list !== "function") return;
  let cursor;
  do {
    const page = await env.THREADS.list(prefix ? { prefix, cursor } : { cursor });
    yield* page.keys;
    cursor = page.list_complete ? null : page.cursor;
  } while (cursor);
}

// ---- email out (Resend's HTTP API)

export async function sendMail(env, { to, fromName, replyTo, subject, text, headers }, fetcher = fetch) {
  if (!env.RESEND_API_KEY || !to) return false;
  const res = await fetcher("https://api.resend.com/emails", {
    method: "POST",
    headers: { authorization: `Bearer ${env.RESEND_API_KEY}`, "content-type": "application/json" },
    body: JSON.stringify({ from: `${fromName} <hello@${domain(env)}>`, to: [to], reply_to: replyTo, subject, text, headers }),
  });
  if (!res.ok) log("email refused by Resend", { status: res.status });
  return res.ok;
}

/// The same made-up parent for every email of a conversation, so mail apps file them as one thread.
function threadHeaders(id, env) {
  const parent = `<thread-${id}@${domain(env)}>`;
  return { "In-Reply-To": parent, References: parent };
}

const opening = (text) => text.replace(/\s+/g, " ").trim().slice(0, 60);
const quote = (text) => text.split("\n").map((l) => `> ${l}`).join("\n");

function ago(ms) {
  const hours = Math.max(0, Math.round(ms / HOUR_MS));
  if (hours < 1) return "just now";
  if (hours < 48) return `${hours} hour${hours === 1 ? "" : "s"} ago`;
  return `${Math.round(hours / 24)} days ago`;
}

function attachmentNote(message, env) {
  const n = message.attachments;
  if (!n) return "";
  const what = `${n} attachment${n === 1 ? "" : "s"}`;
  return message.forwarded
    ? `\n\n(Their email had ${what}. They aren't kept in the conversation, so the original email was forwarded to you separately.)`
    : `\n\n(The email had ${what}; they weren't kept — ask them to send them to hello@${domain(env)}.)`;
}

/// The founder's copy of one or more new messages (more than one when a failed email is retried).
async function founderEmailFor(thread, messages, info, env, { late = false } = {}) {
  const who = thread.email || "someone using Kipple (no email left)";
  const firstNew = thread.messages.findIndex((m) => m.id === messages[0].id);
  const earlier = thread.messages.slice(Math.max(0, firstNew - 5), Math.max(0, firstNew))
    .map((m) => `${m.from === "daniel" ? founderName(env) : "They"}: ${m.text}`).join("\n\n");
  const details = info ? Object.entries(info).map(([k, v]) => `${k}: ${v}`).join("\n") : "";
  const first = thread.messages[0] || messages[0];
  const written = messages.map((m) => (late ? `[${ago(Date.now() - Date.parse(m.at))}]\n` : "") + m.text + attachmentNote(m, env));
  return {
    to: env.FOUNDER_EMAIL,
    fromName: "Kipple",
    replyTo: await replyAddress(thread.id, env, "daniel"),
    // The same subject for the whole conversation (its first words), so Gmail keeps it in one thread.
    subject: `Kipple · ${opening(first.text)}`,
    headers: threadHeaders(thread.id, env),
    text: [
      `From ${who}:`,
      "",
      written.join("\n\n"),
      "",
      late && "(This email is late: the first try to send it failed.)",
      "— Reply to this email: your answer appears in their Kipple" + (thread.email ? " and in their inbox." : "."),
      details && `\n${details}`,
      earlier && `\nEarlier in this conversation:\n\n${earlier}`,
    ].filter(Boolean).join("\n"),
  };
}

async function userEmailFor(thread, message, env) {
  const at = thread.messages.findIndex((m) => m.id === message.id);
  const asked = thread.messages.slice(0, at < 0 ? thread.messages.length : at).reverse().find((m) => m.from === "you");
  return {
    to: thread.email,
    fromName: `${founderName(env)} from Kipple`,
    replyTo: await replyAddress(thread.id, env, "you"),
    subject: `${founderName(env)} replied to your message`,
    headers: threadHeaders(thread.id, env),
    text: `${message.text}\n\n— ${founderName(env)}\n\nYou can reply to this email, or in Kipple › Talk to ${founderName(env)}.`
      + (asked ? `\n\nYou wrote:\n${quote(asked.text)}` : ""),
  };
}

/// Emails the founder about new messages. False only when emailing is set up and the email didn't go out.
async function tellFounder(env, thread, messages, info, options) {
  if (!mailConfigured(env)) return true; // emailing is off: there's nothing to retry
  try {
    if (await sendMail(env, await founderEmailFor(thread, messages, info, env, options))) return true;
  } catch (e) {
    log("founder email failed", { thread: thread.id, error: errorName(e) });
    return false;
  }
  log("founder email not sent", { thread: thread.id });
  return false;
}

/// The founder's email failed: the conversation is listed under `unnotified:<id>` (what the cron goes by), then its
/// messages are marked `notified: false`. That second write of the conversation comes moments after the first, and
/// KV takes about one write per second per key, so it's best-effort; the list entry is what counts.
async function queueRetry(env, thread, messages, info) {
  try {
    const key = PENDING + thread.id;
    const prev = (await env.THREADS.get(key, "json")) || { ids: [], since: Date.now() };
    const ids = [...new Set([...prev.ids, ...messages.map((m) => m.id)])].slice(-50);
    await env.THREADS.put(key, JSON.stringify({ ids, info: info || prev.info || null, since: prev.since }), { expirationTtl: PENDING_SECONDS });
    log("founder email queued for retry", { thread: thread.id });
  } catch (e) {
    log("founder email could not be queued", { thread: thread.id, error: errorName(e) });
  }
  try {
    for (const m of messages) m.notified = false;
    await save(env, thread);
  } catch (e) {
    log("unnotified mark not saved", { thread: thread.id, error: errorName(e) });
  }
}

/// Cron, every 10 minutes: emails the founder about messages whose first email failed. The cron never rewrites a
/// conversation (a KV read here can be a minute behind a write elsewhere, and writing it back would lose messages):
/// success just removes the `unnotified:` key.
export async function retryUnnotified(env, now = Date.now()) {
  if (!mailConfigured(env)) return;
  for await (const key of listKeys(env, PENDING)) {
    const id = key.name.slice(PENDING.length);
    const pending = await env.THREADS.get(key.name, "json");
    if (!pending || !ID.test(id)) continue;
    // After the first hour, once an hour is enough (and keeps a revoked key from filling the logs).
    if (now - pending.since > HOUR_MS && new Date(now).getUTCMinutes() >= 10) continue;
    const thread = await env.THREADS.get(id, "json");
    const messages = (thread?.messages || []).filter((m) => pending.ids.includes(m.id));
    if (!thread || !messages.length) {
      // Deleted, expired, or this read is behind: give it a day before giving up.
      if (!thread || now - pending.since > DAY_MS) await env.THREADS.delete(key.name);
      continue;
    }
    if (await tellFounder(env, thread, messages, pending.info, { late: true })) {
      await env.THREADS.delete(key.name);
      log("founder email sent on retry", { thread: id, waitedMinutes: Math.round((now - pending.since) / 60_000) });
    } else {
      log("founder email retry failed", { thread: id, waitedMinutes: Math.round((now - pending.since) / 60_000) });
    }
  }
}

/// Cron, once a day: one email listing every conversation waiting for the founder.
export async function sendDigest(env, now = Date.now()) {
  if (!mailConfigured(env)) return;
  const waiting = new Map(); // id -> { failed }
  for await (const key of listKeys(env)) {
    if (key.name.startsWith(PENDING)) {
      const id = key.name.slice(PENDING.length);
      if (ID.test(id)) waiting.set(id, { failed: true });
      continue;
    }
    if (!ID.test(key.name)) continue;
    let meta = key.metadata;
    if (!meta?.last) {
      const thread = await env.THREADS.get(key.name, "json"); // saved before metadata existed
      meta = thread?.messages?.length ? summary(thread) : null;
    }
    const age = now - (meta?.at || 0);
    if (meta?.last === "you" && age > DIGEST_AFTER_MS && age < DIGEST_UNTIL_MS && !waiting.has(key.name)) waiting.set(key.name, { failed: false });
  }
  if (!waiting.size) return;

  const entries = [];
  for (const [id, { failed }] of [...waiting].slice(0, 40)) {
    const thread = await env.THREADS.get(id, "json");
    const last = thread?.messages?.at(-1);
    if (!last) continue;
    entries.push([
      `${entries.length + 1}. ${ago(now - Date.parse(last.at))} · ${thread.email || "no email left"}`
        + (failed ? " · the email about it never reached you" : ""),
      quote(last.text.slice(0, 300) + (last.text.length > 300 ? "…" : "")),
      `   Answer: ${await replyAddress(id, env, "daniel")}`,
    ].join("\n"));
  }
  if (!entries.length) return;
  const n = entries.length;
  try {
    const sent = await sendMail(env, {
      to: env.FOUNDER_EMAIL,
      fromName: "Kipple",
      subject: `Kipple · ${n} conversation${n === 1 ? "" : "s"} waiting for your answer`,
      text: [
        `${n === 1 ? "This conversation is" : "These conversations are"} waiting for your answer:`,
        "",
        entries.join("\n\n"),
        "",
        `To answer, write to the Answer address from ${env.FOUNDER_EMAIL}: your reply appears in their Kipple (and their inbox, if they left an email).`,
        "A conversation drops off this list a week after its last message, or as soon as you answer.",
      ].join("\n"),
    });
    log(sent ? "digest sent" : "digest not sent", { conversations: n });
  } catch (e) {
    log("digest failed", { conversations: n, error: errorName(e) });
  }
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

/// The parts of a multipart body, each still with its own headers.
function partsOf(type, body) {
  const boundary = /boundary="?([^";]+)"?/i.exec(type)?.[1];
  if (!boundary) return [];
  return body.split(`--${boundary}`).slice(1).filter((p) => !p.startsWith("--")).map((p) => p.replace(/^\r?\n/, ""));
}

function isAttachment(headers) {
  const disposition = headers["content-disposition"] || "";
  const type = headers["content-type"] || "text/plain";
  return /^\s*attachment/i.test(disposition) || /(?:^|;)\s*(?:file)?name\*?=/i.test(`${disposition};${type}`);
}

/// How many files (pictures included) an email carries besides its text.
export function countAttachments(raw, depth = 0) {
  const { headers, body } = splitHead(raw);
  const type = headers["content-type"] || "text/plain";
  if (/^multipart\//i.test(type)) {
    if (depth > 8) return 0;
    return partsOf(type, body).reduce((n, part) => n + countAttachments(part, depth + 1), 0);
  }
  if (depth === 0) return 0; // a one-part email is its own text
  return isAttachment(headers) || !/^text\/(plain|html)/i.test(type) ? 1 : 0;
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

/// The readable text of an email: its text/plain part (or its HTML, stripped of tags). Attached files don't count.
export function textOfEmail(raw) {
  const { headers, body } = splitHead(raw);
  const type = headers["content-type"] || "text/plain";
  const charset = /charset="?([^";\s]+)"?/i.exec(type)?.[1];
  if (/^multipart\//i.test(type)) {
    const parts = partsOf(type, body).map((part) => {
      const h = splitHead(part).headers;
      return { type: h["content-type"] || "text/plain", attached: isAttachment(h), part };
    }).filter((t) => !t.attached);
    const plain = parts.find((t) => /^text\/plain/i.test(t.type)) || parts.find((t) => /^multipart\//i.test(t.type)) || parts.find((t) => /^text\/html/i.test(t.type));
    return plain ? textOfEmail(plain.part) : "";
  }
  const text = decodeBody(body, headers["content-transfer-encoding"], charset);
  return /^text\/html/i.test(type)
    ? text.replace(/<br\s*\/?>/gi, "\n").replace(/<\/p>/gi, "\n\n").replace(/<[^>]+>/g, "").replace(/&nbsp;/g, " ")
        .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&#39;/g, "'").replace(/&quot;/g, '"')
        .replace(/[ \t]+\n/g, "\n").replace(/\n{3,}/g, "\n\n").trim()
    : text;
}

const QUOTED = /^\s{0,3}>/;
// "On … wrote:" and its translations, which may put the name after the verb ("Am … schrieb Kipple <…>:"). The line
// ends with ":"; it may start on the line before.
const WROTE = /(?:^|\s)(?:wrote|schrieb|a écrit|escribió|escreveu|ha scritto|schreef|skrev|kirjoitti|napisał(?:\(a\))?|написал(?:\(а\)|а)?)(?:\s[^:]{0,120})?\s*:\s*$/iu;
const ON = /^\s*(?:On|Am|Le|El|Em|Il|Op|Den|W dniu)\s/i;
// The rest of the email is the old one, not quoted with ">": Outlook's header block, "Original Message", "____".
const OLD_STARTS = /^\s*(?:-{2,}\s*(?:Original Message|Forwarded message|Ursprüngliche Nachricht|Message d'origine|Mensaje original|Исходное сообщение)\s*-{2,}|_{10,}\s*$)/iu;
const FROM_LINE = /^\s*\*?(?:From|Von|De|Da|Van|От)\s?:\*?\s/iu;
const SENT_LINE = /^\s*\*?(?:Sent|Date|Gesendet|Datum|Envoyé|Enviado|Inviato|Verzonden|Отправлено|Дата)\s?:\*?\s/iu;
const MOBILE_SIGNATURE = /^\s*(?:Sent from my .{1,40}|Sent from (?:Mail|Outlook|Yahoo Mail|Gmail)\b.{0,40}|Get Outlook for .{1,30}|Von meinem .{1,40} gesendet|Envoyé de mon .{1,40}|Enviado desde mi .{1,40}|Enviado do meu .{1,40}|Inviato da(?:l mio)? .{1,40}|Отправлено с .{1,40})\s*$/iu;

const isAttribution = (line, previous = "") => WROTE.test(line) && (/@|\d/.test(line) || ON.test(line) || ON.test(previous));

/// Just what was written now: no quoted earlier message, no "On … wrote:", no signature. Works for replies written
/// above the quote, below it (bottom-posting) and between quoted lines (inline): every unquoted line is kept.
export function stripQuoted(text) {
  const lines = String(text).replace(/\r\n?/g, "\n").split("\n");
  const kept = [];
  let signature = false;
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    // An old email that isn't quoted with ">" follows: nothing after this line is new.
    if (OLD_STARTS.test(line) || (FROM_LINE.test(line) && SENT_LINE.test(lines[i + 1] ?? ""))) break;
    if (QUOTED.test(line)) {
      signature = false; // text after a quoted block is new again
      continue;
    }
    const previous = kept.at(-1) ?? "";
    if (isAttribution(line, previous)) {
      if (!ON.test(line) && ON.test(previous)) kept.pop(); // it started with "On …" on the line before
      let next = i + 1;
      while (next < lines.length && !lines[next].trim()) next++;
      if (next < lines.length && QUOTED.test(lines[next])) continue; // a ">" block follows: skip just this line
      break; // an unquoted old message follows (an HTML-only email): stop here
    }
    if (/^--\s*$/.test(line)) {
      signature = true; // "-- " starts a signature, up to the next quoted block
      continue;
    }
    if (signature || MOBILE_SIGNATURE.test(line)) continue;
    kept.push(line);
  }
  return kept.join("\n").replace(/[ \t]+$/gm, "").replace(/\n{3,}/g, "\n\n").trim();
}

/// A reply with nothing left to post once the quote is out: never dropped silently. The founder gets a note with
/// what arrived (and the user's original email, forwarded); only if neither can reach him does the sender get a bounce.
async function unreadable(message, env, thread, role, full) {
  log("reply had nothing to post", { thread: thread.id, role });
  let forwarded = false;
  if (role === "you" && env.FOUNDER_EMAIL) {
    try {
      await message.forward(env.FOUNDER_EMAIL, new Headers({ "X-Kipple-Note": "A reply in a Kipple conversation that could not be read" }));
      forwarded = true;
    } catch (e) {
      log("unreadable reply not forwarded", { thread: thread.id, error: errorName(e) });
    }
  }
  const arrived = full.trim() ? `What arrived:\n\n${quote(full.trim().slice(0, MAX_TEXT))}` : "The email had no readable text.";
  let noted = false;
  try {
    noted = await sendMail(env, {
      to: env.FOUNDER_EMAIL,
      fromName: "Kipple",
      replyTo: await replyAddress(thread.id, env, "daniel"),
      subject: role === "daniel" ? "Kipple · your reply wasn't posted" : "Kipple · a reply couldn't be read",
      headers: threadHeaders(thread.id, env),
      text: [
        role === "daniel"
          ? "Your reply had nothing to post once the quoted email was taken out, so it is NOT in their Kipple. "
            + "Write your answer above the quoted text and send it again: replying to this email works."
          : `Their reply by email (${thread.email || "no email on file"}) had nothing readable once the quoted email was `
            + "taken out, so nothing was added to the conversation."
            + (forwarded ? " The original email is forwarded to you separately." : "") + " "
            + "Reply to this email to answer them in Kipple.",
        "",
        arrived,
      ].join("\n"),
    });
  } catch (e) {
    log("unreadable-reply note failed", { thread: thread.id, error: errorName(e) });
  }
  if (!noted && !forwarded) {
    message.setReject(role === "daniel"
      ? "Nothing to post: write your answer above the quoted text and send it again"
      : `This reply couldn't be read. Please write to hello@${domain(env)} or use Kipple › Talk to ${founderName(env)}`);
  }
}

export default {
  async fetch(request, env) {
    if (limited(request)) return reply({ ok: false, reason: "slow_down", retryAfter: WINDOW_MS / 1000 }, 429, { "retry-after": String(WINDOW_MS / 1000) });
    const url = new URL(request.url);
    const m = /^\/v1\/threads\/([a-f0-9]{32})(\/messages)?$/.exec(url.pathname);
    if (!m) return reply({ ok: false, reason: "not_found" }, 404);
    const id = m[1];
    if (!env.THREADS) return reply({ ok: false, reason: "not_configured" }, 503);

    if (request.method === "GET" && !m[2]) {
      return reply(view(await load(env, id)));
    }
    if (request.method === "DELETE" && !m[2]) {
      await env.THREADS.delete(id);
      await env.THREADS.delete(PENDING + id);
      log("conversation deleted", { thread: id });
      return reply({ ok: true });
    }
    if (request.method !== "POST" || !m[2]) return reply({ ok: false, reason: "method" }, 405);

    let body;
    try {
      body = await request.json();
    } catch {
      return reply({ ok: false, reason: "bad_request" }, 400);
    }
    const text = typeof body?.text === "string" ? body.text.trim() : "";
    if (!text) return reply({ ok: false, reason: "bad_request" }, 400);
    if (textLength(text) > MAX_TEXT) return reply({ ok: false, reason: "too_long", max: MAX_TEXT }, 400);
    // Missing: unchanged. "" or null: remove it. Anything else must be a valid address.
    let email;
    if (body && Object.hasOwn(body, "email")) {
      if (body.email === null) email = null;
      else if (typeof body.email !== "string") return reply({ ok: false, reason: "bad_email" }, 400);
      else email = body.email.trim().toLowerCase() || null;
      if (email && !validEmail(email)) return reply({ ok: false, reason: "bad_email" }, 400);
    }

    const thread = await load(env, id);
    if (thread.messages.length >= MAX_MESSAGES) return reply({ ok: false, reason: "full" }, 429);
    if (email !== undefined) thread.email = email;
    const message = append(thread, "you", text);
    await save(env, thread);
    // The founder hears about it right away. The message is saved already; if the email fails, the cron retries.
    const info = cleanInfo(body.info);
    if (!(await tellFounder(env, thread, [message], info))) await queueRetry(env, thread, [message], info);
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
    const full = textOfEmail(raw);
    const text = stripQuoted(full).slice(0, MAX_TEXT);
    if (!text) return unreadable(message, env, thread, role, full);
    const added = append(thread, role, text);
    const attachments = countAttachments(raw);
    if (role === "you" && attachments) {
      // Only the text joins the conversation: the files reach the founder with the original email.
      added.attachments = attachments;
      if (env.FOUNDER_EMAIL) {
        try {
          await message.forward(env.FOUNDER_EMAIL, new Headers({ "X-Kipple-Note": "Attachments from a Kipple conversation" }));
          added.forwarded = true;
        } catch (e) {
          log("attachments not forwarded", { thread: id, error: errorName(e) });
        }
      }
      log("reply had attachments", { thread: id, attachments, forwarded: Boolean(added.forwarded) });
    }
    await save(env, thread);
    if (role === "you") {
      if (!(await tellFounder(env, thread, [added], null))) await queueRetry(env, thread, [added], null);
      return;
    }
    try {
      if (!(await sendMail(env, await userEmailFor(thread, added, env))) && thread.email) log("reply email not sent", { thread: id, role });
    } catch (e) {
      log("reply email failed", { thread: id, role, error: errorName(e) });
    }
  },

  /// Cron triggers (wrangler.toml): every 10 minutes, retry failed founder emails; once a day, the digest.
  async scheduled(event, env) {
    if (!env.THREADS) return;
    const now = event?.scheduledTime ?? Date.now();
    if (event?.cron === DIGEST_CRON) await sendDigest(env, now);
    else await retryUnnotified(env, now);
  },
};
