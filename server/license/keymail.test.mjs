// Tests for the key email (Whop and Resend faked). Run: node --test
import { test } from "node:test";
import assert from "node:assert/strict";
import worker from "./worker.js";
import { verifyWebhook, keyEmail, creditsEmail } from "./keymail.js";

const SECRET = "ws_0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";
const PRODUCT = "prod_kipple";
const CREDITS_PRODUCT = "prod_credits";

test("Whop's published signature example verifies", async () => {
  const headers = new Headers({
    "webhook-id": "msg_bQPHmO2eBnHYtWWuxAN9K3Xd",
    "webhook-timestamp": "1786381404",
    "webhook-signature": "v1,046B11XXOpx7zrQSTM+XYW8FwYZ+NqHCuvMDAF5Wr/A=",
  });
  const body = '{"id":"msg_bQPHmO2eBnHYtWWuxAN9K3Xd","type":"payment.succeeded","api_version":"v1"}';
  assert.equal(await verifyWebhook(SECRET, headers, body, 1786381404 * 1000), true);
  assert.equal(await verifyWebhook(SECRET, headers, body + " ", 1786381404 * 1000), false, "a changed body fails");
  assert.equal(await verifyWebhook(SECRET, headers, body, (1786381404 + 600) * 1000), false, "an old delivery fails");
  assert.equal(await verifyWebhook("ws_other", headers, body, 1786381404 * 1000), false, "another secret fails");
});

async function signed(event, secret = SECRET, now = Date.now()) {
  const body = JSON.stringify(event);
  const id = "msg_test", ts = String(Math.floor(now / 1000));
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`${id}.${ts}.${body}`)));
  return new Request("https://license.test/v1/whop-webhook", {
    method: "POST", body,
    headers: { "webhook-id": id, "webhook-timestamp": ts, "webhook-signature": `v1,${btoa(String.fromCharCode(...mac))}` },
  });
}

/// Fake Whop (a member with an email) and Resend (records emails). A tiny in-memory KV.
function fakes({ memberEmail = "anna@example.com", resendOk = true, packs = 1 } = {}) {
  const emails = [];
  globalThis.fetch = async (url, init = {}) => {
    if (String(url).startsWith("https://api.resend.com")) {
      emails.push(JSON.parse(init.body));
      return new Response("{}", { status: resendOk ? 200 : 500 });
    }
    if (String(url).includes("/members/")) {
      return new Response(JSON.stringify({ id: "mber_1", email: memberEmail, user: { name: "Anna Svensson" } }), { status: 200 });
    }
    if (String(url).includes("/payments?")) {
      const data = packs ? [{ id: "pay_1", paid_at: "2026-12-28T12:00:00.000Z", membership_id: "mem_pack1", line_items: [{ quantity: packs }] }] : [];
      return new Response(JSON.stringify({ data }), { status: 200 });
    }
    return new Response(JSON.stringify({ id: "mem_1", license_key: "K-LATE-KEY" }), { status: 200 });
  };
  const store = new Map();
  const kv = { get: async (k) => store.get(k) ?? null, put: async (k, v) => void store.set(k, v) };
  return { emails, kv };
}

const env = (kv) => ({
  WHOP_API_KEY: "k", WHOP_PRODUCT_ID: PRODUCT, WHOP_WEBHOOK_SECRET: SECRET, WHOP_API_BASE: "https://whop.test/api/v1",
  RESEND_API_KEY: "re", FOUNDER_EMAIL: "founder@example.com", FAMILY_PLAN_IDS: "plan_family", SENT: kv,
  WHOP_CREDITS_PRODUCT_ID: CREDITS_PRODUCT,
});
const activated = (extra = {}) => ({
  type: "membership.activated",
  data: { id: "mem_1", product: { id: PRODUCT }, member_id: "mber_1", variant_id: "plan_single", license_key: "K-ABCDE-12345", ...extra },
});

