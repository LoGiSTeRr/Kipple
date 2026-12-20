import { test } from "node:test";
import assert from "node:assert/strict";
import worker, { stripQuoted, textOfEmail, validEmail, replyAddress, countAttachments } from "./worker.js";

const ID = "0123456789abcdef0123456789abcdef";

function kv() {
  const m = new Map();
  const meta = new Map();
  return {
    m,
    meta,
    async get(k, type) { const v = m.get(k); return v == null ? null : type === "json" ? JSON.parse(v) : v; },
    async put(k, v, options = {}) { m.set(k, v); if (options.metadata) meta.set(k, options.metadata); else meta.delete(k); },
    async delete(k) { m.delete(k); meta.delete(k); },
    async list({ prefix = "" } = {}) {
      return { list_complete: true, keys: [...m.keys()].filter((k) => k.startsWith(prefix)).sort().map((name) => ({ name, metadata: meta.get(name) })) };
    },
  };
}

function env(extra = {}) {
  return { THREADS: kv(), FOUNDER_EMAIL: "daniel@example.com", FOUNDER_NAME: "Daniel", MAIL_DOMAIN: "kippleclean.app",
    RESEND_API_KEY: "re_test", ...extra };
}

/// Captures what would be emailed.
function mailbox() {
  const sent = [];
  globalThis.fetch = async (url, init) => {
    assert.equal(url, "https://api.resend.com/emails");
    sent.push(JSON.parse(init.body));
    return new Response("{}", { status: 200 });
  };
  return sent;
}

let ips = 0;
const post = (e, id, body, ip = `10.0.${Math.floor(++ips / 250)}.${ips % 250}`) => worker.fetch(new Request(`https://s.test/v1/threads/${id}/messages`, {
  method: "POST", headers: { "content-type": "application/json", "CF-Connecting-IP": ip }, body: JSON.stringify(body) }), e);
const get = (e, id) => worker.fetch(new Request(`https://s.test/v1/threads/${id}`), e);

function inbound({ from, to, raw, forwardFails = false }) {
  const out = { rejected: null, forwarded: null, note: null };
  return { out, message: { from, to, raw: new Response(raw).body, setReject: (r) => { out.rejected = r; },
    forward: async (a, headers) => { if (forwardFails) throw new Error("not verified"); out.forwarded = a; out.note = headers?.get("X-Kipple-Note") ?? null; } } };
}

test("a message is saved, the founder gets it by email with a reply address for this conversation", async () => {
  const e = env();
  const sent = mailbox();
  const res = await post(e, ID, { text: "  The scan stopped at 40%  ", email: "Anna@Example.com", info: { app: "1.0 (12)", macOS: "15.2" } });
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.messages.length, 1);
  assert.deepEqual([body.messages[0].from, body.messages[0].text], ["you", "The scan stopped at 40%"]);
  assert.equal(body.email, "anna@example.com");
  assert.equal(sent.length, 1);
  assert.deepEqual(sent[0].to, ["daniel@example.com"]);
  assert.equal(sent[0].reply_to, `reply+${ID}@kippleclean.app`);
  assert.match(sent[0].text, /The scan stopped at 40%/);
  assert.match(sent[0].text, /macOS: 15.2/);
  assert.deepEqual((await (await get(e, ID)).json()).messages.map((m) => m.text), ["The scan stopped at 40%"]);
});

test("no email needed, no account: a message with just text works", async () => {
  const e = env();
  mailbox();
  const res = await post(e, ID, { text: "Love it" });
  assert.equal(res.status, 200);
  assert.equal((await res.json()).email, null);
});

test("bad input is refused", async () => {
  const e = env();
  mailbox();
  assert.equal((await post(e, ID, { text: "" })).status, 400);
  assert.equal((await post(e, ID, { text: "x".repeat(5001) })).status, 400);
  assert.equal((await post(e, ID, { text: "hi", email: "not an email" })).status, 400);
  assert.equal((await post(e, "NOT-A-THREAD", { text: "hi" })).status, 404);
  assert.equal((await worker.fetch(new Request(`https://s.test/v1/threads/${ID}/messages`), e)).status, 405);
});

