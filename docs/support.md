# Support runbook

Short answers for the common cases. Customers write to hello@kippleclean.app.

## Sales and refunds

- Sales, customers and refunds live in the **Whop dashboard** (Kipple has no analytics of its own, by design).
- Refund within 14 days, no questions (the site and the app promise it). Refund in Whop; the key stops unlocking
  Pro at the app's next weekly check.

## "My key says it's in use on another Mac"

1. Ask them to choose **Settings › Remove License from This Mac** on the old Mac, if they still have it.
2. Old Mac gone or wiped: free the key yourself, on your PC, in `server/license`:
   ```
   $env:WHOP_API_KEY = "<the Whop API key>"   # PowerShell
   node release.mjs <their license key>
   ```
   Add `--sandbox` for test keys. Then they enter the key on the new Mac.

## "I lost my key"

Kipple's license server emailed it right after the purchase, from daniel@kippleclean.app, subject "Your Kipple
Pro license key": ask them to search for that (and to look in Spam). To send it again, find their membership in
Whop › Users (it starts with `mem_`), then in `server/license`:

```powershell
$s = Read-Host -AsSecureString "Whop webhook secret (ws_...)"
$env:WHOP_WEBHOOK_SECRET = [Net.NetworkCredential]::new("", $s).Password
node resend-key.mjs mem_XXXXXXXX
```

If the server can't find the key or their email, you get a "sent by hand" email saying which.

## A bad update went out

The app checks `https://kippleclean.app/appcast.xml`. To stop the bad version spreading, put the previous release's
`appcast.xml` back (it's attached to every GitHub Release) as `site/appcast.xml` and deploy the site. To fix it
properly, release a new version with a higher number: Sparkle never downgrades.

## Rotating the Whop API key

Create a new key in Whop with all four permissions (`member:basic:read`, `member:manage`, `member:email:read`,
`payment:basic:read`: whop-setup.md section 2 says what each is for; without the last two, key emails and
refunds stop working silently), then in `server/license`:
`wrangler secret put WHOP_API_KEY` (and `--env sandbox` for the sandbox), then delete the old key in Whop.
Nothing in the app changes.

## Is the license server up?

Cloudflare's dashboard shows the Worker's requests and errors. `node check.mjs <server URL> <a test key>` checks
it end to end.
