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
- `POST /v1/ai/quota` and `POST /v1/ai/analyze` are AI analysis (`ai.js`, contract in
  [docs/ai-analysis.md](../../docs/ai-analysis.md)): the app sends short descriptions of up to 20 big folders
  Kipple doesn't recognise, and Claude says what each one is and whether it comes back by itself. Only for a
  valid key already bound to this Mac (`not_this_mac` otherwise; these never bind). Each Mac gets
  `AI_MONTHLY_LIMIT` analyses a calendar month (UTC); the count is reserved before Claude is asked and given
  back on any failure or refusal. Without `ANTHROPIC_API_KEY` both answer `not_configured` and the app hides
  the feature. The descriptions and answers are never stored or logged, only counts and status codes.
- `machine` is a SHA-256 hash of the Mac's hardware UUID. The UUID itself never leaves the Mac, and the Worker
  stores nothing about it except AI analysis counters (KV, gone after 40 days).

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

### AI analysis (optional)

1. `cd server/license && npm ci`: the Worker has one dependency, Anthropic's SDK (`@anthropic-ai/sdk`), which
   wrangler bundles in. No compatibility flags are needed.
2. `wrangler secret put ANTHROPIC_API_KEY` (a key from console.anthropic.com).
3. Optional `[vars]` in `wrangler.toml`: `AI_MODEL` (default `claude-opus-5-5`; `claude-haiku-5-5` is much
   cheaper), `AI_EFFORT` (default `medium`), `AI_MONTHLY_LIMIT` (default `3`). The counters live in the
   `SENT` KV namespace unless an `AI_USAGE` namespace is bound.
4. Before launch, and before changing `AI_MODEL` or `AI_EFFORT`, run the accuracy check (below).

The Worker refuses to answer (`not_configured`) until both `WHOP_API_KEY` and `WHOP_PRODUCT_ID` are set, and
it only accepts memberships of that product: the API key can see everything sold in the Whop business.

## Tools

- `node check.mjs <server URL> <license key>`: end-to-end check of a deployed server (leaves the key unbound).
- `node release.mjs <license key> [--sandbox]` with `WHOP_API_KEY` set: support frees a key stuck on a Mac
  the customer can't reach.
- `ANTHROPIC_API_KEY=sk-ant-... node ai-eval.mjs` (or `npm run eval`): AI analysis accuracy check with the
  real model. It sends the labelled folders in `ai-eval-cases.json` (Remotion bundles, caches, recordings, a
  Final Cut library, browser profiles...) exactly as the server would, prints what the model said about each,
  and fails if any folder that must be kept is called removable. Set `AI_MODEL` / `AI_EFFORT` to try another
  setting. Without a key it only says how to run it.

## Tests

`node --test` (Node 18+) runs `worker.test.mjs` and `keymail.test.mjs` (the key email, with Whop's published
signature example) with Whop faked: binding, a second Mac, unknown and refunded
keys, bad input, Whop outages (never reported as a bad key) and deactivation. `ai.test.mjs` covers AI analysis
with Whop, Anthropic and KV faked: the request sent to Claude, answers checked again, the monthly count (reserved,
given back on failures and refusals, month rollover), every error code, and that no folder description ever
reaches the logs. Run `npm ci` first (the SDK). CI runs them all on every push.