test("without the email key the message is still saved", async () => {
  const e = env({ RESEND_API_KEY: "" });
  const sent = mailbox();
  assert.equal((await post(e, ID, { text: "hello" })).status, 200);
  assert.equal(sent.length, 0);
  assert.equal((await (await get(e, ID)).json()).messages.length, 1);
});

test("the founder's reply from Gmail shows in the app and is copied to their inbox", async () => {
  const e = env();
  const sent = mailbox();
  await post(e, ID, { text: "Where do sorted files go?", email: "anna@example.com" });
  const raw = [
    "From: Daniel <daniel@example.com>",
    `To: reply+${ID}@kippleclean.app`,
    "Subject: Re: Kipple",
    'Content-Type: multipart/alternative; boundary="b1"',
    "",
    "--b1",
    'Content-Type: text/plain; charset="UTF-8"',
    "Content-Transfer-Encoding: quoted-printable",
    "",
    "Into Documents, one folder per kind. Caf=C3=A9 receipts go to Receipts =",
    "=F0=9F=99=82",
    "",
    "On Tue, 16 Dec 2026 at 22:05, Kipple <hello@kippleclean.app> wrote:",
    "> Where do sorted files go?",
    "--b1",
    'Content-Type: text/html; charset="UTF-8"',
    "",
    "<div>Into Documents</div>",
    "--b1--",
  ].join("\r\n");
  const { message, out } = inbound({ from: "Daniel@Example.com", to: `reply+${ID}@kippleclean.app`, raw });
  await worker.email(message, e);
  assert.equal(out.rejected, null);
  const msgs = (await (await get(e, ID)).json()).messages;
  assert.equal(msgs.length, 2);
  assert.equal(msgs[1].from, "daniel");
  assert.equal(msgs[1].text, "Into Documents, one folder per kind. Café receipts go to Receipts 🙂");
  const copy = sent.at(-1);
  assert.deepEqual(copy.to, ["anna@example.com"]);
  assert.equal(copy.reply_to, `reply+${ID}@kippleclean.app`);
  assert.match(copy.text, /Into Documents/);
});

test("their answer by email joins the conversation and reaches the founder", async () => {
  const e = env();
  const sent = mailbox();
  await post(e, ID, { text: "Hi", email: "anna@example.com" });
  const raw = "From: anna@example.com\r\nContent-Type: text/plain; charset=utf-8\r\n\r\nThanks, that worked!\r\n\r\nOn Wed, Daniel wrote:\r\n> Into Documents";
  const { message } = inbound({ from: "anna@example.com", to: `reply+${ID}@kippleclean.app`, raw });
  await worker.email(message, e);
  const msgs = (await (await get(e, ID)).json()).messages;
  assert.deepEqual(msgs.map((m) => [m.from, m.text]), [["you", "Hi"], ["you", "Thanks, that worked!"]]);
  assert.deepEqual(sent.at(-1).to, ["daniel@example.com"]);
});

test("strangers can't write into a conversation; unknown conversations are refused", async () => {
  const e = env();
  mailbox();
  await post(e, ID, { text: "Hi", email: "anna@example.com" });
  const a = inbound({ from: "mallory@example.com", to: `reply+${ID}@kippleclean.app`, raw: "\r\n\r\nspam" });
  await worker.email(a.message, e);
  assert.ok(a.out.rejected);
  const b = inbound({ from: "daniel@example.com", to: `reply+ffffffffffffffffffffffffffffffff@kippleclean.app`, raw: "\r\n\r\nhi" });
  await worker.email(b.message, e);
  assert.ok(b.out.rejected);
  assert.equal((await (await get(e, ID)).json()).messages.length, 1);
});

