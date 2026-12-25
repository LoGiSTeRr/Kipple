# Real-disk scan benchmark

- Duration: 67.3 s
- Files measured: 1049639, 47.9 GB
- Jobs: 70/70
- Full Disk Access: true
- Disk: 296 GB used of 343 GB, 47.5 GB free
- Found by culprits: 122 GB; context: 47.2 GB; unexplained: 127 GB
- Of that, macOS itself: 11.3 GB (measured from the system volume); everything else: 115 GB
- System volume probe: getattrlist 11.3 GB, statfs 297 GB

| Culprit | Status | Size | Items | Biggest item |
|---|---|---|---|---|
| simulator-runtimes | found | 121 GB | 16 | iOS 26.2 (10.4 GB) |
| app-caches | found | 310 MB | 7 | bazel (186 MB) |
| project-build-files | found | 293 MB | 2 | KippleCore: .build (253 MB) |
| package-caches | found | 67 MB | 3 | Homebrew (61 MB) |
| photos-library | found | 4 MB | 1 | Photos Library (4 MB) |
| logs | empty | 176 KB | 6 | CoreSimulator (135 KB) |
| trash | empty | 12 KB | 1 | Everything in the Trash (12 KB) |
| xcode-derived-data | empty | 0 bytes | 0 | – |
| xcode-device-support | empty | 0 bytes | 0 | – |
| xcode-archives | empty | 0 bytes | 0 | – |
| simulator-caches | empty | 0 bytes | 0 | – |
| simulators-unavailable | empty | 0 bytes | 0 | – |
| app-support-caches | empty | 0 bytes | 0 | – |
| adobe-media-cache | empty | 0 bytes | 0 | – |
| test-browsers | empty | 0 bytes | 0 | – |
| jetbrains-caches | empty | 0 bytes | 0 | – |
| xcode-extras | empty | 0 bytes | 0 | – |
| android-system-images | empty | 0 bytes | 0 | – |
| go-module-cache | empty | 0 bytes | 0 | – |
| uv-cache | empty | 0 bytes | 0 | – |
| macos-installers | empty | 0 bytes | 0 | – |
| aerial-videos | empty | 0 bytes | 0 | – |
| aerial-videos-home | empty | 0 bytes | 0 | – |
| unused-apps | empty | 0 bytes | 0 | – |
| downloads-installers | empty | 0 bytes | 0 | – |
| ios-backups | empty | 0 bytes | 0 | – |
| whatsapp-media | empty | 0 bytes | 0 | – |
| spotify-storage | empty | 0 bytes | 0 | – |
| mail-downloads | empty | 0 bytes | 0 | – |
| ollama-models | empty | 0 bytes | 0 | – |
| ai-models | empty | 0 bytes | 0 | – |
| hugging-face-models | empty | 0 bytes | 0 | – |
| docker-disk | empty | 0 bytes | 0 | – |
| claude-vm | empty | 0 bytes | 0 | – |
| steam-games | empty | 0 bytes | 0 | – |
| leftovers | empty | 0 bytes | 0 | – |
| tm-snapshots | empty | ? | 0 | – |
| cloud-folders | empty | 0 bytes | 0 | – |
| messages-attachments | empty | 0 bytes | 0 | – |
| apple-intelligence | empty | 0 bytes | 0 | – |
| spotlight-index | unreadable | 0 bytes | 0 | – |
| vm-swap | empty | 0 bytes | 0 | – |
| icon-cache | unreadable | 0 bytes | 0 | – |

- Context Apps: 47.2 GB
- Context Your files: 12 KB

## What Kipple can explain (AI analysis off)

- Used: 296 GB
- Explained (found by the catalog, apps and your files, macOS itself): 180 GB, 61.0%
- Not explained (everything else): 115 GB
- Big folders Kipple doesn't recognise: 4, 9.1 GB (8% of what isn't explained)
- Finder time: 6.4 s

| # | Folder (redacted) | Kind | Size | Last changed |
|---|---|---|---|---|
| c1 | ~/.dotnet/sdk | group \* × 12 | 5.1 GB | 2026-12-15 |
| c2 | ~/hostedtoolcache/CodeQL/2.27.7/x64/codeql/swift/resource-dir/osx64 | folder | 1.5 GB | 2026-09-03 |
| c3 | ~/hostedtoolcache/Java_Temurin-Hotspot_jdk | folder | 1.3 GB | 2026-12-15 |
| c4 | ~/work/Kipple/Kipple/build | folder | 1.2 GB | 2026-12-25 |