test("a purchase emails the buyer their key, once", async () => {
  const { emails, kv } = fakes();
  const res = await worker.fetch(await signed(activated()), env(kv));
  assert.equal(res.status, 200);
  assert.equal(emails.length, 1);
  assert.deepEqual(emails[0].to, ["anna@example.com"]);
  assert.equal(emails[0].from, "Daniel from Kipple <daniel@kippleclean.app>");
  assert.equal(emails[0].reply_to, "hello@kippleclean.app");
  assert.match(emails[0].text, /^Hi,/);
  assert.doesNotMatch(emails[0].text + emails[0].html, /Anna|Svensson/, "never a name from Whop: it can be a placeholder");
  assert.match(emails[0].text, /K-ABCDE-12345/);
  assert.match(emails[0].html, /K-ABCDE-12345/);
  assert.match(emails[0].text, /one Mac at a time/);

  // Whop retries: no second email.
  await worker.fetch(await signed(activated()), env(kv));
  assert.equal(emails.length, 1);
});

test("the family plan says three Macs; a key missing from the webhook is looked up", async () => {
  const { emails, kv } = fakes();
  await worker.fetch(await signed(activated({ variant_id: "plan_family", license_key: null })), env(kv));
  assert.match(emails[0].text, /up to 3 Macs/);
  assert.match(emails[0].text, /K-LATE-KEY/);
});

test("no buyer email: Daniel is told instead of silence", async () => {
  const { emails, kv } = fakes({ memberEmail: null });
  await worker.fetch(await signed(activated()), env(kv));
  assert.equal(emails.length, 1);
  assert.deepEqual(emails[0].to, ["founder@example.com"]);
  assert.match(emails[0].text, /member:email:read/);
});

test("unsigned, badly signed, other events and other products send nothing", async () => {
  const { emails, kv } = fakes();
  const unsigned = new Request("https://license.test/v1/whop-webhook", { method: "POST", body: JSON.stringify(activated()) });
  assert.equal((await worker.fetch(unsigned, env(kv))).status, 401);
  assert.equal((await worker.fetch(await signed(activated(), "ws_wrong"), env(kv))).status, 401);
  assert.equal((await worker.fetch(await signed({ type: "payment.succeeded", data: {} }), env(kv))).status, 200);
  assert.equal((await worker.fetch(await signed(activated({ product: { id: "prod_other" } })), env(kv))).status, 200);
  assert.equal(emails.length, 0);
});

test("the email escapes what it shows", () => {
  const mail = keyEmail({ key: "<b>K</b>", family: false, downloadURL: "https://kippleclean.app/thank-you" });
  assert.match(mail.text, /^Hi,/);
  assert.ok(!mail.html.includes("<b>K</b>"));
  assert.ok(mail.html.includes("&lt;b&gt;K&lt;/b&gt;"));
});

/// Fake Whop for refunds: one payment, membership lookups, and recorded cancels.
function fakeRefundWhop(payment) {
  const cancels = [];
  globalThis.fetch = async (url, init = {}) => {
    const u = String(url);
    if (u.includes("/payments/")) return new Response(JSON.stringify(payment), { status: 200 });
    if (u.endsWith("/cancel")) { cancels.push(u.split("/memberships/")[1].split("/")[0]); return new Response("{}", { status: 200 }); }
    if (u.includes("/memberships?")) return new Response(JSON.stringify({ data: [{ id: "mem_found", status: "completed" }, { id: "mem_old", status: "canceled" }] }), { status: 200 });
    return new Response("{}", { status: 404 });
  };
  const store = new Map();
  return { cancels, kv: { get: async (k) => store.get(k) ?? null, put: async (k, v) => void store.set(k, v) } };
}
const refunded = (extra = {}) => ({ type: "refund.created", data: { id: "rf_1", payment_id: "pay_1", status: "succeeded", ...extra } });
const usd = (amount) => ({ amount, currency: "usd", decimals: 2 });

test("a full refund cancels the purchase, once", async () => {
  const { cancels, kv } = fakeRefundWhop({ id: "pay_1", product_id: PRODUCT, membership_id: "mem_1", total: usd("27.00"), refunded_amount: usd("27.00") });
  assert.equal((await worker.fetch(await signed(refunded()), env(kv))).status, 200);
  assert.deepEqual(cancels, ["mem_1"]);
  await worker.fetch(await signed(refunded({ status: "succeeded" })), env(kv));
  assert.deepEqual(cancels, ["mem_1"], "a repeated notice cancels nothing more");
});