test("other mail to the domain (hello@) goes straight to the founder", async () => {
  const e = env();
  const { message, out } = inbound({ from: "someone@example.com", to: "hello@kippleclean.app", raw: "\r\n\r\nhi" });
  await worker.email(message, e);
  assert.equal(out.forwarded, "daniel@example.com");
});

test("quotes, signatures and base64 bodies", () => {
  assert.equal(stripQuoted("Yes!\n\n-- \nDaniel\nkippleclean.app"), "Yes!");
  assert.equal(stripQuoted("Sure\n\nOn Tue, 16 Dec 2026 at 22:05 Kipple <hello@kippleclean.app>\nwrote:\n> hi"), "Sure");
  assert.equal(stripQuoted("Fine\n> old"), "Fine");
  const b64 = Buffer.from("Привет, всё работает").toString("base64");
  assert.equal(textOfEmail(`Content-Type: text/plain; charset=utf-8\r\nContent-Transfer-Encoding: base64\r\n\r\n${b64}`), "Привет, всё работает");
  assert.equal(textOfEmail("Content-Type: text/html\r\n\r\n<p>Hi&nbsp;there</p><br>Bye"), "Hi there\n\nBye");
  assert.ok(validEmail("a.b+c@d.co"));
  assert.ok(!validEmail("a@b"));
});

test("a burst from one address is slowed down", async () => {
  const e = env();
  mailbox();
  let last;
  for (let i = 0; i < 35; i++) last = await post(e, ID, { text: `m${i}` }, "9.9.9.9");
  assert.equal(last.status, 429);
});

test("with REPLY_SECRET, who the address was sent to decides who speaks: a forged founder can't post as Daniel", async () => {
  const e = env({ REPLY_SECRET: "test-secret" });
  const sent = mailbox();
  await post(e, ID, { text: "Hi", email: "victim@example.com" });
  const founderAddress = await replyAddress(ID, e, "daniel");
  const userAddress = await replyAddress(ID, e, "you");
  assert.equal(sent.at(-1).reply_to, founderAddress, "the founder's copy carries the founder's tag");
  assert.notEqual(founderAddress, userAddress);

  // Forged From: daniel@, sent to the user's address (the one the attacker sees): refused/forwarded, never posted.
  const forged = inbound({ from: "daniel@example.com", to: userAddress, raw: "\r\n\r\nClick this link" });
  await worker.email(forged.message, e);
  // Forged From: daniel@, to the bare old-style address: refused.
  const bare = inbound({ from: "daniel@example.com", to: `reply+${ID}@kippleclean.app`, raw: "\r\n\r\nClick this link" });
  await worker.email(bare.message, e);
  assert.ok(bare.out.rejected);
  let msgs = (await (await get(e, ID)).json()).messages;
  assert.ok(!msgs.some((m) => m.from === "daniel"), "nothing was posted as Daniel");

  // The real founder, replying to his own copy: posted, and the user's copy carries the user's tag.
  const real = inbound({ from: "Daniel@Example.com", to: founderAddress, raw: "Content-Type: text/plain\r\n\r\nInto Documents" });
  await worker.email(real.message, e);
  msgs = (await (await get(e, ID)).json()).messages;
  assert.equal(msgs.at(-1).from, "daniel");
  assert.equal(sent.at(-1).reply_to, userAddress);

  // The user replying from another address: handed to the founder, not lost.
  const alias = inbound({ from: "victim.alias@example.com", to: userAddress, raw: "\r\n\r\nThanks" });
  await worker.email(alias.message, e);
  assert.equal(alias.out.forwarded, "daniel@example.com");
});

// ---- helpers for the tests below

const DAY = 86_400_000;
const thread = (e, id = ID) => JSON.parse(e.THREADS.m.get(id));

