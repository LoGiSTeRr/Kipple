# Real-disk scan benchmark

- Duration: 90.5 s
- Files measured: 1874883, 156 GB
- Jobs: 697/697
- Full Disk Access: true
- Disk: 296 GB used of 343 GB, 47.2 GB free
- Found by culprits: 122 GB; context: 47.2 GB; unexplained: 127 GB
- Of that, macOS itself: 11.3 GB (measured from the system volume); everything else: 116 GB
- System volume probe: getattrlist 11.3 GB, statfs 297 GB

| Culprit | Status | Size | Items | Biggest item |
|---|---|---|---|---|
| simulator-runtimes | found | 121 GB | 16 | iOS 26.2 (10.4 GB) |
| app-caches | found | 310 MB | 8 | bazel (186 MB) |
| project-build-files | found | 303 MB | 2 | KippleCore: .build (263 MB) |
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
| ai-coding-chats | empty | 0 bytes | 0 | – |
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

## The rest of the Mac

- Not on the list, an app, a file of the user's or macOS: 116 GB
- Measured folder by folder: 114 GB (98.9%); left over: 1.2 GB
- Other accounts: 0

| Place | Size | Biggest in it |
|---|---|---|
| Files apps share | 59.5 GB | iPhone simulator caches 55.2 GB, CommandLineTools 2 GB, Frameworks 1.9 GB |
| App data | 18.1 GB | Android 15.5 GB, iPhone simulators 1.7 GB |
| Folders in your home | 15.6 GB | .dotnet 7 GB, hostedtoolcache 5.9 GB, work 1.3 GB |
| macOS working files | 11.8 GB | Startup files 6.4 GB, Voices, fonts and models 3.5 GB, System databases 1.3 GB |
| Command-line tools | 9.2 GB | Homebrew 6.8 GB, /usr/local 1.7 GB |
| Snapshots and system files | 1.2 GB | Snapshots and system files 1.2 GB |
| Apple's apps | 150 MB | – |
| Shared folder | 57 KB | – |

### The jar: 39 stones, 0 of them without a name of their own

| Stone | Kind | Size | In it |
|---|---|---|---|
| iPhone simulator caches | place(KippleCore.RestPlace.Kind.library) | 55.2 GB | iOS 26.0 4.1 GB, iOS 26.1 4.1 GB, visionOS 26.1 4.1 GB, visionOS 26.2 4.1 GB |
| Android | place(KippleCore.RestPlace.Kind.appData) | 15.5 GB | ndk 8.9 GB, platforms 2.9 GB, emulator 1.3 GB |
| Smaller apps | context(bucketID: "apps") | 12.4 GB | Xcode_26.2 4.8 GB, Xcode_26.0.1 4.8 GB, Microsoft Edge 1 GB |
| macOS itself | system | 11.3 GB | – |
| .dotnet | place(KippleCore.RestPlace.Kind.home) | 7 GB | sdk 5.1 GB, shared 1 GB |
| Homebrew | place(KippleCore.RestPlace.Kind.tools) | 6.8 GB | lib 1 GB |
| Startup files | place(KippleCore.RestPlace.Kind.system) | 6.4 GB | – |
| hostedtoolcache | place(KippleCore.RestPlace.Kind.home) | 5.9 GB | CodeQL 3.2 GB, Java_Temurin-Hotspot_jdk 1.3 GB |
| Xcode_16.3 | context(bucketID: "apps") | 5.2 GB | – |
| Xcode_16.4 | context(bucketID: "apps") | 5.1 GB | – |
| Xcode_16.2 | context(bucketID: "apps") | 5 GB | – |
| Xcode_16 | context(bucketID: "apps") | 4.9 GB | – |
| Xcode_16.1 | context(bucketID: "apps") | 4.9 GB | – |
| Xcode_26.3 | context(bucketID: "apps") | 4.9 GB | – |
| Xcode_26.1.1 | context(bucketID: "apps") | 4.8 GB | – |
| Voices, fonts and models | place(KippleCore.RestPlace.Kind.system) | 3.5 GB | com_apple_MobileAsset_MetalToolchain 2.1 GB |
| Smaller app data | place(KippleCore.RestPlace.Kind.appData) | 2.2 GB | – |
| CommandLineTools | place(KippleCore.RestPlace.Kind.library) | 2 GB | usr 1.2 GB |
| Frameworks | place(KippleCore.RestPlace.Kind.library) | 1.9 GB | Python 1.7 GB |
| /usr/local | place(KippleCore.RestPlace.Kind.tools) | 1.7 GB | share 1.2 GB |
| iPhone simulators | place(KippleCore.RestPlace.Kind.appData) | 1.7 GB | Devices 1.7 GB |
| work | place(KippleCore.RestPlace.Kind.home) | 1.3 GB | build 1.2 GB |
| Smaller folders | place(KippleCore.RestPlace.Kind.home) | 1.3 GB | – |
| System databases | place(KippleCore.RestPlace.Kind.system) | 1.3 GB | – |
| Snapshots and system files | place(KippleCore.RestPlace.Kind.unseen) | 1.2 GB | – |
| macOS working files | place(KippleCore.RestPlace.Kind.system) | 614 MB | – |
| Your files | context(bucketID: "personal") | 12 KB | – |

## What Kipple can explain (AI analysis off)

- Used: 296 GB
- Explained (found by the catalog, apps and your files, macOS itself, folders in the rest): 295 GB, 99.6%
- Not explained (everything else): 1.2 GB
- Big folders Kipple doesn't recognize: 4, 9.1 GB (100% of what isn't explained)
- Finder time: 5.9 s

| # | Folder (redacted) | Kind | Size | Last changed |
|---|---|---|---|---|
| c1 | ~/.dotnet/sdk | group \* × 12 | 5.1 GB | 2026-12-15 |
| c2 | ~/hostedtoolcache/CodeQL/2.27.7/x64/codeql/swift/resource-dir/osx64 | folder | 1.5 GB | 2026-09-03 |
| c3 | ~/hostedtoolcache/Java_Temurin-Hotspot_jdk | folder | 1.3 GB | 2026-12-15 |
| c4 | ~/work/Kipple/Kipple/build | folder | 1.2 GB | 2027-01-02 |