test("a one-off payment without a membership id finds the buyer's Kipple membership", async () => {
  const { cancels, kv } = fakeRefundWhop({ id: "pay_1", product_id: PRODUCT, membership_id: null, member_id: "mber_1", total: usd("39.00"), refunded_amount: usd("39.00") });
  await worker.fetch(await signed(refunded()), env(kv));
  assert.deepEqual(cancels, ["mem_found"]);
});

test("partial refunds, pending refunds and other products keep Pro", async () => {
  let f = fakeRefundWhop({ id: "pay_1", product_id: PRODUCT, membership_id: "mem_1", total: usd("27.00"), refunded_amount: usd("10.00") });
  await worker.fetch(await signed(refunded()), env(f.kv));
  assert.deepEqual(f.cancels, []);
  f = fakeRefundWhop({ id: "pay_1", product_id: PRODUCT, membership_id: "mem_1", total: usd("27.00"), refunded_amount: usd("27.00") });
  await worker.fetch(await signed(refunded({ status: "pending" })), env(f.kv));
  assert.deepEqual(f.cancels, []);
  f = fakeRefundWhop({ id: "pay_1", product_id: "prod_other", membership_id: "mem_1", total: usd("27.00"), refunded_amount: usd("27.00") });
  await worker.fetch(await signed(refunded()), env(f.kv));
  assert.deepEqual(f.cancels, []);
});

test("a webhook that carries only plan_id still gets the Family wording", async () => {
  const { planOf, keyEmail } = await import("./keymail.js");
  assert.equal(planOf({ plan_id: "plan_PSHGZZq6DLuAS" }), "plan_PSHGZZq6DLuAS");
  assert.equal(planOf({ plan: { id: "p1" }, plan_id: "p2" }), "p1");
  assert.equal(planOf({}), null);
  assert.match(keyEmail({ key: "K", family: true, downloadURL: "https://x" }).text, /up to 3 Macs/);
  assert.match(keyEmail({ key: "K", family: false, downloadURL: "https://x" }).text, /Enter License Key/);
  // The AI's credits are only promised when the AI is on.
  const off = keyEmail({ key: "K", family: false, downloadURL: "https://x" });
  assert.doesNotMatch(off.text + off.html, /AI|credits/);
  const on = keyEmail({ key: "K", family: false, downloadURL: "https://x", credits: 300 });
  for (const body of [on.text, on.html]) assert.match(body, /300 AI credits are included, and/);
  assert.match(on.text, /^3\. Then let the AI look: press Ask AI about these under/m);
  assert.match(on.html, /<b>Ask AI about these<\/b>/);
  assert.match(keyEmail({ key: "K", family: true, downloadURL: "https://x", credits: 900 }).text, /900 AI credits are included, shared by your Macs,/);
});

// ---- AI credit packs ----

const packBought = (extra = {}) => activated({ id: "mem_pack1", product: { id: CREDITS_PRODUCT }, license_key: "C-PACK-0001", ...extra });

test("a credit pack emails its code with a kipple://redeem link and how to paste it, once", async () => {
  const { emails, kv } = fakes();
  const res = await worker.fetch(await signed(packBought()), env(kv));
  assert.equal(res.status, 200);
  assert.equal(emails.length, 1);
  const mail = emails[0];
  assert.deepEqual(mail.to, ["anna@example.com"]);
  assert.equal(mail.from, "Daniel from Kipple <daniel@kippleclean.app>");
  assert.equal(mail.subject, "Your Kipple AI credits");
  for (const body of [mail.text, mail.html]) {
    assert.match(body, /C-PACK-0001/);
    assert.ok(body.includes("kipple://redeem?code=C-PACK-0001"));
    assert.match(body, /Settings › AI analysis › Redeem credits/);
    assert.match(body, /300 credits/);
    assert.doesNotMatch(body, /License Key…|Download Kipple|license key:/, "not the Pro email");
  }
  assert.match(mail.html, /Open in Kipple/);
  assert.match(mail.text, /^Hi,/);
  assert.doesNotMatch(mail.text + mail.html, /Anna|Svensson/);

  // Whop retries: no second email.
  await worker.fetch(await signed(packBought()), env(kv));
  assert.equal(emails.length, 1);
});

