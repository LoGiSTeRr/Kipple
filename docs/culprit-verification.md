# Culprit verification status

Kipple was written on a Windows PC, so no path could be checked on a real Mac while it was being written.
Each culprit below is marked with where its information comes from. `scripts/verify-culprits.sh` runs in CI on
GitHub's macOS 14/15/26 runners (see the job summary of each CI run). Those are clean machines with Xcode but
no personal data, so they confirm commands and permissions, not typical sizes. **Run the script on your own Mac
before launch**, once without and once with Full Disk Access for Terminal.

Legend: **FDA** = needs Full Disk Access to read · **Admin** = needs an administrator password to remove.

| Culprit | Path / command | FDA | Admin | Confidence | Notes |
|---|---|---|---|---|---|
| Xcode build files | `~/Library/Developer/Xcode/DerivedData` | no | no | High | Unchanged for many Xcode versions. |
| Device support | `~/Library/Developer/Xcode/iOS DeviceSupport` (+ watchOS/tvOS/visionOS) | no | no | High | iOS 17+ devices still create entries here; the other platforms were added defensively. |
| Xcode archives | `~/Library/Developer/Xcode/Archives/<day>/<app>.xcarchive` | no | no | High | Added (not in the original list). Review-only: Apple asks developers to keep the archive of every build they distribute, and App Store Connect has no dSYMs to download for builds made with Xcode 14 or later. Listed by archive, so the app's name shows. One put straight into Archives, not into a day's folder, is left alone. |
| Simulator caches | `~/Library/Developer/CoreSimulator/Caches` | no | no | Medium | Added. dyld caches for simulators, Xcode 14+. |
| Broken simulators | `simctl delete unavailable` | no | no | High | Calls `simctl` directly from `xcode-select -p`. Never `xcrun`, which would pop up the "install developer tools" dialog on Macs without them. Needs full Xcode. |
| Simulator runtimes | `simctl runtime list -j` / `simctl runtime delete <id>` | no | no | Medium | Xcode 14+. Runtimes live as disk images under `/Library/Developer/CoreSimulator`. The JSON field names (`identifier`, `runtimeIdentifier`, `sizeBytes`, `deletable`) are checked by CI. |
| App caches | `~/Library/Caches/*` | partly | no | High | Some `com.apple.*` folders are TCC-protected; all `com.apple.*` are excluded on purpose. Caches claimed by other culprits (Homebrew, pip, Yarn, pnpm) are not double-counted. |
| Logs | `~/Library/Logs/*` | no | no | High | |
| Adobe media cache | `~/Library/Application Support/Adobe/Common/Media Cache Files`, `…/Media Cache`, `…/Peak Files` | no | no | High | Default location; users can move it inside Premiere. |
| Homebrew | `~/Library/Caches/Homebrew` | no | no | High | |
| npm | `~/.npm/_cacache`, `~/.npm/_npx` | no | no | High / Medium | **Changed from spec:** only `_cacache` and npx's `_npx`, not all of `~/.npm`. |
| pnpm | `~/Library/Caches/pnpm` | no | no | Medium | Only the cache. The store `~/Library/pnpm/store` is shown with uv's cache and never moved (2026-12-25): tools installed with `pnpm add -g` are links into `{storeDir}/links` ([pnpm's docs](https://pnpm.io/global-packages)), so without it they stop working. `pnpm store prune` is the safe way. |
| Yarn | `~/Library/Caches/Yarn` | no | no | High | Classic. Berry's `~/.yarn/berry/cache` is **not** included: Plug'n'Play projects read their packages from it, so removing it breaks them until `yarn install`. |
| pip | `~/Library/Caches/pip` | no | no | High | |
| Gradle | `~/.gradle/caches`, `~/.gradle/wrapper/dists` | no | no | High | |
| Bun, uv | `~/.bun/install/cache`, `~/.cache/uv` | no | no | Medium | Documented defaults (uv uses `~/.cache/uv` on macOS too). Both can share files with projects (copy-on-write clones). |
| Cargo, Dart, pre-commit | `~/.cargo/registry`, `~/.cargo/git`, `~/.pub-cache/hosted`, `~/.cache/pre-commit` | no | no | Medium | Only downloads: never `~/.cargo/bin` or Dart's globally activated tools. |
| Test browsers | `~/Library/Caches/ms-playwright`, `~/Library/Caches/Cypress`, `~/.cache/puppeteer/{chrome,chrome-headless-shell,firefox}` | no | no | Medium | Review, one item per browser version. Still excluded from App caches. |
| JetBrains caches | `~/Library/Caches/JetBrains/*` | no | no | Medium | Review, one item per product and version. The current version's folder holds Local History (said in the explanation). |
| Xcode extras | `~/Library/Developer/Xcode/UserData/Previews`, `~/Library/Developer/XCTestDevices`, `~/Library/Developer/Xcode/DocumentationCache` | no | no | Medium | Safe: all recreated by Xcode. |
| Android system images | `~/Library/Android/sdk/system-images/*` | no | no | Medium | Review. Emulators (`~/.android/avd`) are not listed: removing one by hand leaves a broken entry in Android Studio. |
| Go module cache | `~/go/pkg/mod` | no | – | Medium | **Guide-only**: Go makes the files read-only, so it points to `go clean -modcache`. |
| Spotify storage | `~/Library/Application Support/Spotify/PersistentCache` | no | no | Medium | Review (offline downloads come back only when downloaded again). |
| Installers in Downloads | `~/Downloads/*.dmg`, `*.pkg`, `*.xip` | **yes** | no | High | Review, never ticked. Without Full Disk Access the glob isn't even expanded (listing Downloads would prompt). |
| macOS installers | `/Applications/Install macOS *.app` | no | usually no | High | Admin users can trash from /Applications; standard users get a friendly error. |
| Trash | `~/.Trash` | **yes** | no | High | Emptied by Finder (Apple Events permission prompt the first time). |
| Aerial videos | `/Library/Application Support/com.apple.idleassetsd/Customer/4K*/*` | no | **yes** | Medium | macOS 14+. Files are owned by a system user, so Kipple trashes them through Finder, which asks for the password. CI prints the folder listing. |
| iPhone/iPad backups | `~/Library/Application Support/MobileSync/Backup` | **yes** | no | High | Device name/date from each backup's `Info.plist`. |
| WhatsApp media | `~/Library/Group Containers/group.net.whatsapp.WhatsApp.shared/Message/Media` | **yes** | no | Medium | macOS 15 prompts when an app reads another app's group container, so this is only checked with FDA. |
| Mail Downloads | `~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads` | **yes** | no | High | The only part of Mail's container Kipple may touch. |
| Ollama | `~/.ollama/models` | no | no | High | Whole folder only (models share blobs). |
| LM Studio | `~/.lmstudio/models`, `~/.cache/lm-studio/models` | no | no | Medium | Uses the second one if it exists already, also after updates. |
| Hugging Face | `~/.cache/huggingface/hub` | no | no | High | Whole folder only (since huggingface_hub 1.32 models share files in `blobs`). |
| Docker | `~/Library/Containers/com.docker.docker/Data/vms` + `docker system prune` | maybe | no | Medium | Docker Desktop isn't sandboxed; whether macOS 14+ shows an App Data prompt for this folder needs a real-Mac check. |
| Claude's virtual computer | `~/Library/Application Support/Claude/vm_bundles` | no | no | Medium | Explained only: Claude's own menu removes it. Menu names not checked on our own Mac. |
| Steam | `~/Library/Application Support/Steam/steamapps/common/*` | no | no | High | |
| Build files in code projects | code: `ProjectBuildFiles` (searches the home folder) | Desktop/Documents/Downloads: **yes** | no | Heuristic (tested on fixtures) | See "Detectors that search" below. |
| App caches in Application Support | code: `AppSupportCaches`, root `~/Library/Application Support` | no | no | Heuristic (tested on fixtures) | Safe. See below. |
| Apps not opened in months | code: `UnusedApps`, roots `/Applications`, `~/Applications` | no | sometimes | Medium | Review, never ticked. Trashed through Finder, which asks for a password only for apps installed for all users. |
| Leftovers | `~/Library/Application Support/*`, `~/Library/Containers/*` | Containers: **yes** | no | Heuristic | Only bundle-ID-named folders, not Apple's, matching no installed app, unchanged for 90+ days. Containers are only checked with FDA. |
| Time Machine snapshots | `tmutil listlocalsnapshots /`, `tmutil deletelocalsnapshots <date>` | no | **yes (assumed)** | Medium | Listing works without admin. CI runs a harmless delete of a nonexistent date *without* sudo to confirm whether admin is required. macOS doesn't report sizes. |
| Cloud folders | `~/Library/CloudStorage/*`, `~/Library/Mobile Documents` | **yes** | – | High | Guide-only. Measures on-Mac vs cloud-only; never descends into dataless folders (that would trigger downloads). |
| Photos library | `~/Pictures/*.photoslibrary` | **yes** | – | High | Guide-only. Never touched (also hard-blocked in `PathGuard`). |
| Messages attachments | `~/Library/Messages/Attachments` | **yes** | – | High | Guide-only. |
| Apple Intelligence | `/System/Library/AssetsV2/com_apple_MobileAsset_UAF_FM_GenerativeModels` | ? | – | **Low** | Folder name not verified; CI lists matching `AssetsV2` folders. Hidden if missing. |
| Spotlight index | `/System/Volumes/Data/.Spotlight-V100` | root only | – | High | Shown as "macOS keeps this private". |
| Swap & sleep image | `/System/Volumes/VM` | ? | – | Medium | Guide-only. |
| Icon cache | `/Library/Caches/com.apple.iconservices.store` | root only | – | Medium | Guide-only. |

## Detectors that search

Three culprits find their items with code instead of fixed paths. Their `paths` are where they look, not folders they
claim. PathGuard allows an item only if it is exactly as deep as the detector's pattern and still passes the
detector's own test at the moment of the fix (not just at scan time). Items they find are left out of every other
measurement (Apps, Your files, a leftover folder around a cache), so nothing is counted twice.

| Detector | What counts | Never |
|---|---|---|
| `projectBuildFiles` | `node_modules` (package.json beside it), `.next`, `.next-stale-*`, `.nuxt`, `.svelte-kit`, `.turbo`, `.parcel-cache`, `.vite`, `.expo`, `.angular` (package.json beside), Remotion `out/bundle-*` (holds `bundle.js`/`*.bundle.js`, project depends on `remotion` or `@remotion/*`), Rust `target` (Cargo.toml + Cargo's own files inside), `.venv`/`venv` (holds pyvenv.cfg), `Pods` (Podfile), `.build` (Package.swift), project-local `DerivedData` (Xcode project + Build/Index folders), `.dart_tool` (pubspec.yaml), `.gradle` and `build` (Gradle file beside). Projects 1 to 6 folders below home; ticked when the project hasn't changed in 30 days. | Generic `dist`/`build`/`out`; the home folder itself as a project; ~/Library, ~/Applications, hidden folders, packages, media libraries, cloud-only folders, Python/conda environments, claimed paths; Desktop/Documents/Downloads without Full Disk Access. `__pycache__` isn't listed (tiny and scattered). |
| `appSupportCaches` | `Cache`, `Code Cache`, `GPUCache`, `Dawn*Cache`, `GrShaderCache`, `ShaderCache`, `component_crx_cache`, `CachedData`, `CachedExtensionVSIXs`, `Service Worker/CacheStorage`, `Service Worker/ScriptCache`, `Crashpad/completed`, `Crashpad/pending`: in an app folder, one level below it, or in `Partitions`/`DesktopProfile`/`Profiles` one more level down, and only beside other Chromium profile files (Local Storage, Code Cache, GPUCache, Cookies…). | Browsers (Google, Chromium, Brave, Edge, Arc, Firefox, Vivaldi, Opera, Yandex, and any app with a `Login Data` file), Apple's folders, Kipple, protected areas, anything else in an app's folder. |
| `unusedApps` | `.app` bundles in `/Applications` or `~/Applications` (and one vendor folder down) whose Spotlight `kMDItemLastUsedDate` is more than 180 days ago. | Apple's apps (`com.apple.*`), Kipple, running apps, apps without a last-used date, anything in /System, apps inside apps, macOS installers (their own culprit). |

`scripts/verify-culprits.sh` prints a read-only listing of what each would look at (cache folders with sizes,
Spotlight dates per app, candidate build folders). Real-Mac checks still to do: how often Spotlight has no
last-used date for apps opened from the Dock, Figma's and Teams' profile layouts, and whether the 25,000-folder search
budget is enough on big home folders.

## CI results

### macOS 15.8.2 (24H232), arm64, GitHub runner with Xcode 16.4 (2026-12-09)

Confirmed:
- `xcode-select -p` → `/Applications/Xcode_16.4.app/Contents/Developer`; `simctl` lives in `…/usr/bin/simctl`.
- `simctl runtime list -j` returns a dictionary keyed by UUID with `identifier`, `runtimeIdentifier`, `version`, `build`,
  `sizeBytes` and `deletable`, exactly what `CommandDetectors.parseRuntimes` reads. On macOS 15, runtimes are stored as
  cryptex disk images under `/System/Library/AssetsV2/…` (deleted only through `simctl`, never by path).
- `tmutil listlocalsnapshots /` works without admin. **`tmutil deletelocalsnapshots <date>` prints "Failed to delete…"
  but exits 0** (asked for a date that doesn't exist; never seen with a real snapshot), so the exit code can't be trusted. Kipple re-lists snapshots after deleting to report what really went.
- Aerial videos: `/Library/Application Support/com.apple.idleassetsd/Customer/` holds `2KAVC`, `2KHDR`, `2KSDR`, `4KHDR`,
  `4KSDR` and `4KSDR240FPS`, all `root:admin`, `drwxr-xr-x`, so the user can't trash them without an admin password.
  The catalog now covers `2K*` and `4K*`.
- `/System/Volumes/Data/.Spotlight-V100` and `/Library/Caches/com.apple.iconservices.store` exist but aren't readable
  (shown as "macOS keeps this private"). `/System/Volumes/VM` is readable.
- Apple Intelligence: the runner (a VM without Apple Intelligence) only has `com_apple_MobileAsset_UAF_Siri_*` assets, so
  the generative-model folder name is still **unverified**. Needs a real Apple Silicon Mac with Apple Intelligence on.

Still to check on a real, lived-in Mac: Adobe, WhatsApp, Mail Downloads, iOS backups, Docker, Steam, Ollama/LM Studio,
cloud folders (none exist on a clean runner), and the Docker folder's privacy prompt.
