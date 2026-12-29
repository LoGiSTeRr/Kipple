import Foundation
import Darwin
import CoreServices
import os

// MARK: - Disk

public struct DiskInfo: Sendable, Equatable {
    public var totalBytes: Int64
    /// What Settings shows as available (includes purgeable space).
    public var availableBytes: Int64
    public var usedBytes: Int64 { max(0, totalBytes - availableBytes) }
    /// The volume's name as Finder shows it ("Macintosh HD"), when known.
    public var name: String?

    public init(totalBytes: Int64, availableBytes: Int64, name: String? = nil) {
        self.totalBytes = totalBytes
        self.availableBytes = availableBytes
        self.name = name
    }

    public static func current(for url: URL = FileManager.default.homeDirectoryForCurrentUser) -> DiskInfo? {
        guard let v = try? url.resourceValues(forKeys: [
            .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey,
            .volumeLocalizedNameKey,
        ]), let total = v.volumeTotalCapacity else { return nil }
        return DiskInfo(totalBytes: Int64(total), availableBytes: available(v), name: v.volumeLocalizedName)
    }

    /// Room on a volume, with what macOS says it could clear. Drives that aren't APFS can answer 0 to that question,
    /// so the plain free space counts too: a half-empty USB stick must not look full.
    static func available(_ v: URLResourceValues) -> Int64 {
        max(v.volumeAvailableCapacityForImportantUsage ?? 0, Int64(v.volumeAvailableCapacity ?? 0))
    }

    public static let emergencyThreshold: Int64 = 10 * 1_000_000_000
    public var isCriticallyLow: Bool { availableBytes < Self.emergencyThreshold }

    /// What macOS itself takes: the sealed, read-only system volume mounted at "/". APFS reports each volume's own
    /// used blocks (the free blocks are the shared container's), so this is the system's size, not the whole disk.
    /// Nil when the number isn't plausible (another layout, a test machine): callers fall back to an estimate.
    public static func systemVolumeUsedBytes() -> Int64? {
        for used in [volumeSpaceUsed("/"), statfsUsed("/")].compactMap({ $0 }) where plausibleSystem.contains(used) {
            return used
        }
        return nil
    }

    static let plausibleSystem: ClosedRange<Int64> = 4_000_000_000...80_000_000_000

    /// APFS's own per-volume number (ATTR_VOL_SPACEUSED): what this one volume uses, not the shared container.
    static func volumeSpaceUsed(_ path: String) -> Int64? {
        var request = attrlist()
        request.bitmapcount = 5                                   // ATTR_BIT_MAP_COUNT
        request.volattr = attrgroup_t(0x8000_0000 | 0x0080_0000)  // ATTR_VOL_INFO | ATTR_VOL_SPACEUSED
        var buffer = [UInt8](repeating: 0, count: 32)
        let ok = buffer.withUnsafeMutableBytes { raw in getattrlist(path, &request, raw.baseAddress, raw.count, 0) } == 0
        guard ok else { return nil }
        // The reply: a UInt32 length, then the off_t.
        let used = buffer.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 4, as: Int64.self) }
        return used > 0 ? used : nil
    }

    static func statfsUsed(_ path: String) -> Int64? {
        var s = statfs()
        guard statfs(path, &s) == 0 else { return nil }
        return (Int64(s.f_blocks) - Int64(s.f_bfree)) * Int64(s.f_bsize)
    }

    /// For the CI benchmark: what each way of measuring the system volume says.
    public static func systemVolumeProbe() -> String {
        "getattrlist \(volumeSpaceUsed("/").map { $0.byteString } ?? "none"), statfs \(statfsUsed("/").map { $0.byteString } ?? "none")"
    }

    /// When the system volume can't be measured: the usual size of macOS 14 and 15.
    public static let typicalSystemBytes: Int64 = 15_000_000_000
}

// MARK: - Media libraries

/// Libraries that apps manage themselves (Photos, Music, TV, Photo Booth). Kipple never reaches inside them:
/// files there aren't the user's to move one by one, and without Full Disk Access merely reading them makes macOS
/// ask "Kipple would like to access your Photos / Apple Music library".
public enum MediaLibrary {
    public static func isAppManaged(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        let parent = url.deletingLastPathComponent().lastPathComponent.lowercased()
        if [".photoslibrary", ".photolibrary", ".musiclibrary", ".tvlibrary", ".migratedphotolibrary"].contains(where: { name.hasSuffix($0) }) {
            return true
        }
        if name == "photo booth library" { return true }
        // ~/Music/Music and ~/Music/iTunes hold the Music app's library; ~/Movies/TV holds the TV app's.
        if parent == "music" && (name == "music" || name == "itunes") { return true }
        if parent == "movies" && name == "tv" { return true }
        return false
    }
}

