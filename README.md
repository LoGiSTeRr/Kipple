# Kipple

Kipple tells Mac owners what is filling their disk, especially the mysterious "System Data" in Settings, in plain English, and fixes it safely. It also tidies messy folders: it reads files on the Mac, gives them clear names and sorts them into folders, with undo for everything.

- **Free:** scan + explanations for everything it finds; one AI analysis; preview of new names and folders, and the first 10 files sorted; duplicate finder.
- **Pro ($27, once):** one-click cleanup, renaming and sorting any number of files by content, auto-tidy Downloads, duplicate removal, emergency mode, menu bar watcher, AI analysis of big folders Kipple doesn't recognise (300 AI credits included).
- No subscription, no account, no analytics. The only network calls are license checks, update checks, messages sent with Talk to Daniel, and AI analysis (one free on every Mac, more with Pro; nothing is sent until the user says yes and presses the button; it sends a short description of big folders, never file contents).

macOS 14+, universal (Apple Silicon + Intel), Swift 6 + SwiftUI, not sandboxed (Developer ID), hardened runtime.

---

## Project layout

```
project.yml                  XcodeGen spec (the .xcodeproj is generated, never edited or committed)
Kipple/                      The app: SwiftUI views, AppModel, Finder/admin bridge, Sparkle, watcher
  App/KippleApp.swift        Scenes: main window, removal log, settings, menu bar extra
  Model/AppModel.swift       App state, scan/fix flow, license gating, emergency mode
  Model/Services.swift       App names/icons, AppleScript (Finder + admin), Sparkle, growth watcher
  Views/                     Main window, detail/confirm/result sheets, FDA explainer, license, log
KippleCore/                  Swift package with all the logic. No UI. Fully unit-tested.
  Sources/KippleCore/
    Resources/Culprits.json  The list of space hogs (data, not code)
    Culprit.swift            The Culprit model
    Catalog.swift            JSON loader: prefers a downloaded copy, falls back to the bundled one
    Scanner.swift            Concurrent, cancellable scanner
    SizeMeasurer.swift       Real on-disk size, never follows symlinks, skips cloud placeholders
    PathGuard.swift          The "never touch" guard every trashed path must pass
    Fixer.swift              Executes fixes: Trash only, plus a few confirmed built-in actions
    RemovalLog.swift         Log of every removed item, with Put Back
    License.swift            LicenseService protocol + stub
    Growth.swift             Weekly growth alerts for the watcher
    AI/                      AI analysis: unknown-folder finder, redacted digests, client, findings (docs/ai-analysis.md)
  Tests/KippleCoreTests/     Size measurement, catalog loading, protected-path guard, Fixer
server/
  license/                   License server (Cloudflare Worker): license checks and key emails
    ai.js                    AI analysis endpoints: credits, levels, credit packs, and the call to Anthropic's Claude API
    ai-eval.mjs              Accuracy check: runs the real model on labelled folders (ai-eval-cases.json)
  support/                   Talk to Daniel (Cloudflare Worker)
scripts/
  release.sh                 Build → sign → notarize → staple → DMG (local or CI)
  verify-culprits.sh         Read-only check of every culprit path/command on the current Mac
  make_icon.py               Regenerates the placeholder app icon
.github/workflows/
  ci.yml                     Every push: unit tests + unsigned universal build + path verification
  release.yml                Tag v*: signed, notarized DMG on GitHub Releases
```

## Building

### On a Mac

```bash
brew install xcodegen
xcodegen generate
open Kipple.xcodeproj           # or build from the terminal:
xcodebuild -project Kipple.xcodeproj -scheme Kipple -configuration Debug build
swift test --package-path KippleCore
```

Debug builds are ad-hoc signed ("Sign to Run Locally"), so they run without an Apple Developer account.
Re-run `xcodegen generate` whenever you add or remove files.

### From Windows (or any machine without Xcode)

Push to GitHub. `.github/workflows/ci.yml` runs on a macOS runner for every push:

