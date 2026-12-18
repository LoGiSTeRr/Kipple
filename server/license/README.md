# Kipple license server

A tiny Cloudflare Worker between the Mac app and Whop. Whop's rule is to check license keys from your own
server, never from the software you ship, because the account API key can read and change every membership
in the business. So the key lives here as a secret, and the app only ever talks to this Worker.

```
Kipple.app  --POST {key, machine}-->  this Worker  --Bearer WHOP_API_KEY-->  api.whop.com
```

- `POST /v1/activate` checks the key with Whop. It must belong to a membership that is `active`, `trialing`
  or `completed` (a one-time purchase). The first Mac to activate it is bound to it through the membership's
  metadata (`kipple_machine`); a second Mac gets `other_mac`.
- `POST /v1/deactivate` frees the key, but only from the Mac it's bound to (Settings › Remove License from This Mac). Customers can also reset it from
  their Whop orders page.
- `POST /v1/whop-webhook` is Whop's `membership.activated` webhook (signed, `WHOP_WEBHOOK_SECRET`): it emails
  the buyer their key, the download and how to paste it in, through Resend (`RESEND_API_KEY`), once per
  purchase (KV `SENT`). If the key or the buyer's email can't be found, `FOUNDER_EMAIL` is told instead
  (see `keymail.js`).
- `machine` is a SHA-256 hash of the Mac's hardware UUID. The UUID itself never leaves the Mac, and the Worker
  stores nothing.

The app (`WhopLicenseService` in KippleCore) re-confirms about once a week and keeps Pro for 30 days without a
connection, so a trip without Wi-Fi never locks anyone out. A refund turns Pro off at the next check.

## Set up (one time)

The step-by-step version, with what to click in Whop, is [docs/whop-setup.md](../../docs/whop-setup.md). In short:

1. **Whop product** (sandbox first, then the real one): Kipple Pro, $27 one-time, with Whop's software
   licensing turned on (license keys). Note its product ID, `prod_...`.
2. **Whop API key** with the `member:basic:read` and `member:manage` permissions (read memberships, write
   their metadata). Sandbox and production are separate accounts with separate keys and product IDs.
3. **Configure and deploy.** Put the product IDs in `wrangler.toml` (`WHOP_PRODUCT_ID`, not secret), then:
   ```sh
   npm install -g wrangler
   wrangler login
   cd server/license
   wrangler secret put WHOP_API_KEY --env sandbox   # paste the sandbox key; it's never in a file
   npm run deploy:sandbox                           # prints https://kipple-license-sandbox.<you>.workers.dev
   ```
   Production is the same without `--env sandbox` (`npm run deploy`). A custom route such as
   `https://license.kippleclean.app` works too.
4. **Check it end to end** with a license key from a test purchase:
   `node check.mjs https://kipple-license-sandbox.<you>.workers.dev <key>`. It binds the key to a made-up Mac,
   checks a second one is refused, and frees it again.
5. **Point the app at it.** Put the URL in `Kipple/Info.plist` › `KippleLicenseServer` (https only).
   With it empty, debug builds use a stub and release builds stay Free: a release can never be unlocked by a
   made-up key.

The Worker refuses to answer (`not_configured`) until both `WHOP_API_KEY` and `WHOP_PRODUCT_ID` are set, and
it only accepts memberships of that product: the API key can see everything sold in the Whop business.

## Tools

- `node check.mjs <server URL> <license key>`: end-to-end check of a deployed server (leaves the key unbound).
- `node release.mjs <license key> [--sandbox]` with `WHOP_API_KEY` set: support frees a key stuck on a Mac
  the customer can't reach.

## Tests

`node --test` (Node 18+) runs `worker.test.mjs` and `keymail.test.mjs` (the key email, with Whop's published
signature example) with Whop faked: binding, a second Mac, unknown and refunded
keys, bad input, Whop outages (never reported as a bad key) and deactivation. CI runs them on every push.