// MARK: - Full Disk Access

public enum FullDiskAccess {
    /// Files only readable with Full Disk Access. macOS 27 moved the first one out of the home folder, so the others
    /// matter there.
    static let probes = [
        "Library/Application Support/com.apple.TCC/TCC.db",
        "Library/Safari/Bookmarks.plist",
        "Library/Safari/CloudTabs.db",
    ]

    /// Probes files only readable with Full Disk Access. Never triggers a prompt.
    public static func isGranted(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        for p in probes {
            let path = home.appendingPathComponent(p).path
            let fd = open(path, O_RDONLY)
            if fd >= 0 {
                close(fd)
                return true
            }
            if errno == EPERM || errno == EACCES { return false }
        }
        // None of those files is there (Safari was never opened): every Mac has a Trash, and listing it needs the
        // same access.
        return (try? FileManager.default.contentsOfDirectory(atPath: home.appendingPathComponent(".Trash").path)) != nil
    }

    /// macOS 27.3 (December 2026) changed how access is given: the app is added with + under Full Disk Access, and macOS
    /// asks several times whether that's really wanted. Kipple's instructions follow.
    public static var isAddedByHand: Bool {
        byHand(on: ProcessInfo.processInfo.operatingSystemVersion)
    }

    static func byHand(on version: OperatingSystemVersion) -> Bool {
        (version.majorVersion, version.minorVersion) >= (27, 3)
    }

    /// System Settings › Privacy & Security › Full Disk Access. The direct link to that list "is no longer supported in
    /// macOS 27.3" (Apple's release notes), so from there on it's Privacy & Security, where the list is near the bottom.
    public static var settingsURL: URL { settingsLink(addedByHand: isAddedByHand) }

    static func settingsLink(addedByHand: Bool) -> URL {
        URL(string: addedByHand
            ? "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"
            : "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!
    }

    /// Touch the protected files once so macOS lists this app in the Full Disk Access pane.
    public static func registerWithSystem(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        for probe in probes {
            let fd = open(home.appendingPathComponent(probe).path, O_RDONLY)
            if fd >= 0 { close(fd) }
        }
    }
}

// MARK: - Work that blocks

/// Threads of their own for work that blocks for seconds, such as reading a scan with Vision. Swift has only as many
/// worker threads as the Mac has cores, and Vision needs one of them to answer. Two folders read at once (or Stop, then
/// Read again) could take them all: then nothing in the app moved anymore, not even a timer. Everything that reads
/// files shares these.
enum BlockingWork {
    private static let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "app.kipple.reading"
        queue.maxConcurrentOperationCount = max(2, ProcessInfo.processInfo.activeProcessorCount - 1)
        return queue
    }()

    /// `work` hears whether the task was cancelled while it waited for its turn, so it can leave out the slow part.
    static func run<T: Sendable>(_ work: @escaping @Sendable (_ isCancelled: Bool) -> T) async -> T {
        let cancelled = OSAllocatedUnfairLock(initialState: false)
        let quality: QualityOfService = Task.currentPriority > .utility ? .userInitiated : .utility
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let operation = BlockOperation { continuation.resume(returning: work(cancelled.withLock { $0 })) }
                operation.qualityOfService = quality
                queue.addOperation(operation)
            }
        } onCancel: {
            cancelled.withLock { $0 = true }
        }
    }
}

// MARK: - Running commands

public struct CommandResult: Sendable {
    public var status: Int32
    public var stdout: String
    public var stderr: String
    public var succeeded: Bool { status == 0 }
}

public protocol CommandRunning: Sendable {
    func run(_ executable: String, _ arguments: [String]) async throws -> CommandResult
}

public struct ProcessRunner: CommandRunning {
    /// How long a tool may run before Kipple stops it. A hung `simctl`, `tmutil` or `docker` must never leave a
    /// scan at "Looking around…" or a clean at "Working…" forever.
    public let timeout: TimeInterval

    public init(timeout: TimeInterval = 900) {
        self.timeout = timeout
    }

    public func run(_ executable: String, _ arguments: [String]) async throws -> CommandResult {
        let box = RunningProcess()
        let timeout = timeout
        // Cancelling the task (Stop, Scan Again, quitting) stops the tool too.
        return try await withTaskCancellationHandler {
            try await Task.detached(priority: .utility) {
                try Self.runSync(box, executable, arguments, timeout: timeout)
            }.value
        } onCancel: {
            box.stop()
        }
    }

    static func runSync(_ box: RunningProcess, _ executable: String, _ arguments: [String],
                        timeout: TimeInterval) throws -> CommandResult {
        let process = box.process
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice

        // stderr goes to a temp file so a chatty tool can't deadlock us while we read stdout.
        let errURL = FileManager.default.temporaryDirectory.appendingPathComponent("kipple-\(UUID().uuidString).err")
        FileManager.default.createFile(atPath: errURL.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: errURL) }
        let errHandle = try FileHandle(forWritingTo: errURL)
        defer { try? errHandle.close() }

