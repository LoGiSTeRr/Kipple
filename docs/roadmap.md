# Kipple roadmap

Status as of 14 December 2026. The website is finished: demo, sections, phone/tablet layouts and QA.
The Mac app matches the landing-page demo and passes CI (unit, flow and screenshot tests on a real Mac runner).

## Phase 1: make the app match the landing-page demo (done)

1. Design system: done. Paper palette, teal accent (also the system accent colour), oak shelf, ink buttons, warm
   cards. Headings use the site's own Shippori Mincho (bundled, OFL). Body text stays in Apple's system font: the
   site's Inter was designed to look like it, and macOS controls draw in it anyway.
2. Storage is the jar: done. Real pebbles from the scan with app-icon stickers, deterministic physics, scan reveal,
   Clean up turns pebbles to dust into the Trash after the sheet closes, drag a pebble to the Trash (review items open
   their list with the pebble's items ticked), Put Back undo, the Trash shown as the bin (measured, re-measured,
   Empty Trash), compact layout for narrow windows, keyboard and VoiceOver, Reduce Motion.
3. Tidy is the desk: done. Real files with QuickLook thumbnails (never downloading iCloud-only files), a seeded mess,
   folders on the shelf in the site's colours, rename-on-lift, flights into folders with papers peeking out, files
   Kipple isn't sure about stay on the desk, Undo re-reads the folder, compact desk for narrow windows.
4. Duplicates, History, the menu bar watcher, welcome, sheets and the Removal Log restyled: done.
5. Verification: unit tests (physics, pebble mapping, Trash, removal and restore, licensing), about 40 screenshots
   in light and dark, filmstrips of the motion, and flow tests that run the real clean, Put Back, sort and Undo on
   real files in a throwaway folder on every push.

## Phase 2: things the owner sets up (these gate the release)

1. Apple Developer Program ($99/year): Developer ID certificate and notarization credentials, added as GitHub secrets for release.yml.
2. A real Mac session for hands-on testing: a borrowed Mac, a cloud Mac, or a few testers.
3. Payments: **Whop**. It issues license keys; Kipple validates them and unlocks Pro.
4. A domain, plus static hosting for site/ (Cloudflare Pages or Netlify).

## Phase 3: release wiring (built; each item waits only on the owner's accounts)

1. Updates (Sparkle): done in code. `node scripts/sparkle-keys.mjs` makes the keys on Windows (CI proves Sparkle's
   `sign_update` accepts them). Each release writes the appcast itself and commits it to `site/appcast.xml`.
   Keys made 15 Dec: the public key is in Info.plist; the private key is on the owner's PC
   (`~/kipple-secrets/sparkle-private-key.txt`). Remaining: back it up, and add it as the `SPARKLE_ED_PRIVATE_KEY` secret.
2. Whop license check: done in code. `WhopLicenseService` (app) talks to Kipple's own license server, a
   Cloudflare Worker in `server/license` that holds the Whop API key (Whop: never ship it in the app). Keys bind to
   one Mac; weekly re-check, 30 days offline grace; releases without a server stay Free; only Kipple Pro's own
   product unlocks. Remaining: the owner checklist in `docs/whop-setup.md` (product, API key, one secret), then I
   deploy, check with `check.mjs` against the sandbox, and fill in `KippleLicenseServer`. `release.mjs` frees stuck keys.
3. Site: done apart from the links. The Whop checkout and the DMG go in `site/config.js` (the home page and /buy,
   which the app opens, both read it); after the first release the DMG link is
   `https://github.com/LoGiSTeRr/Kipple/releases/latest/download/Kipple.dmg`. Privacy page, share card
   (`assets/og.png`) and share tags: done. Help is the FAQ; Contact is hello@kippleclean.app (needs the domain).
4. A signed, notarized DMG built in CI: done in code (`release.yml`; a preflight names any missing secret or setting).
   Remaining: the Apple Developer account and its secrets (README › Releasing).
5. Safari/iPhone check of the site.

## Phase 4: launch

- A screen recording of the real app, for the hero and Product Hunt.
- Claims check: done 14 Dec (29 space hogs, 24 kinds of file and 3 ways match the code; "never deletes for good" and "100% of changes undoable" corrected: Time Machine snapshots, old simulators and Docker leftovers can only go for good, behind their own amber confirmation).
- Privacy page and terms: drafted (site/privacy.html, site/terms.html). Have a lawyer glance at the terms before launch.
