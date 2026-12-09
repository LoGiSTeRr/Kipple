import AppKit
import SwiftUI
import UserNotifications
@preconcurrency import Sparkle
import KippleCore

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
        var lines = ["set itemsToTrash to {}"]
        for url in urls {
            lines.append("set end of itemsToTrash to (POSIX file \(Self.quote(url.path)) as alias)")
        }
        lines.append("tell application \"Finder\" to delete itemsToTrash")
        try await Self.run(lines.joined(separator: "\n"))
    }

    func emptyTrash() async throws {
        try await Self.run("tell application \"Finder\" to empty trash")
    }

    func runAsAdministrator(_ commands: [[String]], prompt: String) async throws {
        guard !commands.isEmpty else { return }
        // Every argument goes through AppleScript's `quoted form of`, so nothing can be injected.
        let shell = commands.map { command in
            command.map { "quoted form of \(Self.quote($0))" }.joined(separator: " & \" \" & ")
        }.joined(separator: " & \" ; \" & ")
        let source = "do shell script (\(shell)) with prompt \(Self.quote(prompt)) with administrator privileges"
        try await Self.run(source)
    }

    static func quote(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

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
        if !key.isEmpty, !key.hasPrefix("REPLACE"), feed.hasPrefix("https://") {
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
        let sizes = await scanner.quickSizes()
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
            content.body = "Open Kipple to see what's inside and whether it's safe to remove."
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
