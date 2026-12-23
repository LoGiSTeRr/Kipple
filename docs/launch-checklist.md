# Launch checklist (Kipple 1.0)

Everything that has to be true before kippleclean.app goes from "Coming soon" to selling. Tick in order.

## Signing: Daniel's own Apple Developer account (decided: it signs every version, for good)

macOS ties Full Disk Access to the signer, so Kipple stays on this one account for life. No Mac is needed:
enrollment, the certificate and the notarization key are made on Apple's websites; the certificate request is
made on the PC with openssl (the private key never leaves it); GitHub's Macs sign and notarize every release.

| What | Value |
|---|---|
| Account holder | Daniel Borodin (Individual, $99/year) |
| Team ID | `TBD__________` (10 characters, after Apple approves the enrollment) |
| Certificate | `Developer ID Application: Daniel Borodin (TBD__________)` |
| Notarization key ID | `TBD_______` (App Store Connect › Users and Access › Integrations › Team Keys, access "Developer") |
| Certificate expires | _TBD (5 years after it's made)_ |

1. Enroll: developer.apple.com/programs/enroll, as an Individual, legal name, own card (1 to 2 days).
2. With Claude: certificate request (openssl on the PC) › upload on developer.apple.com › Certificates ›
   Developer ID Application › download › Claude packages it as a .p12 macOS accepts.
3. App Store Connect API key (Team key, Developer access): download the .p8 (once only), note Key ID and Issuer ID.
4. GitHub secrets (release-setup.md section 3). The release refuses to run, naming every missing one, until they're in.

## Hands-on Mac checks without owning a Mac

Grok Build (formerly Cursor) Premium, $30/month: a macOS cloud agent you can take over by remote desktop.
Download Kipple there like a customer and go through the checks below by hand. Never put the certificate,
keys or other secrets on it. If Full Disk Access can't be switched on in its virtual Mac, that one check needs
any real Mac for ten minutes.

### What to check by hand there (CI can't)

Use the test build now (https://github.com/LoGiSTeRr/Kipple/releases/download/test-build/Kipple-test.dmg; Pro
key KIPPLE-TEST-0000-0000-0000), the signed 1.0.0 on launch day.

- [ ] First open, Welcome, the Full Disk Access step: does it notice the switch by itself and start looking?
- [ ] The jar fills, "How to read your jar" appears under it; Got It hides it for good.
- [ ] Click a pebble, drag one to the Trash, Clean up, Put Back: everything comes back.
- [ ] Empty Trash on a full Trash (Kipple empties it itself now, no Finder permission asked): the window keeps
      responding, and a locked file left behind is named ("1 item still in the Trash"), not a silent failure.
- [ ] A clean that needs the password: macOS's dialog says "Kipple wants to make changes".
- [ ] Kipple opened from Downloads offers to move itself to Applications, then reopens from there.
- [ ] Tidy › Downloads: rename a file and press Return: only the name changes. ⌘Return sorts.
- [ ] Undo in History brings every file back under its old name.
- [ ] Duplicates: the confirmation lists the count and size before anything moves.
- [ ] Talk to Daniel: send a message; the reply you send from Gmail shows up in the app, and a "Daniel replied"
      notification arrives when Kipple is in the background.
- [ ] Talk to Daniel from the Welcome screen ("Questions first?") and from the Full Disk Access step ("Stuck?").
- [ ] Duplicates: "Leave All" on a group keeps every copy of it; the count at the bottom drops.
- [ ] Get Kipple Pro: closes with ✕, Esc and Not now; the key activates.

## Before tagging

- [ ] The support server is deployed with its retry and daily-digest schedule:
      `cd server/support && npx wrangler deploy` (the output lists two cron triggers), and `REPLY_SECRET` is set
      (`npx wrangler secret list` shows it next to RESEND_API_KEY).

- [ ] The secrets above are on GitHub (Settings › Secrets and variables › Actions).
- [ ] `docs/release-notes/1.0.0.md` reads right (it's what the update window and GitHub show).
- [ ] CI is green on main (Build & test).
- [ ] Payments: a test purchase sent the key email; the key activated; the refund turned it off
      (`node check.mjs https://license.kippleclean.app <key>` in server/license before and after).

## Release 1.0.0

```
git tag v1.0.0
git push origin v1.0.0
```

The Release workflow builds, signs, notarizes and staples the app and the DMG, publishes them on GitHub and
writes the update feed (site/appcast.xml). The site stays on "Coming soon": nobody can buy yet.

- [ ] On a Mac that never had Kipple: download from kippleclean.app, open it. No "unidentified developer"
      warning, no "Open Anyway".
- [ ] Full Disk Access step, scan, jar, clean, Put Back, Tidy, Undo: a quick pass.
- [ ] Buy on the site: checkout, key email, Activate in the app.

## Go live (after every box above is ticked)

The site is already in its launched state (switched on 2026-12-21): Buy opens the Whop checkout, and Download
points at `releases/latest/download/Kipple.dmg`, which works once v1.0.0 is released. After the release, run
GitHub › Actions › **Go live** › Run workflow › type `live`. It checks that the release has its DMG and update
feed, then deletes the public test build. CI stops making test builds by itself once a release with Kipple.dmg
exists.

## Prove updates work (before telling anyone)

Updates have never run for real until now. Ship a tiny 1.0.1 right away and watch a 1.0.0 Mac pick it up:

1. Change something small (a word in a screen), write `docs/release-notes/1.0.1.md`.
2. `git tag v1.0.1 && git push origin v1.0.1`.
3. On the Mac with 1.0.0: Kipple › Check for Updates…
   - [ ] The window shows "Kipple 1.0.1 is available" with the notes.
   - [ ] Install Update: Kipple quits, reopens as 1.0.1 by itself.
   - [ ] Still Pro, Full Disk Access still on, History still there.
4. In Settings, switch on "Install updates by themselves" for the next one.

If any box stays empty, don't announce: tell Claude what happened.

## AI analysis (before the release that brings it)

Not part of 1.0. Tick these before tagging the version with AI analysis (docs/ai-analysis.md › Owner setup).

- [ ] **Anthropic API key.** console.anthropic.com › API keys › Create key. Then, on the PC, in `server/license`:
      `npm ci`, `npx wrangler secret put ANTHROPIC_API_KEY` (paste the key), `npm run deploy`.
      `npx wrangler secret list` shows `ANTHROPIC_API_KEY` next to the others (never the value). Until it's set,
      the app says AI analysis isn't available yet and licenses work as before.
- [ ] **Accuracy check, both levels.** From the repo root (PowerShell):
      `$env:ANTHROPIC_API_KEY = "<the key>"; node server/license/ai-eval.mjs quick`, then the same with `deep`. Each must
      pass: no folder that has to be kept may be called removable. It also prints what a run really costs in credits;
      if that's far from 1 (Quick) or 13 (Deep), change the estimates (docs/ai-analysis.md › Server).
- [ ] **Credit packs in Whop.** A second product, "Kipple AI credits", $5, license keys on. Its ID goes in
      `server/license/wrangler.toml` (`WHOP_CREDITS_PRODUCT_ID`), its checkout link in `Kipple/Info.plist`
      (`KippleCreditsPurchaseURL`). Until the link is there, the app hides Buy and says packs aren't available yet.
      Buy one yourself and redeem it. The packs stay off the website.
- [ ] **Own-key help page.** The app links to kippleclean.app/help/own-key: put the video there before the release.
- [ ] **A spend limit** on the Anthropic account (console.anthropic.com › Limits), as a last line of defence.
- [ ] **Privacy page and terms.** Read the "AI analysis" section of site/privacy.html and the AI line in
      site/terms.html next to docs/ai-analysis.md › Privacy: what's sent, where it goes (Kipple's license server,
      then Anthropic), what's kept (the credit ledger only), own-key mode, how to turn it off. If the app or server changed
      what's sent, the page changes first. The site goes live with the release, not before.
- [ ] **By hand, on a Mac with a real Pro key** (the test key can't use it: the server only knows real keys):
      the consent sheet, one Quick and one Deep analysis (the credits drop by about 1 and 13), nothing ticked in "Found by AI analysis",
      "AI analysis: keep" can't be removed, offline it says so without using credits, and an analysis with your own Anthropic key works
      (docs/testing-guide.md › AI analysis).

## Critical fixes later

If an update fixes something serious (anything that could touch the wrong file), put a line
`<!-- critical -->` in its release notes: Sparkle then shows it without "Skip This Version".
