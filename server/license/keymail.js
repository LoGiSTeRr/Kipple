// The license key email: right after someone buys Kipple Pro, they get their key from Daniel, with the
// download and the two clicks that unlock Pro. Whop's own receipt isn't guaranteed to carry the key.
// A pack of AI credits (WHOP_CREDITS_PRODUCT_ID, bought in the app) gets its own email: the pack's license key is
// the credits code, with a kipple://redeem link and how to paste it in.
//
// POST /v1/whop-webhook   Whop calls this (webhooks on `membership.activated`, and `refund.created` /
//                         `refund.updated`: a full refund cancels the membership, so Pro turns off), signed with
//                         WHOP_WEBHOOK_SECRET per Standard Webhooks. We answer within Whop's 5 seconds and
//                         send the email in the background.
//
// Needs, besides WHOP_API_KEY and WHOP_PRODUCT_ID: WHOP_WEBHOOK_SECRET and RESEND_API_KEY (secrets); the
// Whop key needs `member:email:read` to see the buyer's email, and `payment:basic:read` to follow a refund to
// its purchase. KV binding SENT (optional) stops a retried
// webhook from sending the same email twice. FOUNDER_EMAIL hears about any purchase that couldn't be emailed.

import { includedPerSeat, packCredits } from "./ai.js";
import { packsPaid } from "./packs.js";

const TOLERANCE_S = 5 * 60;
const SENT_TTL_S = 60 * 60 * 24 * 60;

/// Standard Webhooks, as Whop does it: HMAC-SHA256 over "id.timestamp.body", keyed with the UTF-8 bytes of
/// the whole ws_ secret; the header holds one or more "v1,<base64>".
export async function verifyWebhook(secret, headers, body, now = Date.now()) {
  const id = headers.get("webhook-id"), ts = headers.get("webhook-timestamp"), sig = headers.get("webhook-signature");
  if (!secret || !id || !ts || !sig) return false;
  const seconds = Number(ts);
  if (!Number.isFinite(seconds) || Math.abs(now / 1000 - seconds) > TOLERANCE_S) return false;
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`${id}.${ts}.${body}`)));
  const expected = btoa(String.fromCharCode(...mac));
  return sig.split(" ").some((part) => {
    const [version, value] = part.split(",");
    return version === "v1" && value && sameText(value, expected);
  });
}

function sameText(a, b) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

