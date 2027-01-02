import SwiftUI
import AppKit
import CoreServices
import UserNotifications
import KippleCore

@main
struct KippleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()
    @State private var updater = UpdaterModel()

    init() {
        BundledFonts.register()
    }

    var body: some Scene {
        Window("Kipple", id: WindowID.main) {
            RootView()
                .onAppear {
                    let model = model
                    AppDelegate.isBusy = { model.isFixing || model.tidy.isBusy || AutoTidyWatcher.isBusy }
                    AppDelegate.openCulprit = { model.openCulprit($0) }
                    AppDelegate.openSupport = { model.sidebarSelection = .support }
                    AppDelegate.undoBatch = { model.tidy.undoBatch(id: $0) }
                    // An update restarts Kipple: never while it works, and not behind an open sheet (macOS won't quit then).
                    updater.isBusy = { AppDelegate.isBusy() || model.aiIsRunning || model.sheet != nil }
                }
                .environment(model)
                .environment(model.tidy)
                .environment(updater)
                .frame(minWidth: 900, minHeight: 500) // fits a 13-inch screen at "Larger Text"; the jar scales
        }
        .defaultSize(width: 1120, height: 800)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") { updater.checkForUpdates() }
                    .disabled(!updater.isAvailable)
                LicenseMenuButton(model: model)
                Button("Uninstall Kipple…") { Task { await model.uninstall() } }
            }
            CommandGroup(after: .sidebar) {
                GoButtons(model: model)
            }
            CommandGroup(replacing: .help) {
                Link("Kipple Help", destination: URL(string: "https://kippleclean.app/#help")!)
                Button("Show the Storage Tip Again") { UserDefaults.standard.set(false, forKey: "jarHintSeen") }
                Link("Privacy", destination: URL(string: "https://kippleclean.app/privacy.html")!)
                Divider()
                TalkButton(model: model)
            }
            CommandGroup(after: .newItem) {
                Button("Scan Again") { model.startScan() }
                    .keyboardShortcut("r")
                    .disabled(model.phase == .scanning || !model.hasSeenWelcome || model.isFixing || model.tidy.isBusy || model.aiIsRunning)
                // The Storage screen's AI analysis button, from the menu bar (and so from the keyboard).
                if AIServices.isOffered {
                    Button("AI Analysis") {
                        model.sidebarSelection = .storage
                        model.runAIAnalysis()
                    }
                    .disabled(!model.canStartAIAnalysis || !model.hasSeenWelcome || model.needsAccessStep)
                }
            }
            CommandGroup(after: .windowList) {
                OpenLogButton()
            }
        }

        Window("Removal Log", id: WindowID.log) {
            RemovalLogView()
                .environment(model)
                .frame(minWidth: 640, minHeight: 360)
                .background(Paper.background)
                .tint(Paper.accent)
        }

        Settings {
            SettingsView()
                .environment(model)
                .environment(model.tidy)
                .environment(updater)
        }

        MenuBarExtra(isInserted: $model.menuBarInserted) {
            MenuBarView()
                .environment(model)
                .environment(updater)
        } label: {
            Label(model.menuBarTitle, systemImage: "internaldrive")
        }
        .menuBarExtraStyle(.window)
    }
}

enum WindowID {
    static let main = "main"
    static let log = "log"
}

/// App menu › Enter License Key… (or the license, for Pro): opens the license sheet on the main window.
private struct LicenseMenuButton: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button(model.isPro ? "Kipple Pro…" : "Enter License Key…") {
            openWindow(id: WindowID.main)
            NSApp.activate()
            model.sheet = .license
        }
        // Also on the welcome and access screens: a buyer's first step is pasting the key from the email.
    }
}

/// View menu: ⌘1 Storage, ⌘2 the first Tidy folder, ⌘3 Duplicates, ⌘4 History.
private struct GoButtons: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Group {
            go("Storage", .storage, "1")
            if let first = model.tidy.folders.first {
                go(first.name, .tidy(first.path), "2")
            }
            go("Duplicates", .duplicates, "3")
            go("History", .history, "4")
            go("Talk to Daniel", .support, "5")
        }
        // The welcome and access steps cover the sections; Help › Talk to Daniel still works there.
        .disabled(!model.hasSeenWelcome || model.needsAccessStep)
    }

    private func go(_ title: String, _ item: SidebarItem, _ key: KeyEquivalent) -> some View {
        Button(title) {
            openWindow(id: WindowID.main)
            model.sidebarSelection = item
        }
        .keyboardShortcut(key)
    }
}