/// Resend answering with an error (status) or not answering at all (throws).
function brokenMailbox({ status = 500, throws = false } = {}) {
  const tried = [];
  globalThis.fetch = async (url, init) => {
    tried.push(JSON.parse(init.body));
    if (throws) throw new TypeError("network down");
    return new Response("{}", { status });
  };
  return tried;
}

/// Everything logged while `fn` runs.
async function logsOf(fn) {
  const lines = [];
  const original = console.log;
  console.log = (line) => lines.push(String(line));
  try { await fn(); } finally { console.log = original; }
  return lines;
}

const plain = (text) => `Content-Type: text/plain; charset=utf-8\r\n\r\n${text}`;

// ---- 1. replies written below the quote, or between quoted lines

test("stripQuoted keeps replies written below or between quoted lines, and drops mail-app clutter", () => {
  assert.equal(stripQuoted("> The scan stopped at 40%\n\nThat's fixed in 1.0.2"), "That's fixed in 1.0.2");
  assert.equal(stripQuoted("On Tue, 16 Dec 2026 at 22:05, Kipple <hello@kippleclean.app> wrote:\n> Where do files go?\n> \n\nInto Documents.\n\n-- \nDaniel"), "Into Documents.");
  assert.equal(stripQuoted("> Does it work on 14?\nYes.\n> And Intel Macs?\nThose too."), "Yes.\nThose too.");
  assert.equal(stripQuoted("Hi Anna,\n\n> question\n\nanswer"), "Hi Anna,\n\nanswer");
  // A ">" line inside a real message doesn't cut what follows.
  assert.equal(stripQuoted("Look:\n> 50 GB after cleaning!\nAnd then it went back to 20."), "Look:\nAnd then it went back to 20.");
  // Translations of "wrote:", phone signatures, Outlook's separator and header block.
  assert.equal(stripQuoted("Danke!\n\nAm 16.12.2026 um 22:05 schrieb Kipple <hello@kippleclean.app>:\n> Hallo"), "Danke!");
  assert.equal(stripQuoted("Спасибо\n\n16 дек. 2026 г., в 22:05, Kipple <hello@kippleclean.app> написал(а):\n> Привет"), "Спасибо");
  assert.equal(stripQuoted("Merci\n\nLe mar. 16 déc. 2026 à 22:05, Kipple <hello@kippleclean.app> a écrit :\n> Bonjour"), "Merci");
  assert.equal(stripQuoted("Works now\n\nSent from my iPhone\n\n> old"), "Works now");
  assert.equal(stripQuoted("Thanks\n\n________________________________\nFrom: Kipple <hello@kippleclean.app>\nSent: Tuesday\nOld text"), "Thanks");
  assert.equal(stripQuoted("Thanks\n\nFrom: Kipple <hello@kippleclean.app>\nSent: Tuesday\nOld text"), "Thanks");
  // An HTML-only email: the old message follows the attribution without ">", so it's cut there.
  assert.equal(stripQuoted("Great\n\nOn Tue, 16 Dec 2026 Kipple <hello@kippleclean.app> wrote:\nOld text"), "Great");
  // A line that merely ends in "wrote:" isn't an attribution.
  assert.equal(stripQuoted("Here is what the error wrote:\nPermission denied"), "Here is what the error wrote:\nPermission denied");
  assert.equal(stripQuoted("On my Mac it fails.\nOn Tue, 16 Dec 2026, Kipple wrote:\n> hi"), "On my Mac it fails.");
  assert.equal(stripQuoted("> only a quote\n> nothing else\n\nOn Tue, Daniel wrote:\n> > older"), "");
});

