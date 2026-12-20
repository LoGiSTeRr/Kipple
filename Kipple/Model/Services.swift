import AppKit
import SwiftUI
import UserNotifications
import IOKit
import CryptoKit
@preconcurrency import Sparkle
import KippleCore

// MARK: - License

/// Which license check this build uses.
enum LicenseServices {
    static func make() -> any LicenseService {
        #if KIPPLE_TESTBUILD
        return StubLicenseService()        // testers' builds: the test key unlocks Pro, nothing is sold
        #else
        if let raw = Bundle.main.object(forInfoDictionaryKey: "KippleLicenseServer") as? String,
           let url = URL(string: raw), url.scheme == "https" {
            return WhopLicenseService(endpoint: url, machine: MachineID.hashed, store: KeychainLicenseStore())
        }
        #if DEBUG
        return StubLicenseService()        // development and CI only
        #else
        return UnconfiguredLicenseService() // a release without a server can never be unlocked by a made-up key
        #endif
        #endif
    }
}

/// This Mac, for binding a license to one machine: a hash of its hardware UUID (the UUID never leaves the Mac).
enum MachineID {
    static let hashed: String = {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        defer { IOObjectRelease(service) }
        // Without a hardware ID (rare: some virtual Macs), a random one kept on this Mac, never a shared fallback.
        let uuid = IORegistryEntryCreateCFProperty(service, "IOPlatformUUID" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? String ?? {
                if let kept = UserDefaults.standard.string(forKey: "kipple.machineFallback") { return kept }
                let made = UUID().uuidString
                UserDefaults.standard.set(made, forKey: "kipple.machineFallback")
                return made
            }()
        return SHA256.hash(data: Data("kipple:\(uuid)".utf8)).map { String(format: "%02x", $0) }.joined()
    }()
}

// MARK: - App names & icons

/// Turns "com.tinyspeck.slackmacgap" into "Slack" + its icon.
@MainActor
final class AppIdentityProvider {
    struct Identity {
        var name: String
        var icon: NSImage
    }

    private var cache: [String: Identity?] = [:]

    func identity(for bundleID: String?) -> Identity? {
        guard let bundleID else { return nil }
        if let cached = cache[bundleID] { return cached }
        var found: Identity?
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            let name = FileManager.default.displayName(atPath: url.path)
                .replacingOccurrences(of: ".app", with: "")
            found = Identity(name: name, icon: NSWorkspace.shared.icon(forFile: url.path))
        }
        cache[bundleID] = found
        return found
    }

    func displayName(for item: ScanItem) -> String {
        identity(for: item.bundleID)?.name ?? item.title
    }
}

// MARK: - Privileged operations (Finder & admin prompts)

/// Uses AppleScript so macOS shows its own Finder / password dialogs.
/// Admin rights are only requested for a specific fix, after Kipple explained why.
struct AppleScriptPrivileged: PrivilegedOperations {
    func trashWithFinder(_ urls: [URL]) async throws {
        guard !urls.isEmpty else { return }
        try await Self.run(AppleScriptSource.trashWithFinder(urls.map(\.path)))
    }

    func emptyTrash() async throws {
        try await Self.run(AppleScriptSource.emptyTrash)
    }

    func runAsAdministrator(_ commands: [[String]], prompt: String) async throws {
        guard !commands.isEmpty else { return }
        try await Self.run(AppleScriptSource.administratorShell(commands, prompt: prompt))
    }