/// Help › Talk to Daniel…: the support tab, from anywhere.
private struct TalkButton: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button("Talk to Daniel…") {
            openWindow(id: WindowID.main)
            if !model.hasSeenWelcome || model.needsAccessStep {
                model.sheet = .help
            } else {
                model.sidebarSelection = .support
            }
        }
    }
}

private struct OpenLogButton: View {
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button("Removal Log") { openWindow(id: WindowID.log) }
            .keyboardShortcut("l", modifiers: [.command, .shift])
    }
}

/// Notification categories and what their buttons do.
enum KippleNotifications {
    static let autoTidyCategory = "autotidy"
    static let undoAction = "UNDO"

    static func register() {
        let undo = UNNotificationAction(identifier: undoAction, title: "Undo", options: [])
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: autoTidyCategory, actions: [undo], intentIdentifiers: []),
        ])
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    /// Set by the app: what a notification (or its button) opens.
    @MainActor static var openCulprit: (String) -> Void = { _ in }
    /// Brings Kipple's main window back (it may have been closed while Kipple kept running in the menu bar).
    @MainActor static var openMainWindow: () -> Void = {}
    @MainActor static var undoBatch: (String) -> Void = { _ in }
    @MainActor static var openSupport: () -> Void = {}

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let culprit = info["culpritID"] as? String
        let batch = info["batchID"] as? String
        let support = info["support"] as? Bool ?? false
        let action = response.actionIdentifier
        await MainActor.run {
            if action == KippleNotifications.undoAction, let batch {
                Self.undoBatch(batch)
            } else if support {
                Self.openMainWindow()
                NSApp.activate()
                Self.openSupport()
            } else if let culprit {
                Self.openMainWindow()
                NSApp.activate()
                Self.openCulprit(culprit)
            } else {
                Self.openMainWindow()
                NSApp.activate()
            }
        }
    }

    /// Show Kipple's notes even while Kipple is in front.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    /// Set by the app: true while files are being moved (a clean, a sort, duplicates).
    @MainActor static var isBusy: () -> Bool = { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard MainActor.assumeIsolated({ Self.isBusy() }) else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "Kipple is still moving files"
        alert.informativeText = "If you quit now, what's already done stays done and can be undone later, but the rest won't happen."
        alert.addButton(withTitle: "Keep Going")
        alert.addButton(withTitle: "Quit Anyway")
        return alert.runModal() == .alertSecondButtonReturn ? .terminateNow : .terminateCancel
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
        KippleNotifications.register()
        // One Kipple at a time: two copies (one in Downloads, one in Applications) would both auto-tidy Downloads
        // and write the same logs. The newer one hands over to the one already running.
        #if !DEBUG
        let me = NSRunningApplication.current
        if let id = Bundle.main.bundleIdentifier,
           let other = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: { $0 != me }) {
            _ = other.activate(options: [])
            NSApp.terminate(nil)
            return
        }
        AppMover.offerIfNeeded()
        #endif
        #if DEBUG
        ScreenshotRenderer.runIfRequested()
        ScreenshotRenderer.runBenchmarkIfRequested()
        FlowTests.runIfRequested()
        HeroVideo.runIfRequested()
        #endif
    }

    /// Opened by macOS at login (Settings › Open Kipple at login), not by the user.
    @MainActor static var launchedAtLogin = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.eventID == AEEventID(kAEOpenApplication)
            && event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
        MainActor.assumeIsolated { Self.launchedAtLogin = atLogin }
    }

    /// At login, Kipple that runs in the background (menu bar watcher, Auto-tidy) starts quietly: no window and
    /// no disk scan slowing the Mac down while it starts up. Opening the window later scans as usual.
    @MainActor static var startsQuietly: Bool {
        launchedAtLogin && (UserDefaults.standard.bool(forKey: DefaultsKey.menuBarActive) || UserDefaults.standard.bool(forKey: "autoTidy"))
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running when the menu bar watcher or Auto-tidy is on: closing the window mustn't stop them.
        !(UserDefaults.standard.bool(forKey: DefaultsKey.menuBarActive) || UserDefaults.standard.bool(forKey: "autoTidy"))
    }
}

