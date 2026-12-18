import { test } from "node:test";
import assert from "node:assert/strict";
import worker, { stripQuoted, textOfEmail, validEmail, replyAddress } from "./worker.js";

const ID = "0123456789abcdef0123456789abcdef";

function kv() {
  const m = new Map();
  return {
    m,
    async get(k, type) { const v = m.get(k); return v == null ? null : type === "json" ? JSON.parse(v) : v; },
    async put(k, v) { m.set(k, v); },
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

const post = (e, id, body, ip = "1.2.3.4") => worker.fetch(new Request(`https://s.test/v1/threads/${id}/messages`, {
  method: "POST", headers: { "content-type": "application/json", "CF-Connecting-IP": ip }, body: JSON.stringify(body) }), e);
const get = (e, id) => worker.fetch(new Request(`https://s.test/v1/threads/${id}`), e);

function inbound({ from, to, raw }) {
  const out = { rejected: null, forwarded: null };
  return { out, message: { from, to, raw: new Response(raw).body, setReject: (r) => { out.rejected = r; }, forward: async (a) => { out.forwarded = a; } } };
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
