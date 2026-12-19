# Real-disk scan benchmark

- Duration: 59.2 s
- Files measured: 1041087, 47.7 GB
- Jobs: 69/69
- Full Disk Access: true
- Disk: 296 GB used of 343 GB, 47.1 GB free
- Found by culprits: 121 GB; context: 47.2 GB; unexplained: 127 GB
- Of that, macOS itself: 11.3 GB (measured from the system volume); everything else: 116 GB
- System volume probe: getattrlist 11.3 GB, statfs 297 GB

| Culprit | Status | Size | Items | Biggest item |
|---|---|---|---|---|
| simulator-runtimes | found | 121 GB | 16 | iOS 26.2 (10.4 GB) |
| app-caches | found | 355 MB | 9 | bazel (186 MB) |
| package-caches | found | 63 MB | 2 | Homebrew (61 MB) |
| photos-library | found | 4 MB | 1 | Photos Library (4 MB) |
| logs | empty | 176 KB | 6 | CoreSimulator (135 KB) |
| trash | empty | 8 KB | 1 | Everything in the Trash (8 KB) |
| xcode-derived-data | empty | 0 bytes | 0 | – |
| xcode-device-support | empty | 0 bytes | 0 | – |
| xcode-archives | empty | 0 bytes | 0 | – |
| simulator-caches | empty | 0 bytes | 0 | – |
| simulators-unavailable | empty | 0 bytes | 0 | – |
| adobe-media-cache | empty | 0 bytes | 0 | – |
| macos-installers | empty | 0 bytes | 0 | – |
| aerial-videos | empty | 0 bytes | 0 | – |
| ios-backups | empty | 0 bytes | 0 | – |
| whatsapp-media | empty | 0 bytes | 0 | – |
| mail-downloads | empty | 0 bytes | 0 | – |
| ollama-models | empty | 0 bytes | 0 | – |
| ai-models | empty | 0 bytes | 0 | – |
| docker-disk | empty | 0 bytes | 0 | – |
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
