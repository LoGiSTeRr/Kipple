// The license server's back door for the admin dashboard (server/admin), reachable only through that Worker's service
// binding (its entrypoint is "inside"), never from the internet: license.kippleclean.app always lands in worker.js.
//
// POST /login-link { link }  emails the sign-in link, always and only to FOUNDER_EMAIL.
// GET  /sales                Kipple's sales at Whop: when, how much, refunded or not. No names, no emails.

import { alertFounderNow } from "./keymail.js";
import { whop } from "./worker.js";

const PAGES = 10; // 1,000 sales

const amount = (m) => Number(m?.amount ?? m ?? NaN);

export async function sales(env) {
  const list = [];
  let after = "";
  for (let page = 0; page < PAGES; page++) {
    const res = await whop(env, `/payments?product_id=${encodeURIComponent(env.WHOP_PRODUCT_ID)}&first=100${after ? `&after=${encodeURIComponent(after)}` : ""}`);
    if (!res.ok) throw new Error(`whop ${res.status}`);
    const body = await res.json();
    for (const p of body.data ?? []) {
      if (!p.paid_at || (p.product_id && p.product_id !== env.WHOP_PRODUCT_ID)) continue;
      const total = Number.isFinite(amount(p.usd_total)) ? amount(p.usd_total) : amount(p.total);
      const all = amount(p.total), back = amount(p.refunded_amount) || 0;
      if (!Number.isFinite(total)) continue;
      const kept = all > 0 ? total * Math.max(0, 1 - back / all) : total;
      list.push({ at: Date.parse(p.paid_at), amount: Math.round(kept * 100) / 100, refunded: all > 0 && back >= all });
    }
    if (!body.page_info?.has_next_page || !body.page_info.end_cursor) break;
    after = body.page_info.end_cursor;
  }
  return list;
}

export const inside = {
  async fetch(request, env) {
    const { pathname } = new URL(request.url);
    try {
      if (pathname === "/sales") return Response.json({ sales: await sales(env) });
      if (pathname === "/login-link" && request.method === "POST") {
        const { link } = await request.json();
        if (!/^https:\/\/kippleclean\.app\/admin\/open\?t=[a-f0-9]{64}$/.test(link)) return Response.json({ ok: false }, { status: 400 });
        const ok = await alertFounderNow(env, "Your Kipple admin sign-in link",
          `Open this to sign in to kippleclean.app/admin:\n\n${link}\n\nIt works once, for 15 minutes. Didn't ask for it? Then ignore this email: without the link nobody gets in.`);
        return Response.json({ ok }, { status: ok ? 200 : 502 });
      }
    } catch (error) {
      console.log(JSON.stringify({ message: "inside failed", pathname, error: String(error?.message || error).slice(0, 200) }));
      return Response.json({ ok: false }, { status: 502 });
    }
    return Response.json({ ok: false }, { status: 404 });
  },
};