1. `swift test --package-path KippleCore` (unit tests)
2. `xcodegen generate`
3. Unsigned universal Release build with `xcodebuild`
4. Checks the binary contains both `arm64` and `x86_64` and the app is under 20 MB
5. **Screenshots:** a Debug build renders every screen with realistic sample data, light and dark (`KIPPLE_RENDER_SCREENSHOTS`)
6. **Launch smoke test:** starts the app fresh and fails if it crashes or uses CPU while idle (catches SwiftUI update loops)
7. **Real-disk scan:** scans the runner's Mac read-only and reports every culprit, size and timing (`KIPPLE_SCAN_BENCHMARK`)
8. Runs `scripts/verify-culprits.sh` on macOS 15 and 26 runners

Every run pushes its logs and screenshots to the **`ci-logs`** branch, so you don't need the GitHub CLI or the website:

```powershell
git fetch origin ci-logs
git show origin/ci-logs:SUMMARY.md          # pass/fail per step, build errors, failing tests
git show origin/ci-logs:build.log           # full build log
git show origin/ci-logs:benchmark.md        # real-disk scan results
git archive origin/ci-logs screenshots | tar -x -C ./ci-screens   # all screenshots
```

Culprit verification reports land on `ci-verify-macos-15` and `ci-verify-macos-26`.

A run that fails after about 15 minutes with no steps and no new `ci-logs` never started: GitHub had no free Mac ("The job was not acquired by Runner"). Run it again later. An empty commit doesn't start one. `SUMMARY.md` names the commit it tested, so check that it's yours.

## Website (`site/`)

Plain HTML, CSS and JavaScript. No build step, no frameworks, no outside trackers. `site/count.js` counts visits for
our own dashboard at kippleclean.app/admin (`server/admin`), without cookies.

- **Preview:** double-click `site/index.html`, or run `python -m http.server 8765 --directory site` and open http://127.0.0.1:8765.
- **Try-it demo:** the "Try it right here" section is a clickable copy of the app (Make room / Make order) with sample data.
- **Culprit list:** `site/culprits.js` is generated from the app's `Culprits.json` by `scripts/build-site-data.sh`. CI fails if you forget to run it.
- **Links:** set `CONFIG.buyURL` and `CONFIG.downloadURL` at the top of `site/main.js` when the store and the DMG are live.
- **Hosting:** Cloudflare Pages or Vercel, both free with private repos. Connect the repo, set the output directory to `site`, and leave the build command empty.

## Safety design

These rules are enforced in code (`KippleCore`) and covered by tests.

| Rule | Where |
|---|---|
| Never delete permanently: files go through `FileManager.trashItem` (or Finder, when a password is needed) | `Fixer.trash` |
| Exceptions with no files (Time Machine snapshots, Docker prune, simulators, Empty Trash) need a confirmation sheet that says exactly what happens | `FixKind.action` + `confirmation` text, `FixConfirmationView` |
| Confirmation lists every top-level item and its size before any fix | `FixConfirmationView` |
| Never touch Photos library, Messages, Mail database, Keychains, `/System`, or anything outside known culprit paths. A hostile or buggy catalog can't override this. | `PathGuard` (+ `CatalogLoader.validate` rejects such catalogs) |
| Photos and Messages are guide-only | `risk: guideOnly`, `fix: guide` |
| Admin rights only for a specific fix, with an explanation first | `needsAdmin` + `adminReason`; macOS shows its own password dialog via AppleScript |
| Full Disk Access explained before opening System Settings; app works without it | `FullDiskAccessView`; FDA-only culprits are skipped (never probed) without it |
| Log of every removed item (path, size, date), viewable, with Put Back | `RemovalLog`, Window › Removal Log |
| Built-in actions are a fixed list in code: a downloaded catalog can never run arbitrary commands | `FixAction` enum |
| AI analysis never removes or pre-selects anything: its findings are never ticked, never part of "Clean up safe items" or emergency mode. Only "rebuildable" or "not needed" with high or medium confidence can be removed; everything else is guide-only. Answers for folders that weren't asked about are ignored | `AIFindings.build` (`isSuggested == false`) |
| PathGuard still decides for AI findings: their allow-list is the exact folders that were analyzed, nothing above or beside them. Protected areas stay denied whatever the AI says, and folders in them are never sent | `AIFindings` culprits + `PathGuard`, `UnknownSpaceFinder` |
| A failed AI analysis (offline, server trouble, the AI declined) costs no credits, and neither does "nothing to analyze" | `server/license/ai.js` (credits are reserved first and given back on failure); with nothing to analyze the app never calls the server |