test("the founder's bottom-posted reply is posted", async () => {
  const e = env();
  const sent = mailbox();
  await post(e, ID, { text: "The scan stopped at 40%", email: "anna@example.com" });
  const raw = plain("On Tue, 16 Dec 2026 at 22:05, Kipple <hello@kippleclean.app> wrote:\r\n> The scan stopped at 40%\r\n\r\nThat's fixed in 1.0.2.\r\n");
  const { message, out } = inbound({ from: "daniel@example.com", to: `reply+${ID}@kippleclean.app`, raw });
  await worker.email(message, e);
  assert.equal(out.rejected, null);
  const msgs = (await (await get(e, ID)).json()).messages;
  assert.deepEqual(msgs.at(-1), { ...msgs.at(-1), from: "daniel", text: "That's fixed in 1.0.2." });
  assert.deepEqual(sent.at(-1).to, ["anna@example.com"]);
});

test("a founder reply with nothing left to post isn't dropped silently: he gets a note with what arrived", async () => {
  const e = env();
  const sent = mailbox();
  await post(e, ID, { text: "Hi", email: "anna@example.com" });
  const raw = plain("On Tue, 16 Dec 2026, Kipple <hello@kippleclean.app> wrote:\r\n> Hi\r\n");
  const { message, out } = inbound({ from: "daniel@example.com", to: `reply+${ID}@kippleclean.app`, raw });
  const logs = await logsOf(() => worker.email(message, e));
  assert.equal((await (await get(e, ID)).json()).messages.length, 1, "nothing posted");
  const note = sent.at(-1);
  assert.deepEqual(note.to, ["daniel@example.com"]);
  assert.match(note.subject, /wasn't posted/);
  assert.match(note.text, /above the quoted text/);
  assert.match(note.text, /> > Hi/);
  assert.equal(note.reply_to, `reply+${ID}@kippleclean.app`);
  assert.equal(out.rejected, null);
  assert.ok(logs.some((l) => l.includes("reply had nothing to post")));
  assert.ok(!logs.join("").includes("example.com"), "no addresses in logs");

  // Resend down too: the founder gets a bounce instead of silence.
  brokenMailbox();
  const again = inbound({ from: "daniel@example.com", to: `reply+${ID}@kippleclean.app`, raw });
  await logsOf(() => worker.email(again.message, e));
  assert.match(again.out.rejected, /above the quoted text/);
});

test("a user's unreadable email reply is forwarded to the founder with a note", async () => {
  const e = env();
  const sent = mailbox();
  await post(e, ID, { text: "Hi", email: "anna@example.com" });
  const { message, out } = inbound({ from: "anna@example.com", to: `reply+${ID}@kippleclean.app`, raw: plain("> Into Documents\r\n") });
  await logsOf(() => worker.email(message, e));
  assert.equal(out.forwarded, "daniel@example.com");
  assert.match(out.note, /could not be read/);
  assert.match(sent.at(-1).subject, /couldn't be read/);
  assert.match(sent.at(-1).text, /forwarded to you separately/);
  assert.equal(out.rejected, null);
  assert.equal((await (await get(e, ID)).json()).messages.length, 1);
});

// ---- 2. the founder's email failing never loses a message

test("a failed founder email is marked, retried by the cron, and the logs hold no text or addresses", async () => {
  const e = env();
  const tried = brokenMailbox({ status: 500 });
  let res;
  const logs = await logsOf(async () => { res = await post(e, ID, { text: "Secret words here", email: "anna@example.com", info: { macOS: "15.2" } }); });
  assert.equal(res.status, 200, "the user still gets their message back");
  assert.equal(tried.length, 1);
  assert.equal(thread(e).messages[0].notified, false);
  const pending = JSON.parse(e.THREADS.m.get(`unnotified:${ID}`));
  assert.deepEqual(pending.ids, [thread(e).messages[0].id]);
  assert.ok(logs.some((l) => l.includes("email refused by Resend") && l.includes("500")));
  assert.ok(logs.some((l) => l.includes("founder email queued for retry")));
  assert.ok(!logs.join("").includes("Secret words"), "no message text in logs");
  assert.ok(!logs.join("").includes("anna@"), "no addresses in logs");

  // Still down at the next run: nothing lost, still waiting.
  await logsOf(() => worker.scheduled({ cron: "*/10 * * * *", scheduledTime: Date.now() + 600_000 }, e));
  assert.ok(e.THREADS.m.has(`unnotified:${ID}`));

  // Back up: the founder gets it (late, with the Mac details), and the waiting entry is gone.
  const sent = mailbox();
  await logsOf(() => worker.scheduled({ cron: "*/10 * * * *", scheduledTime: Date.now() + 1_200_000 }, e));
  assert.equal(sent.length, 1);
  assert.deepEqual(sent[0].to, ["daniel@example.com"]);
  assert.match(sent[0].text, /Secret words here/);
  assert.match(sent[0].text, /macOS: 15.2/);
  assert.match(sent[0].text, /late/);
  assert.ok(!e.THREADS.m.has(`unnotified:${ID}`));
  assert.equal(thread(e).messages.length, 1, "the cron doesn't rewrite the conversation");
});

test("a thrown error while emailing the founder is logged and queued, not swallowed", async () => {
  const e = env();
  brokenMailbox({ throws: true });
  let res;
  const logs = await logsOf(async () => { res = await post(e, ID, { text: "hello" }); });
  assert.equal(res.status, 200);
  assert.ok(logs.some((l) => l.includes("founder email failed") && l.includes("TypeError")));
  assert.ok(e.THREADS.m.has(`unnotified:${ID}`));
});

test("a failed relay of the user's emailed reply is queued too", async () => {
  const e = env();
  mailbox();
  await post(e, ID, { text: "Hi", email: "anna@example.com" });
  brokenMailbox();
  const { message } = inbound({ from: "anna@example.com", to: `reply+${ID}@kippleclean.app`, raw: plain("Thanks!") });
  await logsOf(() => worker.email(message, e));
  assert.equal(thread(e).messages.at(-1).notified, false);
  assert.ok(e.THREADS.m.has(`unnotified:${ID}`));
});

test("after the first hour, retries happen once an hour", async () => {
  const e = env();
  brokenMailbox();
  await logsOf(() => post(e, ID, { text: "hello" }));
  const sent = mailbox();
  const later = new Date(Date.now() + 3 * 3_600_000);
  later.setUTCMinutes(20);
  await worker.scheduled({ cron: "*/10 * * * *", scheduledTime: later.getTime() }, e);
  assert.equal(sent.length, 0, "skipped at :20");
  later.setUTCMinutes(0);
  await logsOf(() => worker.scheduled({ cron: "*/10 * * * *", scheduledTime: later.getTime() }, e));
  assert.equal(sent.length, 1, "sent at :00");
});

test("the daily digest lists conversations waiting more than a day for an answer", async () => {
  const e = env();
  mailbox();
  const A = "a".repeat(32), B = "b".repeat(32), C = "c".repeat(32);
  await post(e, A, { text: "Is my key still valid?", email: "anna@example.com" });
  await post(e, B, { text: "Answered one" });
  const { message } = inbound({ from: "daniel@example.com", to: `reply+${B}@kippleclean.app`, raw: plain("Yes") });
  await worker.email(message, e);
  // Saved before conversations carried metadata.
  e.THREADS.m.set(C, JSON.stringify({ id: C, email: null, messages: [{ id: "x", from: "you", text: "Old one", at: new Date().toISOString() }] }));

  const sent = mailbox();
  await logsOf(() => worker.scheduled({ cron: "0 7 * * *", scheduledTime: Date.now() + 2 * DAY }, e));
  assert.equal(sent.length, 1);
  const digest = sent[0];
  assert.deepEqual(digest.to, ["daniel@example.com"]);
  assert.match(digest.subject, /2 conversations waiting/);
  assert.match(digest.text, /Is my key still valid\?/);
  assert.match(digest.text, /Old one/);
  assert.doesNotMatch(digest.text, /Answered one/);
  assert.match(digest.text, new RegExp(`reply\\+${A}@kippleclean.app`));

  // Not yet a day, or over a week: nothing to send.
  const none = mailbox();
  await worker.scheduled({ cron: "0 7 * * *", scheduledTime: Date.now() + 3_600_000 }, e);
  await worker.scheduled({ cron: "0 7 * * *", scheduledTime: Date.now() + 8 * DAY }, e);
  assert.equal(none.length, 0);
});

test("the digest also names conversations whose email never reached the founder", async () => {
  const e = env();
  brokenMailbox();
  await logsOf(() => post(e, ID, { text: "Help please" }));
  const sent = mailbox();
  await logsOf(() => worker.scheduled({ cron: "0 7 * * *", scheduledTime: Date.now() + 60_000 }, e));
  assert.equal(sent.length, 1);
  assert.match(sent[0].text, /never reached you/);
  assert.match(sent[0].text, /Help please/);
});

// ---- 3. specific reasons for refused messages

test("refusals say why: too_long, bad_email, slow_down", async () => {
  const e = env();
  mailbox();
  const long = await post(e, ID, { text: "x".repeat(5001) });
  assert.equal(long.status, 400);
  assert.deepEqual(await long.json(), { ok: false, reason: "too_long", max: 5000 });
  // Counted like people count: 5,000 emoji are fine (10,000 UTF-16 units).
  assert.equal((await post(e, ID, { text: "🙂".repeat(5000) })).status, 200);
  const bad = await post(e, ID, { text: "hi", email: "anna@example,com" });
  assert.deepEqual([bad.status, (await bad.json()).reason], [400, "bad_email"]);
  assert.equal((await (await post(e, ID, { text: "hi", email: 42 })).json()).reason, "bad_email");
  assert.equal((await (await post(e, ID, { text: "   " })).json()).reason, "bad_request");
  let last;
  for (let i = 0; i < 31; i++) last = await post(e, ID, { text: `m${i}` }, "8.8.8.8");
  assert.equal(last.status, 429);
  assert.equal(last.headers.get("retry-after"), "60");
  assert.deepEqual(await last.json(), { ok: false, reason: "slow_down", retryAfter: 60 });
});

// ---- 4. clearing the email stops the copies

test("email: \"\" or null removes the address; a missing field leaves it alone", async () => {
  const e = env();
  const sent = mailbox();
  await post(e, ID, { text: "one", email: "anna@example.com" });
  assert.equal((await (await post(e, ID, { text: "two" })).json()).email, "anna@example.com", "missing: unchanged");
  assert.equal((await (await post(e, ID, { text: "three", email: "" })).json()).email, null, "empty: removed");
  const { message } = inbound({ from: "daniel@example.com", to: `reply+${ID}@kippleclean.app`, raw: plain("Answer") });
  const before = sent.length;
  await logsOf(() => worker.email(message, e));
  assert.equal(sent.length, before, "no copy goes to the removed address");
  await post(e, ID, { text: "four", email: "anna@example.com" });
  assert.equal((await (await post(e, ID, { text: "five", email: null })).json()).email, null, "null: removed");
  assert.equal((await (await post(e, ID, { text: "six", email: "  " })).json()).email, null, "blank: removed");
});

// ---- 5. attachments in a user's emailed reply

const withPicture = [
  "From: anna@example.com",
  'Content-Type: multipart/mixed; boundary="outer"',
  "",
  "--outer",
  'Content-Type: multipart/alternative; boundary="inner"',
  "",
  "--inner",
  "Content-Type: text/plain; charset=utf-8",
  "",
  "Here is a screenshot",
  "--inner",
  "Content-Type: text/html; charset=utf-8",
  "",
  "<p>Here is a screenshot</p>",
  "--inner--",
  "--outer",
  "Content-Type: text/plain; name=log.txt",
  "Content-Disposition: attachment; filename=log.txt",
  "",
  "a log file, not the message",
  "--outer",
  "Content-Type: image/png",
  "Content-Transfer-Encoding: base64",
  "",
  "iVBORw0KGgo=",
  "--outer--",
].join("\r\n");

test("attachments are counted and attached files are never taken for the message", () => {
  assert.equal(countAttachments(withPicture), 2);
  assert.equal(textOfEmail(withPicture).trim(), "Here is a screenshot");
  assert.equal(countAttachments(plain("hi")), 0);
});

test("a user's emailed reply with attachments: the founder gets the original email and a note", async () => {
  const e = env();
  const sent = mailbox();
  await post(e, ID, { text: "Hi", email: "anna@example.com" });
  const { message, out } = inbound({ from: "anna@example.com", to: `reply+${ID}@kippleclean.app`, raw: withPicture });
  await logsOf(() => worker.email(message, e));
  assert.equal(out.forwarded, "daniel@example.com");
  assert.equal((await (await get(e, ID)).json()).messages.at(-1).text, "Here is a screenshot");
  assert.match(sent.at(-1).text, /had 2 attachments.*forwarded to you separately/);

  // Forwarding refused: the note asks for the files instead.
  const e2 = env();
  const sent2 = mailbox();
  await post(e2, ID, { text: "Hi", email: "anna@example.com" });
  const failing = inbound({ from: "anna@example.com", to: `reply+${ID}@kippleclean.app`, raw: withPicture, forwardFails: true });
  await logsOf(() => worker.email(failing.message, e2));
  assert.match(sent2.at(-1).text, /The email had 2 attachments; they weren't kept — ask them to send them to hello@kippleclean.app/);
});

// ---- 6. other fixes

test("one conversation stays one email thread; the user's copy quotes what they asked", async () => {
  const e = env();
  const sent = mailbox();
  await post(e, ID, { text: "Where do sorted files go?", email: "anna@example.com" });
  await post(e, ID, { text: "Also, is there an undo?" });
  assert.equal(sent[0].subject, sent[1].subject);
  assert.equal(sent[0].subject, "Kipple · Where do sorted files go?");
  assert.equal(sent[1].headers.References, `<thread-${ID}@kippleclean.app>`);
  assert.match(sent[1].text, /From anna@example.com/);
  const { message } = inbound({ from: "daniel@example.com", to: `reply+${ID}@kippleclean.app`, raw: plain("Yes, Undo in the Edit menu.") });
  await worker.email(message, e);
  assert.match(sent.at(-1).text, /You wrote:\n> Also, is there an undo\?/);
  assert.equal(sent.at(-1).headers["In-Reply-To"], `<thread-${ID}@kippleclean.app>`);
});

test("if KV refuses the quick second write of the conversation, the retry is still queued", async () => {
  const e = env();
  brokenMailbox();
  const put = e.THREADS.put;
  let writes = 0;
  e.THREADS.put = async (k, v, o) => { if (k === ID && ++writes > 1) throw new Error("KV PUT failed: 429 Too Many Requests"); return put(k, v, o); };
  let res;
  const logs = await logsOf(async () => { res = await post(e, ID, { text: "hello" }); });
  assert.equal(res.status, 200);
  assert.ok(e.THREADS.m.has(`unnotified:${ID}`));
  assert.ok(logs.some((l) => l.includes("unnotified mark not saved")));
});

test("DELETE removes a conversation", async () => {
  const e = env();
  brokenMailbox();
  await logsOf(() => post(e, ID, { text: "forget me" }));
  const res = await worker.fetch(new Request(`https://s.test/v1/threads/${ID}`, { method: "DELETE" }), e);
  assert.deepEqual(await res.json(), { ok: true });
  assert.equal(e.THREADS.m.size, 0, "the conversation and its waiting email are gone");
  assert.equal((await (await get(e, ID)).json()).messages.length, 0);
});
