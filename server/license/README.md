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
- `POST /v1/ai/credits`, `/v1/ai/analyze`, `/v1/ai/cancel` and `/v1/ai/redeem` are AI analysis (`ai.js`, contract in
  [docs/ai-analysis.md](../../docs/ai-analysis.md)): the app sends short descriptions of up to 20 big folders
  Kipple doesn't recognize, and Claude says what each one is and whether it comes back by itself. Only for a
  valid key already bound to this Mac (`not_this_mac` otherwise; these never bind). Analyses are paid with AI
  credits (1 credit = $0.01 of Anthropic list price): every license includes `AI_INCLUDED_CREDITS` (300) per seat,
  once, and credit packs add more. An analysis holds its level's maximum before Claude is asked, then pays what it
  really used, or nothing on any failure or refusal. A hold nobody comes back for lets go by itself after 5 minutes,
  and an answer that got lost on its way is paid back (`cancel`). At most `AI_DAILY_LIMIT` (30) analyses per license
  per UTC day, and `AI_DAILY_BUDGET` ($25) a day for everyone together. Trouble with Anthropic (key, balance, limits,
  the budget) is mailed to `FOUNDER_EMAIL`, at most once in six hours each. Without `ANTHROPIC_API_KEY` they answer `not_configured` and the app says AI analysis
  isn't available. The descriptions and answers are never stored or logged, only counts, charges and status
  codes. (`/v1/ai/quota`, the monthly count before credits, answers 410.)
- `machine` is a SHA-256 hash of the Mac's hardware UUID. The UUID itself never leaves the Mac, and the Worker
  stores nothing about it. For AI analysis it keeps, per license (Whop membership id), in a Durable Object
  (`ledger.js`): credits spent and bought, the packs redeemed, today's count, and the last 20 changes (when, Quick or
  Deep, how many credits) so support can explain a balance. Never folders or answers.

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
   wrangler bundles in.
2. `npm run connect-ai`: asks for the Anthropic API key (hidden), checks the answers with the real model, stores the
   key in Cloudflare and deploys. The Durable Object class is created by that deploy. Set a monthly spend limit on the
   Anthropic account as a backstop, and keep it above what `AI_DAILY_BUDGET` allows.
3. Credit packs: a second Whop product, "Kipple Credit Pack", with license keys on and one $5 plan. Its product ID
   is in `wrangler.toml` › `WHOP_CREDITS_PRODUCT_ID` (empty: `/v1/ai/redeem` answers `not_configured`), and
   its checkout link in `Kipple/Info.plist` › `KippleCreditsPurchaseURL` (never on the website). The same
   `membership.activated` webhook emails the buyer the pack's license key as their credits code, with a
   `kipple://redeem?code=…` link (`creditsEmail` in `keymail.js`). An order of several packs is one code that adds them all: `packs.js` counts the
   packs paid for and not refunded. A full refund of a pack cancels it, so an
   unredeemed code stops working.
4. Optional `[vars]` in `wrangler.toml`, with their defaults: `AI_INCLUDED_CREDITS` (300 per seat),
   `AI_PACK_CREDITS` (300), `AI_DAILY_LIMIT` (30), `AI_DAILY_BUDGET` (25 dollars a day for everyone; then 429 until
   midnight UTC), `AI_PAUSED` ("1" switches only the AI off), and for each level `AI_QUICK_MODEL` (`claude-haiku-5-5`),
   `AI_QUICK_EFFORT` (`low`), `AI_QUICK_ESTIMATE` (1), `AI_QUICK_RESERVE` (3), `AI_DEEP_MODEL` (`claude-opus-5-5`),
   `AI_DEEP_EFFORT` (`medium`), `AI_DEEP_ESTIMATE` (13), `AI_DEEP_RESERVE` (40). The reserve is the most one
   analysis can cost the user; above it the owner pays the difference. A value that isn't valid is ignored.
5. The prompt, schema and default levels are in `KippleCore/Sources/KippleCore/Resources/AIPrompt.json`, shared
   with the app's own-key mode. After editing it, run `bash scripts/build-ai-prompt.sh` (it copies it to
   `ai-prompt.json` here; CI fails if the copy is out of date).
6. Before launch, and before changing a level's model or effort, run the accuracy check (below) for that level.

### AI credits by hand (support)

`npm run credits -- setup` once: it makes a password, stores it in Cloudflare (`AI_SUPPORT_TOKEN`) and in
`~/.kipple/support-token`. Then:

```sh
npm run credits -- KIPPLE-XXXX          # what this customer has, their packs and their last changes
npm run credits -- KIPPLE-XXXX +50      # give 50 credits (-50 takes them back)
```

- **"I was charged for nothing":** look at the last changes. Give the credits of that line back.
- **Refund a pack:** refund it in Whop. If its code was never redeemed, that's all (the refund cancels the pack, so the
  code stops working). If it was, take its 300 credits back with `-300` (what they've already spent is gone: the
  balance shows 0). The code can't be redeemed again.
- **A pack went to the wrong license:** `-300` on the one, `+300` on the other.

The Worker refuses to answer (`not_configured`) until both `WHOP_API_KEY` and `WHOP_PRODUCT_ID` are set, and
it only accepts memberships of that product: the API key can see everything sold in the Whop business.

## Tools

- `node check.mjs <server URL> <license key>`: end-to-end check of a deployed server (leaves the key unbound).
- `node release.mjs <license key> [--sandbox]` with `WHOP_API_KEY` set: support frees a key stuck on a Mac
  the customer can't reach.
- `ANTHROPIC_API_KEY=sk-ant-... node ai-eval.mjs [quick|deep]` (or `npm run eval -- deep`): AI analysis
  accuracy check with the real model for that level (default `quick`). It sends the labelled folders in
  `ai-eval-cases.json` (Remotion bundles, caches, recordings, a Final Cut library, browser profiles...) exactly as
  the server would, prints what the model said about each, the tokens used and the credits it would be charged,
  and fails if any folder that must be kept is called removable. The level's vars (`AI_QUICK_MODEL`,
  `AI_DEEP_EFFORT`...) work here too. Without a key it only says how to run it.
- `node resend-key.mjs mem_XXXX [--credits]` with `WHOP_WEBHOOK_SECRET` set: sends a key email (or, with
  `--credits`, a credits code email) that couldn't go out by itself.

## Tests

`node --test` (Node 18+) runs `worker.test.mjs` and `keymail.test.mjs` (the key email, with Whop's published
signature example) with Whop faked: binding, a second Mac, unknown and refunded
keys, bad input, Whop outages (never reported as a bad key) and deactivation, and the credits email.
`ai.test.mjs` covers AI analysis with Whop and Anthropic faked: the request sent to Claude for each level,
answers checked again, folders asked about a second time, credits (included per seat, held, settled to the real
usage, given back on failures, refusals and lost answers, capped at the reserve), pricing, the budget and alerts, the daily limit, levels from vars, redeeming packs, every error code,
the prompt file in sync with KippleCore's, and that no folder description, key or code ever reaches the logs. Run
`npm ci` first (the SDK). CI runs them all on every push.
