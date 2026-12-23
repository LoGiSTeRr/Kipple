# Selling Kipple on Whop: setup checklist

About 30 minutes. Do it in the **sandbox** first (sandbox.whop.com, test cards, nothing real), then repeat
on whop.com for the real thing. The two are completely separate: different accounts, keys and product IDs.

## 1. The product (in Whop)

1. Create a product: **Kipple Pro**.
2. Add two pricing plans, both **one-time payments** (not subscriptions):
   - **Kipple Pro**: $27, one Mac;
   - **Kipple Pro Family**: $39 (or your price), up to 3 Macs.
3. Turn on **software licensing / license keys** for it. Whop calls this the Software app or license key
   experience; without it Whop issues no keys.
4. Add the download link (until the DMG is live, the site's address is fine).
5. Refund policy: the site promises a **14-day refund**. A refund ends the membership, and Kipple turns Pro off
   at its next weekly check.
6. After checkout, send buyers to **https://kippleclean.app/thank-you** (download, where the key is, how to paste it).
7. Copy the **product ID** (`prod_...`), the **family plan's ID** (`plan_...`) and the **checkout links** of both plans.

## 2. The API key (in Whop)

Dashboard › Developer › API keys › create a key with these permissions:

- `member:basic:read`: look up a license key.
- `member:manage`: remember which Mac a key is on (the membership's metadata).
- `member:email:read`: the buyer's email, so the license server can send them their key.
- `payment:basic:read`: follow a refund back to its purchase, so a full refund turns Pro off.

Nothing else is needed. **Don't send this key to anyone, me included**: you paste it straight into
Cloudflare in step 4, and it never appears in a file or in the repo.

## 3. The webhook: the key email (in Whop)

Right after a purchase, the license server emails the buyer their key, the download and how to paste it in,
from daniel@kippleclean.app (Whop's own receipt isn't guaranteed to include the key).

Dashboard › Developer › Webhooks › **Create webhook**:

- URL: `https://license.kippleclean.app/v1/whop-webhook`
- Events: **membership.activated** (the key email), **refund.created** and **refund.updated** (a full refund
  cancels the membership; Kipple turns Pro off at its next check, about weekly; a partial refund changes nothing),
  and **dispute.created** (a chargeback: you get an email, and decide in Whop)

Then copy the webhook's signing secret (`ws_...`, in the Secret column). Don't send it to me either.

And one more Resend key for this server: resend.com › API keys › Create, name "kipple-license worker",
**Sending access**.

## 4. The secrets (on your PC, about 2 minutes)

```sh
cd server/license
npx wrangler secret put WHOP_API_KEY          # the Whop API key from step 2
npx wrangler secret put WHOP_WEBHOOK_SECRET   # the ws_... secret from step 3
npx wrangler secret put RESEND_API_KEY        # the Resend key from step 3
```

`npx wrangler secret list` shows the three names (never the values) once they're in. AI analysis needs a fourth,
`ANTHROPIC_API_KEY`, and a second Whop product for credit packs, when that release comes (docs/launch-checklist.md › AI analysis); without it licenses work
the same.

## 5. Send me

| What | Example | Secret? |
|---|---|---|
| Product ID | `prod_abc123` | no |
| Family plan ID | `plan_...` | no |
| Checkout links for both plans | `https://whop.com/checkout/...` | no (done: in `site/config.js`) |

Then I put the IDs in `server/license/wrangler.toml`, deploy the server at license.kippleclean.app and put its
address in the app (`KippleLicenseServer`). You make one real purchase (and refund it): the key email should
arrive within a minute, and `node check.mjs https://license.kippleclean.app <key>` in `server/license` binds
the key to a made-up Mac, checks a second one is refused, frees it again and prints "All good". Then
activate it in Kipple for real.

The sandbox (`--env sandbox` on every command, keys from sandbox.whop.com) works the same way if you'd
rather test without money.

## How it behaves for customers

- One key, one Mac at a time. Moving to a new Mac: **Settings › Remove License from This Mac** on the old one,
  or reset the key on their Whop orders page (check in the sandbox that this clears the binding: Whop's docs
  only hint at it). Either way, support can free any key from your PC:
  `node release.mjs <license key>` in `server/license`, with `WHOP_API_KEY` set in that terminal.
- Kipple re-checks about once a week and keeps Pro for 30 days without internet.
- License checks send only the key and an anonymous hash of the Mac's hardware ID, never anything about files.
  AI analysis (Pro, off until the customer turns it on, only when they press the button) also sends a short
  description of up to 20 big folders, never file contents (docs/ai-analysis.md, site/privacy.html).