        let outPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errHandle
        try process.run()
        let watchdog = DispatchWorkItem { box.stop(timedOut: true) }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout, execute: watchdog)
        defer { watchdog.cancel() }
        let out = outPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        var err = String(decoding: (try? Data(contentsOf: errURL)) ?? Data(), as: UTF8.self)
        if box.timedOut {
            let minutes = Int(timeout / 60)
            let span = minutes > 0 ? "\(minutes) minutes" : "\(Int(timeout)) seconds"
            err = "It didn't answer for \(span), so Kipple stopped it. " + err
        }
        return CommandResult(
            status: process.terminationStatus,
            stdout: String(decoding: out, as: UTF8.self),
            stderr: err
        )
    }
}

/// The process behind one `ProcessRunner.run`, shared with its watchdog and its cancellation handler.
final class RunningProcess: @unchecked Sendable {
    let process = Process()
    private let lock = NSLock()
    private var _timedOut = false

    var timedOut: Bool { lock.withLock { _timedOut } }

    func stop(timedOut: Bool = false) {
        lock.withLock { if timedOut { _timedOut = true } }
        if process.isRunning { process.terminate() }
    }
}

// MARK: - Developer tools

public enum DeveloperTools {
    /// Path to `simctl` if full Xcode is installed and selected.
    /// Uses `xcode-select -p`, which never triggers the "install command line tools" prompt
    /// (calling `xcrun` without tools installed would).
    public static func simctlPath(runner: any CommandRunning) async -> String? {
        guard let result = try? await runner.run("/usr/bin/xcode-select", ["-p"]), result.succeeded else { return nil }
        let developerDir = result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        guard developerDir.contains(".app/Contents/Developer") else { return nil }
        let simctl = developerDir + "/usr/bin/simctl"
        return FileManager.default.isExecutableFile(atPath: simctl) ? simctl : nil
    }

    public static func dockerPath(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> String? {
        [
            "/usr/local/bin/docker",
            "/opt/homebrew/bin/docker",
            "/Applications/Docker.app/Contents/Resources/bin/docker",
            home.appendingPathComponent(".docker/bin/docker").path,
        ].first { FileManager.default.isExecutableFile(atPath: $0) }
    }
}

// MARK: - Installed apps

/// Bundle IDs of installed apps, used to spot leftovers of deleted apps.
public struct InstalledAppIndex: Sendable {
    public let bundleIDs: Set<String>
    private let vendorProduct: Set<String>
    /// Also ask Launch Services before calling something a leftover (the real index; tests use a fixed list).
    public let asksSystem: Bool
    /// Installed apps by name (lowercased): file name without ".app", CFBundleName and CFBundleDisplayName.
    /// The bundle IDs keep their case, so the app can find the app's icon.
    public let bundleIDsByName: [String: String]

    public init(bundleIDs: Set<String>, asksSystem: Bool = false, bundleIDsByName: [String: String] = [:]) {
        let lowered = Set(bundleIDs.map { $0.lowercased() })
        self.bundleIDs = lowered
        vendorProduct = Set(lowered.map { Self.firstComponents($0, 3) })
        self.asksSystem = asksSystem
        var byName: [String: String] = [:]
        for (name, id) in bundleIDsByName { byName[name.lowercased()] = id }
        self.bundleIDsByName = byName
    }

    /// The installed app with this name ("Slack", "discord", "Code"), case doesn't matter.
    public func bundleID(forName name: String) -> String? {
        bundleIDsByName[name.lowercased()]
    }

    public static func build(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> InstalledAppIndex {
        let roots: [(String, Int)] = [
            ("/Applications", 3),
            (home.appendingPathComponent("Applications").path, 3),
            ("/System/Applications", 2),
            ("/System/Library/CoreServices", 1),
            ("/Library/Application Support", 2),
        ]
        var ids = Set<String>()
        var names: [String: String] = [:]
        for (root, depth) in roots { collect(in: root, depth: depth, into: &ids, names: &names) }
        return InstalledAppIndex(bundleIDs: ids, asksSystem: true, bundleIDsByName: names)
    }

    private static func collect(in dir: String, depth: Int, into ids: inout Set<String>, names: inout [String: String]) {
        guard depth > 0, let entries = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return }
        for name in entries {
            let path = (dir as NSString).appendingPathComponent(name)
            if name.hasSuffix(".app") {
                let plist = path + "/Contents/Info.plist"
                if let data = FileManager.default.contents(atPath: plist),
                   let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                   let id = dict["CFBundleIdentifier"] as? String {
                    ids.insert(id)
                    let appNames = [String(name.dropLast(4)), dict["CFBundleName"] as? String, dict["CFBundleDisplayName"] as? String]
                    // The first app found keeps a name: /Applications is looked at before the rest.
                    for appName in appNames.compactMap({ $0 }) where !appName.isEmpty && names[appName.lowercased()] == nil {
                        names[appName.lowercased()] = id
                    }
                }
            } else if !name.hasPrefix("."), !name.contains(".") || name.hasSuffix(".localized") {
                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue {
                    collect(in: path, depth: depth - 1, into: &ids, names: &names)
                }
            }
        }
    }