/// The webhook. `whop(path)` is the license server's Whop client; `ctx.waitUntil` keeps the email going after
/// we've answered.
export async function handleWebhook(request, env, ctx, whop, now = Date.now()) {
  const body = await request.text();
  if (!(await verifyWebhook(env.WHOP_WEBHOOK_SECRET, request.headers, body, now))) {
    log("webhook: bad signature", {
      secretSet: Boolean(env.WHOP_WEBHOOK_SECRET), secretPrefix: String(env.WHOP_WEBHOOK_SECRET ?? "").slice(0, 3),
      id: request.headers.get("webhook-id"), ts: request.headers.get("webhook-timestamp"),
      sigVersions: (request.headers.get("webhook-signature") ?? "").split(" ").map((p) => p.split(",")[0]),
    });
    return json({ ok: false, reason: "bad_signature" }, 401);
  }
  let event;
  try { event = JSON.parse(body); } catch { return json({ ok: false, reason: "bad_request" }, 400); }
  log("webhook", { type: event?.type, id: event?.data?.id, product: event?.data?.product?.id ?? event?.data?.product_id ?? null });
  if ((event?.type === "refund.created" || event?.type === "refund.updated") && event.data?.status === "succeeded") {
    const work = revokeRefunded(event.data, env, whop)
      .then((outcome) => log("refund", { refund: event.data.id, outcome }))
      .catch(async (error) => {
        log("refund failed", { refund: event.data.id, error: String(error?.message ?? error) });
        await alertFounder(env, `Kipple: a refund didn't turn Pro off (${event.data.id})`,
          `A refund came in, but Kipple's license server couldn't cancel the purchase in Whop (${String(error?.message ?? error)}).

` +
          `Refund: ${event.data.id}
Payment: ${event.data.payment_id ?? "unknown"}

Cancel the membership in Whop › Users by hand.`);
        throw error;
      });
    if (ctx?.waitUntil) ctx.waitUntil(work.catch(() => {}));
    else await work;
    return json({ ok: true }, 200);
  }
  if (event?.type === "dispute.created") {
    // A chargeback: Daniel decides (answer it in Whop, or cancel the membership there to turn Pro off).
    const work = alertFounder(env, `Kipple: a chargeback was opened (${event.data?.id ?? "dispute"})`,
      `A buyer opened a dispute (chargeback) on a payment.

Dispute: ${event.data?.id ?? "unknown"}
` +
      `Payment: ${event.data?.payment_id ?? event.data?.payment?.id ?? "unknown"}

` +
      `Answer it in Whop's Resolution Center. To turn their Pro off, cancel the membership in Whop › Users.`);
    if (ctx?.waitUntil) ctx.waitUntil(work.catch(() => {}));
    else await work;
    return json({ ok: true }, 200);
  }
  if (event?.type !== "membership.activated") return json({ ok: true, ignored: event?.type ?? null }, 200);

  const membership = event.data ?? {};
  const product = membership.product?.id ?? membership.product_id ?? null;
  const kind = !membership.id ? null
    : product === env.WHOP_PRODUCT_ID ? "pro"
    : env.WHOP_CREDITS_PRODUCT_ID && product === env.WHOP_CREDITS_PRODUCT_ID ? "credits"
    : null;
  if (!kind) {
    log("webhook: not Kipple's product", { product, expected: env.WHOP_PRODUCT_ID });
    return json({ ok: true, ignored: "other_product" }, 200);
  }

  const work = sendKeyEmail(membership, env, whop, kind)
    .then((outcome) => log("key email", { membership: membership.id, kind, outcome }))
    .catch(async (error) => {
      log("key email failed", { membership: membership.id, kind, error: String(error?.message ?? error) });
      const { what, sendAgain } = handWork(kind, membership.id);
      await alertFounder(env, `Kipple: a purchase needs its ${what} sent by hand (${membership.id})`,
        `Someone bought ${kind === "credits" ? "Kipple AI credits" : "Kipple Pro"}, but the ${what} email failed (${String(error?.message ?? error)}).

` +
        `Membership: ${membership.id}

Once Resend and Whop look fine, send it again from your PC (server/license):
` +
        `  ${sendAgain}`);
      throw error;
    });
  if (ctx?.waitUntil) ctx.waitUntil(work.catch(() => {}));
  else await work;
  return json({ ok: true }, 200);
}

/// What the founder is asked to send by hand, and the command that sends it again.
function handWork(kind, membershipId) {
  return kind === "credits"
    ? { what: "credits code", sendAgain: `node resend-key.mjs ${membershipId} --credits` }
    : { what: "key", sendAgain: `node resend-key.mjs ${membershipId}` };
}

/// The plan a membership is for, wherever Whop put it (the license server's seat count reads the same places).
export function planOf(m) {
  return m?.variant_id ?? m?.plan?.id ?? m?.plan_id ?? null;
}