enum DefaultsKey {
    static let hasSeenWelcome = "hasSeenWelcome"
    static let watcherEnabled = "watcherEnabled"
    static let menuBarActive = "menuBarActive"
    static let fdaExplained = "fullDiskAccessExplained"
    static let lastAlerted = "growthLastAlerted"
    /// The licensee label the license check last confirmed, shown at launch while the check runs again.
    static let lastLicensee = "lastLicensee"
    /// AI analysis: turned on by the user (off until then), the last credit balance and levels the server gave
    /// (with when), the chosen level, and whether to use the user's own Anthropic key (the key is in the Keychain).
    static let aiEnabled = "aiAnalysisEnabled"
    static let aiCredits = "aiAnalysisCredits"
    static let aiLevels = "aiAnalysisLevels"
    static let aiCreditsCheckedAt = "aiAnalysisCreditsCheckedAt"
    static let aiLevel = "aiAnalysisLevel"
    static let aiUseOwnKey = "aiAnalysisUseOwnKey"
    /// Without Pro: this Mac has had its one free analysis (the server counts it too, and has the last word).
    static let aiFreeUsed = "aiAnalysisFreeUsed"
    /// AI as part of the scan: the yes without Pro (for the free analysis), the yes with Pro (after every scan), and
    /// whether the question was closed with a no.
    static let aiFreeAgreed = "aiAnalysisFreeAgreed"
    static let aiWithScan = "aiAnalysisWithScan"
    static let aiAskClosedFree = "aiAnalysisAskClosedFree"
    static let aiAskClosedPro = "aiAnalysisAskClosedPro"
    /// The folders the user left out of AI analysis (JSON, on this Mac only).
    static let aiLeftOut = "aiAnalysisLeftOut"
}

/// Run from the disk image or from Downloads, Kipple can't update itself (Sparkle needs a stable place), and macOS
/// forgets its Full Disk Access when the disk image is ejected. So on such a launch Kipple offers, once per launch,
/// to move itself to Applications and reopen from there.
@MainActor
enum AppMover {
    static func offerIfNeeded() {
        // CI launches builds from its build folder (smoke test, real-disk scan): never block those on a question.
        guard ProcessInfo.processInfo.environment["CI"] == nil else { return }
        let here = Bundle.main.bundleURL.standardizedFileURL.resolvingSymlinksInPath()
        let path = here.path
        let applications = ["/Applications/", FileManager.default.homeDirectoryForCurrentUser.path + "/Applications/"]
        guard !applications.contains(where: { path.hasPrefix($0) }) else { return }

        let alert = NSAlert()
        alert.messageText = "Move Kipple to your Applications folder?"
        let fromImage = path.contains("/AppTranslocation/") || path.hasPrefix("/Volumes/")
        alert.informativeText = "Kipple is running from " + (fromImage ? "the downloaded disk image" : "outside Applications")
            + ". From Applications it can update itself, and macOS remembers that you let it see your Mac."
        alert.addButton(withTitle: "Move to Applications")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let target = URL(fileURLWithPath: "/Applications").appendingPathComponent(here.lastPathComponent)
        let fm = FileManager.default
        do {
            // An older Kipple already there goes to the Trash (recoverable), never deleted.
            if fm.fileExists(atPath: target.path) { try fm.trashItem(at: target, resultingItemURL: nil) }
            try fm.copyItem(at: here, to: target)
        } catch {
            let failed = NSAlert()
            failed.messageText = "Kipple couldn't move itself"
            failed.informativeText = "Drag Kipple into the Applications folder in Finder, then open it from there. (\(error.localizedDescription))"
            failed.runModal()
            NSWorkspace.shared.activateFileViewerSelecting([here])
            return
        }
        relaunch(target)
    }

    /// Quit this one, then open `app` a moment later (Kipple allows one running copy: the new one would otherwise
    /// find this one still running and step aside).
    static func relaunch(_ app: URL = Bundle.main.bundleURL) {
        let reopen = Process()
        reopen.executableURL = URL(fileURLWithPath: "/bin/sh")
        reopen.arguments = ["-c", "sleep 1.5; /usr/bin/open \"$0\"", app.path]
        try? reopen.run()
        NSApp.terminate(nil)
    }
}
