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

Nothing else is needed. **Don't send this key to anyone, me included**: you'll paste it straight into
Cloudflare in step 3, and it never appears in a file or in the repo.

## 3. The license server (on your PC, about 5 minutes)

A free Cloudflare account is enough. In a terminal:

```sh
npm install -g wrangler
wrangler login                                   # opens the browser once
cd server/license
wrangler secret put WHOP_API_KEY --env sandbox   # paste the sandbox API key when asked
```

For the real store later: the same `wrangler secret put WHOP_API_KEY` without `--env sandbox`, with the
whop.com key.

## 4. Send me

| What | Example | Secret? |
|---|---|---|
| Sandbox product ID | `prod_abc123` | no |
| Real product ID (when it exists) | `prod_xyz789` | no |
| Real checkout link for the $27 plan | `https://whop.com/checkout/plan_...` | no |
| Family plan ID and its checkout link (sandbox and real) | `plan_...` | no |
| "Secret is set" for sandbox / production | | |

Then I:

1. put the product IDs in `server/license/wrangler.toml`, deploy the sandbox server and give you its address;
2. you make one test purchase in the sandbox and run
   `node check.mjs <server address> <your test license key>` in `server/license` (it binds the key to a
   made-up Mac, checks a second one is refused, frees it again, and prints "All good");
3. I deploy the production server, put its address in the app (`KippleLicenseServer`) and the checkout link
   in `site/config.js` (the site's Buy buttons and the app's "Buy Kipple Pro" both use it).

## How it behaves for customers

- One key, one Mac at a time. Moving to a new Mac: **Settings › Remove License from This Mac** on the old one,
  or reset the key on their Whop orders page (check in the sandbox that this clears the binding: Whop's docs
  only hint at it). Either way, support can free any key from your PC:
  `node release.mjs <license key>` in `server/license`, with `WHOP_API_KEY` set in that terminal.
- Kipple re-checks about once a week and keeps Pro for 30 days without internet.
- The app only ever sends the key and an anonymous hash of the Mac's hardware ID, never anything about files
  (see site/privacy.html).