test("a credit pack's email says what AI_PACK_CREDITS adds; a code missing from the webhook is looked up", async () => {
  const { emails, kv } = fakes();
  await worker.fetch(await signed(packBought({ license_key: null })), { ...env(kv), AI_PACK_CREDITS: "500" });
  assert.match(emails[0].text, /500 credits/);
  assert.match(emails[0].text, /kipple:\/\/redeem\?code=K-LATE-KEY/);
});

test("an order of three packs: one email, one code, for 900 credits", async () => {
  const { emails, kv } = fakes({ packs: 3 });
  await worker.fetch(await signed(packBought()), env(kv));
  assert.equal(emails.length, 1);
  assert.match(emails[0].text, /Here is your code for 900 credits:/);
  assert.match(emails[0].html, /Here is your code for 900 credits:/);
});

test("how many packs isn't known: the email goes out without a number", async (t) => {
  t.mock.timers.enable({ apis: ["setTimeout"] });
  const { emails, kv } = fakes({ packs: 0 });
  const sent = worker.fetch(await signed(packBought()), env(kv));
  for (let i = 0; i < 50 && !emails.length; i++) { await new Promise((r) => setImmediate(r)); t.mock.timers.tick(1000); }
  await sent;
  assert.match(emails[0].text, /Here is your code:/);
  assert.match(emails[0].text, /C-PACK-0001/);
  assert.doesNotMatch(emails[0].text + emails[0].html, /null|undefined| 0 credits/);
});

test("a credit pack without a buyer email: Daniel is told how to send the code again", async () => {
  const { emails, kv } = fakes({ memberEmail: null });
  await worker.fetch(await signed(packBought()), env(kv));
  assert.equal(emails.length, 1);
  assert.deepEqual(emails[0].to, ["founder@example.com"]);
  assert.match(emails[0].subject, /credits code sent by hand \(mem_pack1\)/);
  assert.match(emails[0].text, /node resend-key\.mjs mem_pack1 --credits/);
});

test("without WHOP_CREDITS_PRODUCT_ID a credit pack is just another product", async () => {
  const { emails, kv } = fakes();
  const res = await worker.fetch(await signed(packBought()), { ...env(kv), WHOP_CREDITS_PRODUCT_ID: "" });
  assert.deepEqual(await res.json(), { ok: true, ignored: "other_product" });
  assert.equal(emails.length, 0);
});

test("the credits email escapes the code and links it encoded", () => {
  const mail = creditsEmail({ code: "<b>C&D</b>", credits: 300 });
  assert.ok(!mail.html.includes("<b>C&D</b>"));
  assert.ok(mail.html.includes("&lt;b&gt;C&amp;D&lt;/b&gt;"));
  assert.ok(mail.text.includes("kipple://redeem?code=%3Cb%3EC%26D%3C%2Fb%3E"));
});

test("a fully refunded credit pack is canceled, so its code can't be redeemed", async () => {
  const { cancels, kv } = fakeRefundWhop({ id: "pay_2", product_id: CREDITS_PRODUCT, membership_id: "mem_pack1", total: usd("5.00"), refunded_amount: usd("5.00") });
  assert.equal((await worker.fetch(await signed(refunded({ id: "rf_2", payment_id: "pay_2" })), env(kv))).status, 200);
  assert.deepEqual(cancels, ["mem_pack1"]);
  const other = fakeRefundWhop({ id: "pay_2", product_id: CREDITS_PRODUCT, membership_id: "mem_pack1", total: usd("5.00"), refunded_amount: usd("5.00") });
  await worker.fetch(await signed(refunded({ id: "rf_3", payment_id: "pay_2" })), { ...env(other.kv), WHOP_CREDITS_PRODUCT_ID: "" });
  assert.deepEqual(other.cancels, [], "not set up: left alone");
});
