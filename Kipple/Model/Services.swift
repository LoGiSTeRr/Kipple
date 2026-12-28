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

// MARK: - AI analysis

/// Which AI analysis this build uses with credits: the license server's (it passes folder descriptions to Claude),
/// or none. With the user's own Anthropic key, AppModel uses `OwnKeyAnalyzer` instead.
enum AIServices {
    /// False in a build made with KIPPLE_NO_AI: every way into AI analysis is left out (the buttons, the menu, the
    /// Settings section, the credits link), so nothing can ask for it. For versions out before AI analysis is switched on.
    static let isOffered: Bool = {
        #if KIPPLE_NO_AI
        return false
        #else
        return true
        #endif
    }()

    static func make() -> any AIAnalyzing {
        #if KIPPLE_TESTBUILD || KIPPLE_NO_AI
        return UnavailableAIAnalyzer()     // testers' builds have no license server; the others leave AI analysis out
        #else
        if let raw = Bundle.main.object(forInfoDictionaryKey: "KippleLicenseServer") as? String,
           let url = URL(string: raw), url.scheme == "https" {
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
            return AIAnalysisClient(endpoint: url, appVersion: version, lostKey: "kipple.ai.lostAnswers")
        }
        return UnavailableAIAnalyzer()
        #endif
    }
}

/// A build without a license server: AI analysis says it isn't available, and nothing goes online.
struct UnavailableAIAnalyzer: AIAnalyzing {
    func status(key: String, machine: String) async throws -> (credits: AICredits?, levels: [AILevelInfo]) {
        throw AIAnalysisError.notConfigured
    }

    func analyze(key: String, machine: String, level: AILevel, digests: [FolderDigest]) async throws -> AIAnalysisOutcome {
        throw AIAnalysisError.notConfigured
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
        if let name = identity(for: item.bundleID)?.name { return name }
        // An app that's gone: "com.oldvendor.photoeditor" reads as "Photoeditor (oldvendor)".
        if let id = item.bundleID, item.title == id { return Self.readable(bundleID: id) }
        return item.title
    }

    static func readable(bundleID id: String) -> String {
        let noise: Set<String> = ["com", "org", "net", "io", "app", "co", "de", "uk", "group", "dev", "me", "www"]
        let parts = id.split(separator: ".").map(String.init).filter { !noise.contains($0.lowercased()) }
        guard let last = parts.last, !last.isEmpty else { return id }
        let name = last.prefix(1).uppercased() + last.dropFirst()
        let vendor = parts.dropLast().first
        return vendor.map { "\(name) (\($0))" } ?? name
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

    /// Runs inside Kipple (not in osascript): macOS then names Kipple in its password dialog and in the
    /// Automation prompt, which is what the user expects to see. These are short, rare jobs behind a confirmation
    /// (moving a few protected files, or commands that need the password); emptying the Trash no longer comes
    /// here at all (the Fixer does it itself), so nothing long holds the window.
    static func run(_ source: String) async throws {
        try await MainActor.run {
            var error: NSDictionary?
            guard let script = NSAppleScript(source: source) else {
                throw FixError.failed("Couldn't prepare the request.")
            }
            _ = script.executeAndReturnError(&error)
            if let error {
                let code = error[NSAppleScript.errorNumber] as? Int ?? 0
                if code == -128 { throw FixError.cancelled }
                if code == -1743 {
                    throw FixError.failed("Kipple isn't allowed to ask Finder. Turn it on in System Settings › Privacy & Security › Automation.")
                }
                throw FixError.failed(error[NSAppleScript.errorMessage] as? String ?? "Something went wrong (\(code)).")
            }
        }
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

    /// Sparkle keeps these settings itself, out of SwiftUI's sight: reading this stored number makes the switches
    /// observe it, and every change bumps it, so a click redraws them.
    private var revision = 0

    var automaticallyChecks: Bool {
        get { _ = revision; return controller?.updater.automaticallyChecksForUpdates ?? false }
        set { controller?.updater.automaticallyChecksForUpdates = newValue; revision += 1 }
    }

    /// Downloads updates in the background and installs them when Kipple quits (no window to click).
    var automaticallyInstalls: Bool {
        get { _ = revision; return controller?.updater.automaticallyDownloadsUpdates ?? false }
        set { controller?.updater.automaticallyDownloadsUpdates = newValue; revision += 1 }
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
        // Measuring folders in the background can wait for a Mac that isn't saving battery or running hot.
        let info = ProcessInfo.processInfo
        if info.isLowPowerModeEnabled || info.thermalState == .serious || info.thermalState == .critical { return }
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
        let alerts = await store.record(GrowthSnapshot(date: Date(), sizes: sizes), names: names).filter {
            // Not what the user hid, and not the Trash: Kipple's own cleaning fills that.
            $0.culpritID != PebbleBuilder.trashCulpritID && !model.hiddenCulprits.contains($0.culpritID)
        }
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