## Adding a new culprit

Edit `KippleCore/Sources/KippleCore/Resources/Culprits.json`, bump `catalogVersion`, then push. CI checks the JSON in `CatalogTests` and the path on real Macs with `verify-culprits.sh`.

```json
{
  "id": "spotify-cache",
  "name": "Spotify offline songs",
  "category": "appData",
  "symbol": "music.note",
  "summary": "Songs Spotify downloaded for offline listening.",
  "explanation": "Spotify keeps downloaded songs here. Removing them is safe; Spotify downloads them again when you play them.",
  "risk": "safe",
  "fix": "trash",
  "detector": "paths",
  "itemize": "whole",
  "paths": ["~/Library/Application Support/Spotify/PersistentCache"],
  "pathLabels": { "~/Library/Application Support/Spotify/PersistentCache": "Offline songs" },
  "needsFullDiskAccess": false,
  "needsAdmin": false,
  "minimumBytes": 100000000,
  "verification": "Checked on macOS 15.2, Spotify 1.2.50"
}
```

| Field | Meaning |
|---|---|
| `id` | Unique, stable. Used in logs and growth history. |
| `category` | `developer`, `caches`, `appData`, `backups`, `aiModels`, `games`, `cloud`, `leftovers`, `photosAndMessages`, `system`. Groups the donut chart. |
| `symbol` | SF Symbol name (falls back to a folder if it doesn't exist on the user's macOS). |
| `summary` / `explanation` | One line for the list / full explanation for the detail sheet. Plain English, no jargon. |
| `risk` | `safe` (one-click), `review` (user picks items), `guideOnly` (instructions only). |
| `fix` | `trash`, `action` (needs `action` + `confirmation`), or `guide` (needs `guideSteps`). |
| `action` | One of the built-ins: `emptyTrash`, `simctlDeleteUnavailable`, `simctlDeleteRuntimes`, `tmutilDeleteSnapshots`, `dockerPrune`. |
| `detector` | `paths` (most culprits), or a special one: `appCaches`, `iosBackups`, `leftovers`, `cloudStorage`, `unavailableSimulators`, `simulatorRuntimes`, `timeMachineSnapshots`. |
| `itemize` | `whole`: each path is one item. `children`: each child of the path is one item. |
| `paths` | `~` is home. `*` is allowed only in the last component. Paths claimed by one culprit are never counted again by another (e.g. Homebrew's cache isn't double-counted in App caches). |
| `excludePaths` | Never list these (glob in the last component). |
| `guideSteps` | Numbered steps shown in the detail sheet. Optional for non-guide culprits. |
| `needsFullDiskAccess` | Skipped entirely without FDA (some locations would make macOS show a prompt). |
| `needsAdmin` + `adminReason` | Items are trashed through Finder, which asks for the password. `adminReason` is shown first. |
| `minimumBytes` | Hide the culprit when it's smaller than this. |

A culprit that needs code (a new detector or action) needs a new app version. Older apps skip culprits they don't understand instead of failing.

### Downloaded culprit lists

