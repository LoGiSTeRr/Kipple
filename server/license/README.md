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
- `machine` is a SHA-256 hash of the Mac's hardware UUID. The UUID itself never leaves the Mac, and the Worker
  stores nothing.

The app (`WhopLicenseService` in KippleCore) re-confirms about once a week and keeps Pro for 30 days without a
connection, so a trip without Wi-Fi never locks anyone out. A refund turns Pro off at the next check.

## Set up (one time)

1. **Whop product.** Create the product (Kipple Pro, $27 one-time). Add Whop's **Software** app to it
   (license keys) and enter the download link. Whop only returns license keys for products with that app.
2. **Whop API key.** Dashboard › Developer › API keys › create an account API key that can read and update
   memberships. Use a key from `sandbox.whop.com` first (sandbox and production share nothing).
3. **Deploy the Worker.**
   ```sh
   npm install -g wrangler
   wrangler login
   cd server/license
   wrangler secret put WHOP_API_KEY          # paste the key; it's never in a file
   wrangler deploy --env sandbox             # sandbox first; plain `wrangler deploy` for production
   ```
   Wrangler prints the Worker's URL (for example `https://kipple-license.<you>.workers.dev`). A custom route
   such as `https://license.kipple.app` works too.
4. **Point the app at it.** Put the URL in `Kipple/Info.plist` › `KippleLicenseServer` (https only).
   With it empty, debug builds use a stub and release builds stay Free: a release can never be unlocked by a
   made-up key.

## Before launch: confirm against the sandbox

Whop's docs show license-key lookups as SDK calls (`memberships.retrieve({ id: licenseKey })`), not raw HTTP.
The Worker uses the REST equivalent, `GET /api/v1/memberships/{license_key}`, plus the documented
`PATCH /api/v1/memberships/{id}` for the machine binding. Buy a test copy in the sandbox and check:

```sh
curl -s -X POST https://<worker>/v1/activate -H 'Content-Type: application/json' \
  -d '{"key":"<sandbox license key>","machine":"'"$(printf 'test' | shasum -a 256 | cut -c1-64)"'"}'
# {"ok":true,"status":"completed",...}   then the same call with another machine hash: {"ok":false,"reason":"other_mac"}
```

## Tests

`node --test` (Node 18+) runs `worker.test.mjs` with Whop faked: binding, a second Mac, unknown and refunded
keys, bad input, Whop outages (never reported as a bad key) and deactivation. CI runs them on every push.
