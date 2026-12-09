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
| Xcode archives | `~/Library/Developer/Xcode/Archives` | no | no | High | Added (not in the original list). Review-only, because dSYMs matter for crash reports. |
| Simulator caches | `~/Library/Developer/CoreSimulator/Caches` | no | no | Medium | Added. dyld caches for simulators, Xcode 14+. |
| Broken simulators | `simctl delete unavailable` | no | no | High | Calls `simctl` directly from `xcode-select -p`. Never `xcrun`, which would pop up the "install developer tools" dialog on Macs without them. Needs full Xcode. |
| Simulator runtimes | `simctl runtime list -j` / `simctl runtime delete <id>` | no | no | Medium | Xcode 14+. Runtimes live as disk images under `/Library/Developer/CoreSimulator`. The JSON field names (`identifier`, `runtimeIdentifier`, `sizeBytes`, `deletable`) are checked by CI. |
| App caches | `~/Library/Caches/*` | partly | no | High | Some `com.apple.*` folders are TCC-protected; all `com.apple.*` are excluded on purpose. Caches claimed by other culprits (Homebrew, pip, Yarn, pnpm) are not double-counted. |
| Logs | `~/Library/Logs/*` | no | no | High | |
| Adobe media cache | `~/Library/Application Support/Adobe/Common/Media Cache Files`, `…/Media Cache` | no | no | High | Default location; users can move it inside Premiere. |
| Homebrew | `~/Library/Caches/Homebrew` | no | no | High | |
| npm | `~/.npm/_cacache` | no | no | High | **Changed from spec:** only `_cacache`, not all of `~/.npm`. |
| pnpm | `~/Library/pnpm/store`, `~/Library/Caches/pnpm` | no | no | Medium | pnpm 7+ default store on macOS. |
| Yarn | `~/Library/Caches/Yarn`, `~/.yarn/berry/cache` | no | no | High / Medium | Classic / Berry. |
| pip | `~/Library/Caches/pip` | no | no | High | |
| Gradle | `~/.gradle/caches` | no | no | High | |
| macOS installers | `/Applications/Install macOS *.app` | no | usually no | High | Admin users can trash from /Applications; standard users get a friendly error. |
| Trash | `~/.Trash` | **yes** | no | High | Emptied by Finder (Apple Events permission prompt the first time). |
| Aerial videos | `/Library/Application Support/com.apple.idleassetsd/Customer/4K*/*` | no | **yes** | Medium | macOS 14+. Files are owned by a system user, so Kipple trashes them through Finder, which asks for the password. CI prints the folder listing. |
| iPhone/iPad backups | `~/Library/Application Support/MobileSync/Backup` | **yes** | no | High | Device name/date from each backup's `Info.plist`. |
| WhatsApp media | `~/Library/Group Containers/group.net.whatsapp.WhatsApp.shared/Message/Media` | **yes** | no | Medium | macOS 15 prompts when an app reads another app's group container, so this is only checked with FDA. |
| Mail Downloads | `~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads` | **yes** | no | High | The only part of Mail's container Kipple may touch. |
| Ollama | `~/.ollama/models` | no | no | High | Whole folder only (models share blobs). |
| LM Studio | `~/.lmstudio/models`, `~/.cache/lm-studio/models` | no | no | Medium | Newer / older versions. |
| Hugging Face | `~/.cache/huggingface/hub` | no | no | High | |
| Docker | `~/Library/Containers/com.docker.docker/Data/vms` + `docker system prune` | maybe | no | Medium | Docker Desktop isn't sandboxed; whether macOS 14+ shows an App Data prompt for this folder needs a real-Mac check. |
| Steam | `~/Library/Application Support/Steam/steamapps/common/*` | no | no | High | |
| Leftovers | `~/Library/Application Support/*`, `~/Library/Containers/*` | Containers: **yes** | no | Heuristic | Only bundle-ID-named folders, not Apple's, matching no installed app, unchanged for 30+ days. Containers are only checked with FDA. |
| Time Machine snapshots | `tmutil listlocalsnapshots /`, `tmutil deletelocalsnapshots <date>` | no | **yes (assumed)** | Medium | Listing works without admin. CI runs a harmless delete of a nonexistent date *without* sudo to confirm whether admin is required. macOS doesn't report sizes. |
| Cloud folders | `~/Library/CloudStorage/*`, `~/Library/Mobile Documents` | **yes** | – | High | Guide-only. Measures on-Mac vs cloud-only; never descends into dataless folders (that would trigger downloads). |
| Photos library | `~/Pictures/*.photoslibrary` | **yes** | – | High | Guide-only. Never touched (also hard-blocked in `PathGuard`). |
| Messages attachments | `~/Library/Messages/Attachments` | **yes** | – | High | Guide-only. |
| Apple Intelligence | `/System/Library/AssetsV2/com_apple_MobileAsset_UAF_FM_GenerativeModels` | ? | – | **Low** | Folder name not verified; CI lists matching `AssetsV2` folders. Hidden if missing. |
| Spotlight index | `/System/Volumes/Data/.Spotlight-V100` | root only | – | High | Shown as "macOS keeps this private". |
| Swap & sleep image | `/System/Volumes/VM` | ? | – | Medium | Guide-only. |
| Icon cache | `/Library/Caches/com.apple.iconservices.store` | root only | – | Medium | Guide-only. |

## CI results

### macOS 15.8.2 (24H232), arm64, GitHub runner with Xcode 16.4 (2026-12-09)

Confirmed:
- `xcode-select -p` → `/Applications/Xcode_16.4.app/Contents/Developer`; `simctl` lives in `…/usr/bin/simctl`.
- `simctl runtime list -j` returns a dictionary keyed by UUID with `identifier`, `runtimeIdentifier`, `version`, `build`,
  `sizeBytes` and `deletable`, exactly what `CommandDetectors.parseRuntimes` reads. On macOS 15, runtimes are stored as
  cryptex disk images under `/System/Library/AssetsV2/…` (deleted only through `simctl`, never by path).
- `tmutil listlocalsnapshots /` works without admin. **`tmutil deletelocalsnapshots <date>` prints "Failed to delete…"
  but exits 0**, so the exit code can't be trusted. Kipple re-lists snapshots after deleting to report what really went.
- Aerial videos: `/Library/Application Support/com.apple.idleassetsd/Customer/` holds `2KAVC`, `2KHDR`, `2KSDR`, `4KHDR`,
  `4KSDR` and `4KSDR240FPS`, all `root:admin`, `drwxr-xr-x`, so the user can't trash them without an admin password.
  The catalog now covers `2K*` and `4K*`.
- `/System/Volumes/Data/.Spotlight-V100` and `/Library/Caches/com.apple.iconservices.store` exist but aren't readable
  (shown as "macOS keeps this private"). `/System/Volumes/VM` is readable.
- Apple Intelligence: the runner (a VM without Apple Intelligence) only has `com_apple_MobileAsset_UAF_Siri_*` assets, so
  the generative-model folder name is still **unverified**. Needs a real Apple Silicon Mac with Apple Intelligence on.

Still to check on a real, lived-in Mac: Adobe, WhatsApp, Mail Downloads, iOS backups, Docker, Steam, Ollama/LM Studio,
cloud folders (none exist on a clean runner), and the Docker folder's privacy prompt.