`CatalogLoader.loadDefault()` prefers `~/Library/Application Support/Kipple/Culprits.json` when it's valid, uses the supported `schemaVersion`, and has a `catalogVersion` ≥ the bundled one. Otherwise it uses the bundled file. `RemoteCatalogUpdater(remoteURL:).refresh()` downloads, validates and saves a new list. It isn't called anywhere yet. Wire it up when the website is ready. Consider signing the file, and remember the promise about network calls: license and update checks, Talk to Daniel, and AI analysis only when the user asks for it.

## Licensing

`LicenseService` (in `KippleCore/License.swift`) is the integration point. `StubLicenseService` accepts any key shaped like `KIPPLE-XXXX-XXXX-XXXX-XXXX` and makes no network calls.

> ⚠️ Replace the stub before shipping, or anyone can unlock Pro. Implement `LicenseService` against your payment provider (Paddle, Lemon Squeezy, Gumroad…) and swap it in `AppModel.license`. Set `KipplePurchaseURL` in `Kipple/Info.plist`.

## AI analysis

One free analysis on every Mac, then Pro. Off until the user turns it on. Paid with AI credits (300 included per license, 1 credit = $0.01 of Anthropic list price; $5 packs of 300 in the app) at two levels, Quick and Deep, or with the user's own Anthropic API key. One button on the Storage screen finds the big folders the catalog doesn't explain (up to 20), sends a short description of each (path with the home folder and user name hidden, size, file types, dates, up to 8 file names, well-known project files; never file contents) through the license server to Anthropic's Claude API, and shows the answers in the jar as "Found by AI analysis" (review, nothing pre-selected) and "AI analysis: keep" (guide only). The license server keeps only the license's credit ledger.

