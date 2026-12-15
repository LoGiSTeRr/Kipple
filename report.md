# Culprit verification

- macOS: 26.7.3 (25G342), arm64
- User: runner, admin: yes
- Full Disk Access for this shell: **yes**
- Date: 2026-12-15T07:42Z

## Paths

| Culprit | Path | Status | Owner | Trashable by user | Size | JSON says FDA / admin |
|---|---|---|---|---|---|---|
| xcode-derived-data | `~/Library/Developer/Xcode/DerivedData` | missing | – | – | – | false / false |
| xcode-device-support | `~/Library/Developer/Xcode/iOS DeviceSupport` | missing | – | – | – | false / false |
| xcode-device-support | `~/Library/Developer/Xcode/watchOS DeviceSupport` | missing | – | – | – | false / false |
| xcode-device-support | `~/Library/Developer/Xcode/tvOS DeviceSupport` | missing | – | – | – | false / false |
| xcode-device-support | `~/Library/Developer/Xcode/visionOS DeviceSupport` | missing | – | – | – | false / false |
| xcode-archives | `~/Library/Developer/Xcode/Archives` | missing | – | – | – | false / false |
| simulator-caches | `~/Library/Developer/CoreSimulator/Caches` | exists | runner | yes |   0B | false / false |
| simulators-unavailable | `~/Library/Developer/CoreSimulator/Devices` | exists | runner | yes | 577M | false / false |
| simulator-runtimes | (uses a command, see below) | | | | | false / false |
| app-caches | `~/Library/Caches` | exists | runner | yes | 438M | false / false |
| logs | `~/Library/Logs` | exists | runner | yes | 232K | false / false |
| adobe-media-cache | `~/Library/Application Support/Adobe/Common/Media Cache Files` | missing | – | – | – | false / false |
| adobe-media-cache | `~/Library/Application Support/Adobe/Common/Media Cache` | missing | – | – | – | false / false |
| package-caches | `~/Library/Caches/Homebrew` | exists | runner | yes |  55M | false / false |
| package-caches | `~/.npm/_cacache` | missing | – | – | – | false / false |
| package-caches | `~/Library/Caches/pnpm` | missing | – | – | – | false / false |
| package-caches | `~/Library/pnpm/store` | missing | – | – | – | false / false |
| package-caches | `~/Library/Caches/Yarn` | exists | runner | yes |   0B | false / false |
| package-caches | `~/.yarn/berry/cache` | missing | – | – | – | false / false |
| package-caches | `~/Library/Caches/pip` | exists | runner | yes | 2.1M | false / false |
| package-caches | `~/.gradle/caches` | missing | – | – | – | false / false |
| package-caches | `~/Library/Caches/CocoaPods` | missing | – | – | – | false / false |