/// Look up what the webhook may lack (the key, the buyer's email), then send the email once. No names: Whop's
/// buyer name can be anything (a placeholder like "John"), and a wrong name is worse than none.
/// `kind` is "pro" (the license key email) or "credits" (a credit pack: its key is the credits code).
export async function sendKeyEmail(membership, env, whop, kind = "pro") {
  if (env.SENT && (await env.SENT.get(membership.id))) return "already_sent";

  // Whop can attach the key a moment after the purchase: look again, a few seconds apart, before giving up.
  let key = membership.license_key ?? null;
  let memberId = membership.member_id ?? null;
  // The plan says how many Macs the key covers; a webhook may carry it in any of three places.
  let plan = planOf(membership);
  for (const wait of key && memberId ? [] : [0, 4000, 8000]) {
    if (wait) await sleep(wait);
    const res = await whop(`/memberships/${encodeURIComponent(membership.id)}`);
    log("lookup membership", { status: res.status, wait });
    if (res.ok) {
      const fresh = await res.json();
      key = key ?? fresh?.license_key ?? null;
      memberId = memberId ?? fresh?.member_id ?? null;
      plan = plan ?? planOf(fresh ?? {});
    }
    if (key && memberId) break;
  }
  let email = null;
  if (memberId) {
    const res = await whop(`/members/${encodeURIComponent(memberId)}`);
    log("lookup member", { status: res.status });
    if (res.ok) {
      const member = await res.json();
      email = member?.email ?? null;
    }
  }

  log("found", { key: Boolean(key), email: Boolean(email), memberId: Boolean(memberId) });
  if (!key || !email) {
    // Don't leave a buyer waiting in silence: tell Daniel, who can send the key by hand.
    const { what, sendAgain } = handWork(kind, membership.id);
    await resend(env, {
      to: env.FOUNDER_EMAIL,
      subject: `Kipple: a purchase needs its ${what} sent by hand (${membership.id})`,
      text: `Someone bought ${kind === "credits" ? "Kipple AI credits" : "Kipple Pro"}, but the ${what} email couldn't go out automatically.\n\n` +
        `Membership: ${membership.id}\nMember: ${memberId ?? "unknown"}\n` +
        `License key found: ${key ? "yes" : "no (is Whop's Software app on the product?)"}\n` +
        `Buyer email found: ${email ? "yes" : "no (does the Whop API key have member:email:read?)"}\n\n` +
        `Fix what's missing, then send the email again from your PC (server/license):\n` +
        `  ${sendAgain}\n` +
        (kind === "credits"
          ? `Or find the buyer in Whop › Users and send them the pack's license key yourself (they paste it in Settings › AI analysis › Redeem credits).`
          : `Or find the buyer in Whop › Users and send them their key and https://kippleclean.app/thank-you yourself.`),
    });
    return "founder_alerted";
  }

  const family = String(env.FAMILY_PLAN_IDS ?? "").split(",").map((s) => s.trim()).filter(Boolean)
    .includes(plan ?? "");
  // The payment can be a moment behind the membership. Still nothing to count: the email leaves the number out.
  let packs = null;
  for (const wait of kind === "credits" ? [0, 4000] : []) {
    if (wait) await sleep(wait);
    packs = await packsPaid(membership.id, env, whop).catch(() => null);
    if (packs) break;
  }
  const mail = kind === "credits"
    ? creditsEmail({ code: key, credits: packs ? packs * packCredits(env) : null })
    : keyEmail({
      key, family, downloadURL: env.DOWNLOAD_URL || "https://kippleclean.app/thank-you",
      // Only when the AI is really on.
      credits: env.ANTHROPIC_API_KEY && env.AI_PAUSED !== "1" ? includedPerSeat(env) * (family ? Number(env.FAMILY_SEATS ?? 3) : 1) : 0,
    });
  const sent = await resend(env, { to: email, ...mail });
  if (!sent) throw new Error("resend failed");
  if (env.SENT) await env.SENT.put(membership.id, "1", { expirationTtl: SENT_TTL_S });
  return "sent";
}

/// A full refund takes Pro away: the membership is canceled (Whop revokes access), so the app's next check
/// (about weekly) finds it inactive and turns Pro off. A partial refund, a goodwill discount, changes nothing.
/// A fully refunded credit pack is canceled the same way, so its code can't be redeemed any more (credits from a
/// code that was already redeemed stay: support takes them back by hand, see README.md).
export async function revokeRefunded(refund, env, whop) {
  if (!refund?.payment_id) return "no_payment";
  if (env.SENT && (await env.SENT.get(`refund:${refund.id}`))) return "already_done";
  const res = await whop(`/payments/${encodeURIComponent(refund.payment_id)}`);
  if (!res.ok) throw new Error(`whop ${res.status}`);
  const payment = await res.json();
  const product = payment.product_id ?? payment.product?.id;
  if (product !== env.WHOP_PRODUCT_ID && !(env.WHOP_CREDITS_PRODUCT_ID && product === env.WHOP_CREDITS_PRODUCT_ID)) {
    return "other_product";
  }

  const money = (m) => Number(m?.amount ?? m ?? NaN);
  const total = money(payment.total), refunded = money(payment.refunded_amount);
  const full = Number.isFinite(total) && Number.isFinite(refunded) ? refunded >= total : payment.refundable === false;
  if (!full) return "partial";

  let ids = payment.membership_id ? [payment.membership_id] : [];
  if (!ids.length && payment.member_id) {
    const list = await whop(`/memberships?member_id=${encodeURIComponent(payment.member_id)}&product_id=${encodeURIComponent(product)}`);
    if (list.ok) {
      ids = ((await list.json())?.data ?? [])
        .filter((m) => ["active", "trialing", "completed", "past_due"].includes(m.status))
        .map((m) => m.id);
    }
  }
  for (const id of ids) {
    // Without cancel_at_period_end, Whop ends access now. Then make sure it did: a membership still counted as
    // valid would keep Pro on for the refunded buyer.
    const cancel = await whop(`/memberships/${encodeURIComponent(id)}/cancel`, {
      method: "POST", body: JSON.stringify({ reason: "Refunded" }),
    });
    if (!cancel.ok && cancel.status !== 404 && cancel.status !== 422) throw new Error(`whop ${cancel.status}`);
    if (cancel.status === 404) continue;
    const after = await whop(`/memberships/${encodeURIComponent(id)}`);
    const status = after.ok ? (await after.json())?.status : null;
    if (["active", "trialing", "completed", "past_due"].includes(status)) throw new Error(`still ${status} after cancel`);
  }
  if (env.SENT) await env.SENT.put(`refund:${refund.id}`, "1", { expirationTtl: SENT_TTL_S });
  return ids.length ? "revoked" : "no_membership";
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

/// Best effort: tell Daniel something needs his hands. Never throws.
export async function alertFounder(env, subject, text) {
  try { await resend(env, { to: env.FOUNDER_EMAIL, subject, text }); } catch {}
}
/// The same, saying whether it went out (inside.js).
export const alertFounderNow = (env, subject, text) => resend(env, { to: env.FOUNDER_EMAIL, subject, text });

async function resend(env, { to, subject, text, html }) {
  if (!env.RESEND_API_KEY || !to) return false;
  const domain = env.MAIL_DOMAIN || "kippleclean.app";
  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { authorization: `Bearer ${env.RESEND_API_KEY}`, "content-type": "application/json" },
    body: JSON.stringify({
      from: `Daniel from Kipple <daniel@${domain}>`, to: [to], reply_to: `hello@${domain}`,
      subject, text, ...(html ? { html } : {}),
    }),
  });
  if (!res.ok) log("resend refused", { status: res.status, body: (await res.text()).slice(0, 300) });
  return res.ok;
}

