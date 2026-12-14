// Support tool: free a license key that's stuck on a Mac the customer can't reach (lost, wiped, sold).
// Runs on your own computer with the Whop API key from the environment, so the server needs no admin route.
//
//   PowerShell:  $env:WHOP_API_KEY = "<key>"; node release.mjs <license key> [--sandbox]
//   macOS/Linux: WHOP_API_KEY=<key> node release.mjs <license key> [--sandbox]
const args = process.argv.slice(2);
const key = args.find((a) => !a.startsWith("--"));
const base = args.includes("--sandbox") ? "https://sandbox-api.whop.com/api/v1" : "https://api.whop.com/api/v1";
const token = process.env.WHOP_API_KEY;
if (!key || !token) {
  console.error("Usage: WHOP_API_KEY=<key> node release.mjs <license key> [--sandbox]");
  process.exit(2);
}
const headers = { Authorization: `Bearer ${token}`, Accept: "application/json", "Content-Type": "application/json" };

const res = await fetch(`${base}/memberships/${encodeURIComponent(key)}`, { headers });
if (res.status === 404) { console.error("Whop doesn't know this key."); process.exit(1); }
if (!res.ok) { console.error(`Whop answered ${res.status}.`); process.exit(1); }
const membership = await res.json();
const bound = membership.metadata?.kipple_machine;
console.log(`Membership ${membership.id} · ${membership.product?.title ?? membership.product_id ?? "?"} · ${membership.status}`);
if (!bound) { console.log("It isn't bound to any Mac: the customer can activate it now."); process.exit(0); }

const patch = await fetch(`${base}/memberships/${encodeURIComponent(membership.id)}`, {
  method: "PATCH", headers, body: JSON.stringify({ metadata: {} }), // an empty object clears it
});
if (!patch.ok) { console.error(`Couldn't free it: Whop answered ${patch.status}.`); process.exit(1); }
console.log("Freed. The customer can enter the key on their new Mac.");
