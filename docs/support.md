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

## AI analysis

Every Mac gets one free analysis (since 0.9.4), more are part of Pro. Off until the customer says yes. Every license comes with 300 AI credits, once (900 on the family plan,
shared by its Macs): about 1 credit for a Quick analysis, about 13 for a Deep one. More credits are sold inside the app
($5 for 300), or the customer uses their own Anthropic API key. It sends a short description of up to 20 big folders
through the license server to Anthropic's Claude API, never file contents; the server keeps only the license's credit
ledger and never logs the descriptions. Details: docs/ai-analysis.md; what customers are
told: kippleclean.app/privacy#ai-analysis.

- *"I've used my AI credits."* "You can add 300 more for $5 (press AI analysis and choose Add credits), use your own
  Anthropic key in Settings › AI analysis, or carry on without AI: scans, the list of folders Kipple doesn't recognise
  and cleaning don't need credits. An analysis that failed (offline, server trouble, the AI declined) was never
  charged." To give credits back or refund a pack by hand: server/license/README.md.
- *"My credits code doesn't work."* "Copy the whole code from the email, then paste it into Settings › AI analysis ›
  Redeem a Code." *Already used for another license* means exactly that: a code works once. Check the purchase in Whop.
- *"My Anthropic key doesn't work."* "Copy it again from console.anthropic.com › API keys, and check that the account
  has credit. The key stays in your Mac's Keychain; we never see it, so we can't look it up."
- *"AI analysis isn't available."* Check in order: they have Pro (Free has one analysis per Mac); they're online; the key is
  active and on this Mac (the same fixes as "My key says it's in use on another Mac"; a refunded key stops it too);
  the server has its Anthropic key (`npx wrangler secret list` in `server/license` shows `ANTHROPIC_API_KEY`;
  without it the app says AI analysis isn't available yet). Test builds' test key can't use it.
- *"Can I turn it off?"* "Yes: Settings › AI analysis. It was off until you turned it on, and even when it's on it
  sends folder descriptions only when you press the button. Nothing it found is removed unless you tick it, and then it goes to
  the Trash, so Put Back works."
- *"Why does it say Kipple keeps this?"* "Kipple looked inside that folder itself and found something worth keeping, like
  a photo library, keys, emails, a virtual machine, code that isn't uploaded anywhere, or mostly your own files. The
  line under it says which. You can still remove it yourself in Finder."
- *"Why doesn't Select all tick everything?"* "Folders with an orange note, for example one that syncs with your other
  devices, need a tick of their own, so you read the note first."
- *"It cost credits but I got no answer."* "Open AI analysis once more: Kipple tells the server about answers that never
  arrived, and the credits come back." Still missing: `npm run credits` in server/license shows the last 20 changes.
- *"AI analysis called something safe that isn't."* "Thank you, that's exactly what I need to hear. Nothing is
  removed unless you tick it; if you did, Put Back in Kipple (or Window › Removal Log) brings it back." Ask which
  folder and what it said, then add the case to `server/license/ai-eval-cases.json` so `ai-eval.mjs` catches it.

## Talk to Daniel (in-app messages)

How it works, in one line: a message from the app arrives in Gmail as "Kipple · <first words>"; reply to that email
and the answer appears in the person's app (and in their inbox, if they left an address). Details, logs and
setup: server/support/README.md.

- **Write above the quoted text.** Replies below the quote work too, but a reply that's only the quote isn't posted:
  you get a "your reply wasn't posted" note instead, and can answer that.
- **Attachments** they email are forwarded to you separately; they don't appear in the app.
- **Waiting too long?** Every morning (07:00 UTC) a digest lists conversations whose last message is theirs and over
  a day old. A notification that failed to reach you is retried every 10 minutes and flagged in the digest.
- **Logs:** Cloudflare › Workers › kipple-support › Logs. They never contain message text or addresses.
- **Delete a conversation** (they asked, or spam): the id is the part after `reply+` in the reply address, before
  the dot. `cd server/support && npx wrangler kv key delete --binding THREADS <id> --remote`.

Answers that come up often:

- *"Kipple can't see everything."* "Open System Settings › Privacy & Security › Full Disk Access and switch Kipple
  off and on again (after an update macOS sometimes needs that), then quit and reopen Kipple."
- *"Where did my files go?"* "Everything Kipple cleans goes to the Trash first: click Put Back in Kipple, or open the
  Trash and choose Put Back. Window › Removal Log shows exactly what moved where."
- *"Tidy renamed my file."* "History in the sidebar › Undo puts it back under its old name and place."
- *"My key doesn't arrive."* Check Whop for the membership, then `node resend-key.mjs` (see "I lost my key").
- *"It asks for my password."* "Only for the few items marked with a key, in folders macOS protects. The dialog is
  macOS's own; you can skip those items."
