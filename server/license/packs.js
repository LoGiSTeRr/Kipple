// How many credit packs a code stands for. One order at Whop can hold several packs and still gives the buyer one
// license key, which is their one code: it has to add every pack they paid for. The membership doesn't say how many,
// its payments do.

const amount = (m) => Number(m?.amount ?? m ?? NaN);
const whole = (v) => (Number.isSafeInteger(v) && v > 0 ? v : 0);

/// The packs paid for and not refunded, for this membership (0 when all of them were refunded). `null` when Whop has
/// no payment to count: a pack given away for free, or a key that may not read payments. Throws on Whop trouble.
/// `whop(path)` is the license server's Whop client.
export async function packsPaid(membershipId, env, whop) {
  const res = await whop(`/payments?membership_id=${encodeURIComponent(membershipId)}&product_id=${encodeURIComponent(env.WHOP_CREDITS_PRODUCT_ID)}&first=50`);
  if ([401, 403, 404].includes(res.status)) {
    console.log(JSON.stringify({ message: "packs: payments refused", status: res.status }));
    return null;
  }
  if (!res.ok) throw new Error(`whop ${res.status}`);
  // Only this membership's own payments, whatever the filter let through.
  const paid = ((await res.json())?.data ?? [])
    .filter((p) => p?.paid_at && (p.membership_id ?? p.membership?.id) === membershipId);
  if (!paid.length) return null;
  return paid.reduce((n, p) => n + packsIn(p, env.WHOP_CREDITS_PRODUCT_ID), 0);
}

function packsIn(payment, product) {
  const lines = (payment.line_items ?? []).filter((l) => !l.product_id || l.product_id === product);
  const bought = lines.reduce((n, l) => n + whole(l.quantity), 0) || 1;
  const back = lines.reduce((n, l) => n + whole(l.refunded_quantity), 0);
  // Money given back without naming a pack counts as whole packs only: $2 off one pack takes nothing away.
  const total = amount(payment.total), refunded = amount(payment.refunded_amount) || 0;
  const kept = total > 0 ? Math.ceil(bought * Math.max(0, 1 - refunded / total) - 0.01) : bought;
  return Math.max(0, Math.min(bought - back, kept));
}
