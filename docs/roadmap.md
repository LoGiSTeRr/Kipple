# Kipple roadmap

Status as of 11 December 2026. The website is finished: demo, sections, phone/tablet layouts and QA.
The Mac app works and passes CI, but still has the old look and flow.

## Phase 1: make the app match the landing-page demo (built; final checks running)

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

## Phase 3: release wiring (once Phase 2 exists)

1. Sparkle signing keys and an update feed hosted next to the site.
2. Whop license check: done in code. `WhopLicenseService` (app) talks to Kipple's own license server, a
   Cloudflare Worker in `server/license` that holds the Whop API key (Whop: never ship it in the app). Keys bind to
   one Mac; weekly re-check, 30 days offline grace; releases without a server stay Free. Remaining: create the
   product and API key, deploy the Worker, put its URL in Info.plist, and confirm against Whop's sandbox
   (owner checklist: `docs/whop-setup.md`; only Kipple Pro's product ID unlocks, `check.mjs` tests a deployed server, `release.mjs` frees stuck keys).
3. Site: put the Whop checkout link and the DMG link in site/config.js (the home page and /buy, which the app opens, both read it). Privacy page: done (site/privacy.html). Help is the FAQ; Contact is hello@kipple.app (needs the domain).
4. A signed, notarized .dmg built in CI.
5. Safari/iPhone check of the site, and a social preview image.

## Phase 4: launch

- A screen recording of the real app, for the hero and Product Hunt.
- Final copy and claims check ("29 space hogs", "24 kinds of file").
- A short privacy policy and terms.