    /// Runs the script in macOS's own `osascript`, in its own process: emptying a big Trash or a password prompt
    /// can take minutes, and Kipple's window must keep drawing meanwhile (NSAppleScript would hold the main
    /// thread). The Finder and password dialogs are macOS's, and the Automation permission is still Kipple's
    /// (Kipple is the responsible app for the processes it starts).
    static func run(_ source: String) async throws {
        let (status, errorText) = try await withCheckedThrowingContinuation { (done: CheckedContinuation<(Int32, String), Error>) in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-"] // the script comes on standard input: no quoting, no length limit
            let input = Pipe(), errors = Pipe()
            process.standardInput = input
            process.standardOutput = FileHandle.nullDevice
            process.standardError = errors
            let reader = errors.fileHandleForReading
            process.terminationHandler = { finished in
                let text = String(data: reader.readDataToEndOfFile(), encoding: .utf8) ?? ""
                done.resume(returning: (finished.terminationStatus, text))
            }
            do {
                try process.run()
            } catch {
                done.resume(throwing: FixError.failed("Couldn't prepare the request."))
                return
            }
            input.fileHandleForWriting.write(Data(source.utf8))
            try? input.fileHandleForWriting.close()
        }
        guard status != 0 else { return }
        // osascript ends its message with the AppleScript error number: "… User canceled. (-128)".
        let code = errorText.range(of: #"\((-?\d+)\)\s*$"#, options: .regularExpression)
            .flatMap { Int(errorText[$0].trimmingCharacters(in: CharacterSet(charactersIn: "() \n"))) } ?? 0
        if code == -128 { throw FixError.cancelled }
        if code == -1743 {
            throw FixError.failed("Kipple isn't allowed to ask Finder. Turn it on in System Settings › Privacy & Security › Automation.")
        }
        let message = errorText
            .replacingOccurrences(of: #"^\d+:\d+: execution error: "#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s*\(-?\d+\)\s*$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        throw FixError.failed(message.isEmpty ? "Something went wrong (\(code))." : message)
    }
}

// MARK: - Updates (Sparkle)

@MainActor
@Observable
final class UpdaterModel {
    @ObservationIgnored private let controller: SPUStandardUpdaterController?

    init() {
        // Only start Sparkle once a real feed and signing key are configured in Info.plist.
        let info = Bundle.main.infoDictionary ?? [:]
        let key = (info["SUPublicEDKey"] as? String) ?? ""
        let feed = (info["SUFeedURL"] as? String) ?? ""
        #if DEBUG || KIPPLE_TESTBUILD
        // Debug and testers' builds never check for updates.
        let enabled = false
        #else
        let enabled = true
        #endif
        if enabled, !key.isEmpty, !key.hasPrefix("REPLACE"), feed.hasPrefix("https://") {
            controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        } else {
            controller = nil
        }
    }

    var isAvailable: Bool { controller != nil }

    var automaticallyChecks: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set { controller?.updater.automaticallyChecksForUpdates = newValue }
    }

    /// Downloads updates in the background and installs them when Kipple quits (no window to click).
    var automaticallyInstalls: Bool {
        get { controller?.updater.automaticallyDownloadsUpdates ?? false }
        set { controller?.updater.automaticallyDownloadsUpdates = newValue }
    }

    func checkForUpdates() {
        controller?.checkForUpdates(nil)
    }
}

// MARK: - Growth watcher (Pro)

/// Every few hours, re-measures known culprit folders only (no full scan),
/// and sends a local notification when one grew a lot in a week.
@MainActor
final class GrowthWatcher {
    private weak var model: AppModel?
    private var loop: Task<Void, Never>?
    private let store = GrowthStore()
    private let interval: TimeInterval = 6 * 3600

    init(model: AppModel) {
        self.model = model
    }

    func start() {
        guard loop == nil else { return }
        Task { await requestNotificationPermission() }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.checkIfDue()
                try? await Task.sleep(for: .seconds(3600))
            }
        }
    }

    func stop() {
        loop?.cancel()
        loop = nil
    }

    private func checkIfDue() async {
        let last = await store.lastSnapshotDate()
        if let last, Date().timeIntervalSince(last) < interval { return }
        await checkNow()
    }

    func checkNow() async {
        guard let model else { return }
        let catalog = model.catalog
        let scanner = DiskScanner(catalog: catalog, environment: ScanEnvironment(
            fullDiskAccess: FullDiskAccess.isGranted(), runCommands: false, measureContext: false
        ))
        // A background look: it must never compete with what the user is doing.
        let sizes = await Task.detached(priority: .background) { await scanner.quickSizes() }.value
        let names = Dictionary(uniqueKeysWithValues: catalog.culprits.map { ($0.id, $0.name) })
        let alerts = await store.record(GrowthSnapshot(date: Date(), sizes: sizes), names: names)
        model.growthAlerts = alerts
        model.lastWatchCheck = Date()
        model.refreshDisk()
        await notify(alerts)
    }

    private func notify(_ alerts: [GrowthAlert]) async {
        var lastAlerted = UserDefaults.standard.dictionary(forKey: DefaultsKey.lastAlerted) as? [String: Date] ?? [:]
        let center = UNUserNotificationCenter.current()
        for alert in alerts {
            if let previous = lastAlerted[alert.culpritID], Date().timeIntervalSince(previous) < 7 * 86_400 { continue }
            let content = UNMutableNotificationContent()
            content.title = alert.message
            content.body = "See what's inside, and whether it's safe to remove."
            content.userInfo = ["culpritID": alert.culpritID]
            let request = UNNotificationRequest(identifier: "growth-\(alert.culpritID)", content: content, trigger: nil)
            center.add(request, withCompletionHandler: nil)
            lastAlerted[alert.culpritID] = Date()
        }
        UserDefaults.standard.set(lastAlerted, forKey: DefaultsKey.lastAlerted)
    }

    private func requestNotificationPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }
}