/// One line per step in Cloudflare's Workers logs (never a key, an email address or a name).
function log(message, fields = {}) {
  console.log(JSON.stringify({ message, ...fields }));
}

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

/// The email itself: the key first, big and easy to copy; then download, paste, done.
export function keyEmail({ key, family, downloadURL, credits = 0 }) {
  const ai = credits > 0
    ? ["Then let the AI look: press ", "Ask AI about these", ` under the folders Kipple doesn't recognise. It says what they are and what can go. ${credits} AI credits are included${family ? ", shared by your Macs" : ""}, and one look usually takes 1.`]
    : null;
  const hi = "Hi,";
  const seats = family ? "This key works on up to 3 Macs." : "This key works on one Mac at a time.";
  const text = [
    hi,
    "",
    "Thank you for buying Kipple Pro! Here is your license key:",
    "",
    `    ${key}`,
    "",
    `1. Download Kipple: ${downloadURL}`,
    "2. Open Kipple and choose Kipple › Enter License Key… in the menu bar (any time, even on the first screens), paste the key, click Activate.",
    ...(ai ? [`3. ${ai.join("")}`] : []),
    "",
    `${seats} Moving to a new Mac? In Kipple's Settings, choose Remove License from This Mac, then paste the key on the new one.`,
    "Not happy within 14 days? Reply and you get your money back.",
    "",
    "Anything at all, just reply to this email. I read every one.",
    "",
    "Daniel",
    "Kipple · https://kippleclean.app",
  ].join("\n");

  const html = `<!DOCTYPE html><html><body style="margin:0;background:#f5efe4;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif;color:#2b2721">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f5efe4"><tr><td align="center" style="padding:32px 16px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#fcfaf6;border:1px solid #e6dccb;border-radius:18px">
<tr><td style="padding:28px 28px 8px"><img src="https://kippleclean.app/icon-192.png" width="48" height="48" alt="Kipple" style="display:block;border-radius:12px"></td></tr>
<tr><td style="padding:8px 28px 0;font-size:16px;line-height:1.6">${esc(hi)}<br>Thank you for buying <b>Kipple Pro</b>! Here is your license key:</td></tr>
<tr><td style="padding:16px 28px"><div style="background:#f5efe4;border:1px dashed #c9b994;border-radius:12px;padding:16px;text-align:center;font-family:'SF Mono',Menlo,Consolas,monospace;font-size:18px;font-weight:600;letter-spacing:.04em;word-break:break-all">${esc(key)}</div></td></tr>
<tr><td style="padding:0 28px;font-size:15px;line-height:1.6">
<p style="margin:8px 0"><b>1.</b> <a href="${esc(downloadURL)}" style="color:#0e7468;font-weight:600">Download Kipple</a>, drag it to Applications and open it.</p>
<p style="margin:8px 0"><b>2.</b> In Kipple, choose <b>Kipple › Enter License Key…</b> in the menu bar (it works from the very first screen), paste the key and click <b>Activate</b>.</p>${ai ? `
<p style="margin:8px 0"><b>3.</b> ${esc(ai[0])}<b>${esc(ai[1])}</b>${esc(ai[2])}</p>` : ""}
</td></tr>
<tr><td style="padding:12px 28px 0;font-size:13.5px;line-height:1.6;color:#6b6458">${esc(seats)} Moving to a new Mac? In Kipple's Settings, choose <i>Remove License from This Mac</i>, then paste the key on the new one. Not happy within 14 days? Reply and you get your money back.</td></tr>
<tr><td style="padding:20px 28px 28px;font-size:15px;line-height:1.6">Anything at all, just reply to this email. I read every one.<br><br>Daniel</td></tr>
</table>
<p style="font-size:12px;color:#8b8377;margin:16px 0 0"><a href="https://kippleclean.app" style="color:#8b8377">kippleclean.app</a></p>
</td></tr></table></body></html>`;

  return { subject: "Your Kipple Pro license key", text, html };
}