    /// Conservative: anything that shares vendor+product with an installed app, or is a prefix
    /// relation of one, counts as installed — so we rather miss a leftover than flag a live app.
    public func isInstalled(_ candidate: String) -> Bool {
        let c = Self.stripTeamPrefix(candidate.lowercased())
        if bundleIDs.contains(c) { return true }
        if vendorProduct.contains(Self.firstComponents(c, 3)) { return true }
        let parts = c.split(separator: ".")
        if parts.count > 2 {
            for n in 2..<parts.count where bundleIDs.contains(parts.prefix(n).joined(separator: ".")) {
                return true
            }
        }
        return bundleIDs.contains { $0.hasPrefix(c + ".") }
    }

    /// Asks macOS itself (Launch Services) whether an app with this bundle ID exists anywhere: in a folder Kipple
    /// doesn't look in, on another drive, inside a Setapp-style folder. A second opinion before calling data a leftover.
    public static func knownToSystem(_ bundleID: String) -> Bool {
        let id = stripTeamPrefix(bundleID)
        guard let found = LSCopyApplicationURLsForBundleIdentifier(id as CFString, nil)?.takeRetainedValue() else {
            return false
        }
        return CFArrayGetCount(found) > 0
    }

    public static func looksLikeBundleID(_ name: String) -> Bool {
        let parts = stripTeamPrefix(name).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 3, parts.allSatisfy({ !$0.isEmpty }) else { return false }
        guard let first = parts.first, first.allSatisfy({ $0.isLetter }) else { return false }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return parts.allSatisfy { $0.unicodeScalars.allSatisfy(allowed.contains) }
    }

    /// "UBF8T346G9.com.microsoft.teams" → "com.microsoft.teams"
    static func stripTeamPrefix(_ s: String) -> String {
        let parts = s.split(separator: ".", maxSplits: 1)
        if parts.count == 2, parts[0].count == 10,
           parts[0].allSatisfy({ $0.isNumber || ($0.isLetter && $0.isUppercase) || ($0.isLetter && $0.isLowercase) }),
           parts[0].contains(where: \.isNumber) {
            return String(parts[1])
        }
        return s
    }

    static func firstComponents(_ s: String, _ n: Int) -> String {
        s.split(separator: ".").prefix(n).joined(separator: ".")
    }
}

// MARK: - Formatting

public extension Int64 {
    /// A size in everyday terms, for people who don't think in gigabytes: "about 12,000 photos" or "about 3 movies".
    /// Nil for amounts too small to be worth saying (under 100 MB).
    var everyday: String? {
        guard self >= 100_000_000 else { return nil }
        if self >= 8_000_000_000 {
            let movies = Int((Double(self) / 4_000_000_000).rounded())   // an HD movie, about 4 GB
            return "about \(movies.formatted()) HD movies"
        }
        let photos = Int((Double(self) / 3_000_000 / 100).rounded()) * 100   // an iPhone photo, about 3 MB
        return "about \(Swift.max(photos, 100).formatted()) photos"
    }

    /// Sizes the way people say them: "137 GB", "37.9 GB", "408 MB", "1.2 TB".
    /// Decimal units, like Finder and System Settings.
    var byteString: String {
        let value = Double(Swift.max(self, 0))
        func fmt(_ v: Double, _ unit: String, maxFraction: Int) -> String {
            v.formatted(.number.precision(.fractionLength(0...maxFraction))) + " " + unit
        }
        switch value {
        case ..<1_000: return Int(value) == 1 ? "1 byte" : "\(Int(value)) bytes"
        case ..<1_000_000: return fmt(value / 1_000, "KB", maxFraction: 0)
        case ..<1_000_000_000: return fmt(value / 1_000_000, "MB", maxFraction: 0)
        case ..<100_000_000_000: return fmt(value / 1_000_000_000, "GB", maxFraction: 1)
        case ..<1_000_000_000_000: return fmt(value / 1_000_000_000, "GB", maxFraction: 0)
        default: return fmt(value / 1_000_000_000_000, "TB", maxFraction: 2)
        }
    }
}
