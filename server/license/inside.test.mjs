// The admin dashboard's back door: sales without names, and a sign-in link that only ever goes to Daniel.
import { test } from "node:test";
import assert from "node:assert/strict";
import worker, { inside } from "./worker.js";

const env = { WHOP_API_KEY: "k", WHOP_PRODUCT_ID: "prod_kipple", WHOP_API_BASE: "https://whop.test/api/v1", RESEND_API_KEY: "re", FOUNDER_EMAIL: "founder@example.com" };
const usd = (amount) => ({ amount, currency: "usd" });
const LINK = `https://kippleclean.app/admin/open?t=${"a1".repeat(32)}`;
const post = (link) => inside.fetch(new Request("https://inside/login-link", { method: "POST", body: JSON.stringify({ link }) }), env);

test("sales: every page of paid orders, in dollars, without who bought", async () => {
  const pages = {
    "": { data: [
      { id: "pay_1", paid_at: "2026-12-01T10:00:00Z", product_id: "prod_kipple", total: usd("27.00"), usd_total: usd("27.00"), refunded_amount: usd("0"), user: { email: "anna@example.com" } },
      { id: "pay_2", paid_at: null, product_id: "prod_kipple", total: usd("27.00") },
      { id: "pay_3", paid_at: "2026-12-02T10:00:00Z", product_id: "prod_other", total: usd("5.00") },
    ], page_info: { has_next_page: true, end_cursor: "c1" } },
    c1: { data: [
      { id: "pay_4", paid_at: "2026-12-03T10:00:00Z", product_id: "prod_kipple", total: usd("39.00"), refunded_amount: usd("39.00") },
      { id: "pay_5", paid_at: "2026-12-04T10:00:00Z", product_id: "prod_kipple", total: usd("20.00"), usd_total: usd("27.00"), refunded_amount: usd("10.00") },
    ], page_info: { has_next_page: false } },
  };
  globalThis.fetch = async (url) => Response.json(pages[new URL(url).searchParams.get("after") ?? ""]);
  const res = await inside.fetch(new Request("https://inside/sales"), env);
  const text = await res.text();
  assert.deepEqual(JSON.parse(text).sales, [
    { at: Date.parse("2026-12-01T10:00:00Z"), amount: 27, refunded: false },
    { at: Date.parse("2026-12-03T10:00:00Z"), amount: 0, refunded: true },
    { at: Date.parse("2026-12-04T10:00:00Z"), amount: 13.5, refunded: false },
  ]);
  assert.ok(!text.includes("anna"));
  globalThis.fetch = async () => new Response("{}", { status: 500 });
  assert.equal((await inside.fetch(new Request("https://inside/sales"), env)).status, 502);
});

test("login-link: goes to Daniel only, and only for our own admin page", async () => {
  const mails = [];
  globalThis.fetch = async (url, init) => { mails.push(JSON.parse(init.body)); return new Response("{}", { status: 200 }); };
  assert.equal((await post(LINK)).status, 200);
  assert.deepEqual([mails.length, mails[0].to], [1, ["founder@example.com"]]);
  assert.ok(mails[0].text.includes(LINK));
  for (const bad of ["https://evil.test/admin/open?t=" + "a".repeat(64), LINK + "&x=1", `${LINK}\n`, "", null, LINK.replace("https", "http")]) {
    assert.equal((await post(bad)).status, 400, String(bad));
  }
  assert.equal(mails.length, 1);
});

test("nothing of it can be reached from the internet", async () => {
  globalThis.fetch = async () => { throw new Error("no call expected"); };
  for (const [method, path] of [["GET", "/sales"], ["POST", "/sales"], ["POST", "/login-link"]]) {
    const res = await worker.fetch(new Request(`https://license.test${path}`, { method, body: method === "POST" ? "{}" : undefined }), env);
    assert.ok([404, 405].includes(res.status), `${method} ${path}: ${res.status}`);
  }
});