/// The credits email: the code, big and easy to copy; a link that opens Kipple and redeems it; and how to paste it
/// in by hand (a mail app may not open kipple:// links). `credits` is what the code adds, null when that isn't known.
export function creditsEmail({ code, credits }) {
  const link = `kipple://redeem?code=${encodeURIComponent(code)}`;
  const where = "Settings › AI analysis › Redeem credits";
  const text = [
    "Hi,",
    "",
    `Thank you for buying Kipple AI credits! Here is your code${credits ? ` for ${credits} credits` : ""}:`,
    "",
    `    ${code}`,
    "",
    `Open in Kipple: ${link}`,
    "",
    `If the link doesn't open Kipple, open Kipple yourself, choose ${where}, and paste the code.`,
    "",
    "The credits go to the Kipple Pro license on that Mac and don't expire. The code works once.",
    "",
    "Anything at all, just reply to this email. I read every one.",
    "",
    "Daniel",
    "Kipple · https://kippleclean.app",
  ].join("\n");

  const html = `<!DOCTYPE html><html><body style="margin:0;background:#f5efe4;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif;color:#2b2721">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f5efe4"><tr><td align="center" style="padding:32px 16px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#fcfaf6;border:1px solid #e6dccb;border-radius:18px">
<tr><td style="padding:28px 28px 8px"><img src="https://kippleclean.app/icon-192.png" width="48" height="48" alt="Kipple" style="display:block;border-radius:12px"></td></tr>
<tr><td style="padding:8px 28px 0;font-size:16px;line-height:1.6">Hi,<br>Thank you for buying <b>Kipple AI credits</b>! Here is your code${credits ? ` for ${esc(credits)} credits` : ""}:</td></tr>
<tr><td style="padding:16px 28px"><div style="background:#f5efe4;border:1px dashed #c9b994;border-radius:12px;padding:16px;text-align:center;font-family:'SF Mono',Menlo,Consolas,monospace;font-size:18px;font-weight:600;letter-spacing:.04em;word-break:break-all">${esc(code)}</div></td></tr>
<tr><td align="center" style="padding:4px 28px 8px"><a href="${esc(link)}" style="display:inline-block;background:#0e7468;color:#ffffff;font-weight:600;font-size:15px;text-decoration:none;padding:12px 22px;border-radius:10px">Open in Kipple</a></td></tr>
<tr><td style="padding:8px 28px 0;font-size:15px;line-height:1.6">If the button doesn't open Kipple, open Kipple yourself, choose <b>${esc(where)}</b>, and paste the code.</td></tr>
<tr><td style="padding:12px 28px 0;font-size:13.5px;line-height:1.6;color:#6b6458">The credits go to the Kipple Pro license on that Mac and don't expire. The code works once.</td></tr>
<tr><td style="padding:20px 28px 28px;font-size:15px;line-height:1.6">Anything at all, just reply to this email. I read every one.<br><br>Daniel</td></tr>
</table>
<p style="font-size:12px;color:#8b8377;margin:16px 0 0"><a href="https://kippleclean.app" style="color:#8b8377">kippleclean.app</a></p>
</td></tr></table></body></html>`;

  return { subject: "Your Kipple AI credits", text, html };
}

function json(body, status) {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" } });
}
