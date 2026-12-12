# Kipple roadmap

Status as of 11 December 2026. The website is finished: demo, sections, phone/tablet layouts and QA.
The Mac app works and passes CI, but still has the old look and flow.

## Phase 1: make the app match the landing-page demo (in progress)

1. Design system: paper palette, Shippori Mincho and Inter bundled (both OFL), teal accent, oak shelf.
2. Storage screen is the jar:
   - Pebble physics ported from the site to Swift.
   - Every space hog the scan finds is a pebble; Apps, Documents and Photos are measured too.
   - Stickers use the real app icons from the Mac.
   - Scan reveal, then "Free up" turns safe pebbles to dust into the Trash. Pebbles can also be dragged to the Trash, and everything can be undone.
3. Tidy screen is the desk:
   - The real Downloads files, with thumbnails from macOS's preview generator (QuickLook).
   - Folders on the shelf, rename-on-lift, papers peeking out of the folders, undo.
4. Duplicates, History, the menu bar watcher and the welcome / Full Disk Access screen restyled to match.
5. Every screen verified through CI screenshots, plus tests for the physics and the data mapping.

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
   (steps in `server/license/README.md`).
3. Site: point the Buy and Download buttons at Whop and the download (`CONFIG` in site/main.js); real Help, Privacy and Contact pages.
4. A signed, notarized .dmg built in CI.
5. Safari/iPhone check of the site, and a social preview image.

## Phase 4: launch

- A screen recording of the real app, for the hero and Product Hunt.
- Final copy and claims check ("29 space hogs", "24 kinds of file").
- A short privacy policy and terms.