The contract (what's sent and never sent, the wire format, the safety rules, the KippleCore API) is **[docs/ai-analysis.md](docs/ai-analysis.md)**. Change it first when the feature changes.

Owner setup, in `server/license`:

```bash
npm ci                                       # the Worker's one dependency, @anthropic-ai/sdk
npx wrangler secret put ANTHROPIC_API_KEY    # an Anthropic API key from console.anthropic.com
npm run deploy
```

Optional `[vars]` in `wrangler.toml`: the level models, efforts, estimates and reserves (`AI_QUICK_*`, `AI_DEEP_*`), `AI_INCLUDED_CREDITS`, `AI_PACK_CREDITS`, `AI_DAILY_LIMIT`, and `WHOP_CREDITS_PRODUCT_ID` for credit packs (server/license/README.md). Before launch, and before changing a model, run the accuracy check from the repo root: `ANTHROPIC_API_KEY=… node server/license/ai-eval.mjs quick` (and `deep`). It runs the real model on the labelled folders in `server/license/ai-eval-cases.json` and fails if any folder that must be kept is called removable. Without `ANTHROPIC_API_KEY` the AI endpoints answer `not_configured`, the app says AI analysis isn't available yet, and licenses work as before.

## Releasing

Step by step, including signing with someone else's Developer account and notarizing with an App Store Connect API key: **[docs/release-setup.md](docs/release-setup.md)**. The release accepts either an API key (`APPLE_API_KEY_P8_BASE64`, `APPLE_API_KEY_ID`, `APPLE_API_ISSUER_ID`) or the Apple ID secrets below.

### 1. One-time setup

1. **Developer ID certificate.** In your Apple Developer account, create a *Developer ID Application* certificate. Install it in Keychain Access, then export it (certificate + private key) as a `.p12` with a password.
2. **App-specific password.** At [account.apple.com](https://account.apple.com) › Sign-In and Security › App-Specific Passwords, create one for notarization.
3. **Sparkle keys** (done 15 Dec 2026: the public key is in Info.plist; don't make new ones, or existing copies can't update). They were made with `node scripts/sparkle-keys.mjs`. It writes the **private** key to `~/kipple-secrets/sparkle-private-key.txt` (outside the repo; back it up: a lost key means existing copies can't update) and prints the **public** key for `Kipple/Info.plist` › `SUPublicEDKey`. CI checks on every push that Sparkle's own `sign_update` accepts keys made this way. Updates stay off until the public key is set.
4. **License server and checkout**: [docs/whop-setup.md](docs/whop-setup.md). A release refuses to build while `KippleLicenseServer` is empty, since it could never unlock Pro.

### 2. GitHub secrets

Repository › Settings › Secrets and variables › Actions › New repository secret:

| Secret | What to put in it |
|---|---|
| `MACOS_CERTIFICATE_P12_BASE64` | The `.p12` as base64. Mac: `base64 -i DeveloperID.p12 \| pbcopy`. Windows: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("DeveloperID.p12")) \| Set-Clipboard` |
| `MACOS_CERTIFICATE_PASSWORD` | The password you chose when exporting the `.p12` |
| `DEVELOPER_ID_APPLICATION` | The full identity name, e.g. `Developer ID Application: Jane Doe (ABCDE12345)` |
| `APPLE_TEAM_ID` | Your 10-character Team ID, e.g. `ABCDE12345` |
| `APPLE_ID` | The Apple ID email used for notarization |
| `APPLE_APP_SPECIFIC_PASSWORD` | The app-specific password from step 1.2 |
| `SPARKLE_ED_PRIVATE_KEY` | The contents of `~/kipple-secrets/sparkle-private-key.txt` (step 1.3). Signs the update feed. |

The temporary keychain password is generated during the run, so it isn't a secret.

### 3. Ship it

```bash
git tag v1.0.0
git push origin v1.0.0
```

`release.yml` first checks that every secret and setting is in place (and names what's missing), runs the tests, then `scripts/release.sh`: it archives a universal build, exports with Developer ID, notarizes and staples the app, builds a DMG, signs, notarizes and staples the DMG. Then it:

- publishes a GitHub Release with `Kipple-<version>.dmg`, `Kipple.dmg` (the same file under a fixed name) and `appcast.xml`;
- commits the new `site/appcast.xml` to main, which is the feed the app checks (`SUFeedURL`, `https://kippleclean.app/appcast.xml`) once the site is deployed.

The site's Download button can point at `https://github.com/LoGiSTeRr/Kipple/releases/latest/download/Kipple.dmg` (`site/config.js`), which is always the newest release. To serve DMGs from somewhere else, set the repository variable `DOWNLOAD_BASE_URL`.

### Early versions

Before Apple signs the app, early versions (below 1.0.0) come from the branch `early-dmg`:
`.github/workflows/early-dmg.yml` says how, and holds the version. Write `docs/release-notes/early-<version>.md` first.
Kipple can't install an unsigned version by itself, so once the new one is out, tell the people who have the one
before it. Kipple then shows the notes with a "Learn More…" button that opens the site:

```sh
node scripts/make-appcast.mjs --link 0.9.4 904 https://kippleclean.app/ site/appcast.xml docs/release-notes/early-0.9.4.md
```

The signed release writes the real feed over it.

### Releasing from your own Mac

```bash
# once: store notarization credentials in your login keychain
xcrun notarytool store-credentials kipple-notary \
  --apple-id you@example.com --team-id ABCDE12345 --password <app-specific-password>

export DEVELOPER_ID_APPLICATION="Developer ID Application: Jane Doe (ABCDE12345)"
export APPLE_TEAM_ID=ABCDE12345
export NOTARY_KEYCHAIN_PROFILE=kipple-notary
scripts/release.sh 1.0.0
# → build/Kipple-1.0.0.dmg
```

`SKIP_NOTARIZE=1 scripts/release.sh 1.0.0` signs without notarizing, for a quick check.

## Verifying culprit paths

```bash
scripts/verify-culprits.sh > report.md
```

It's read-only. For each culprit path it reports whether the path exists, whether it's readable (Full Disk Access), the owner, whether the current user could move it to the Trash, and its size. It also checks the helper commands (`simctl`, `tmutil`, Docker). Run it on real Macs, both with and without Full Disk Access for Terminal, before changing `Culprits.json`. See [docs/culprit-verification.md](docs/culprit-verification.md) for the current status.
