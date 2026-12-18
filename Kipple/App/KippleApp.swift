import SwiftUI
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
                    AppDelegate.undoBatch = { model.tidy.undoBatch(id: $0) }
                }
                .environment(model)
                .environment(model.tidy)
                .environment(updater)
                .frame(minWidth: 900, minHeight: 620)
        }
        .defaultSize(width: 1120, height: 800)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") { updater.checkForUpdates() }
                    .disabled(!updater.isAvailable)
                LicenseMenuButton(model: model)
            }
            CommandGroup(after: .sidebar) {
                GoButtons(model: model)
            }
            CommandGroup(replacing: .help) {
                Link("Kipple Help", destination: URL(string: "https://kippleclean.app/#faq")!)
                Button("Show the Storage Tip Again") { UserDefaults.standard.set(false, forKey: "jarHintSeen") }
                Link("Privacy", destination: URL(string: "https://kippleclean.app/privacy.html")!)
                Divider()
                TalkButton(model: model)
            }
            CommandGroup(after: .newItem) {
                Button("Scan Again") { model.startScan() }
                    .keyboardShortcut("r")
                    .disabled(model.phase == .scanning || !model.hasSeenWelcome || model.isFixing || model.tidy.isBusy)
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
        .disabled(!model.hasSeenWelcome)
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
        .disabled(!model.hasSeenWelcome)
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
            model.sidebarSelection = .support
        }
        .disabled(!model.hasSeenWelcome)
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

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let culprit = info["culpritID"] as? String
        let batch = info["batchID"] as? String
        let action = response.actionIdentifier
        await MainActor.run {
            if action == KippleNotifications.undoAction, let batch {
                Self.undoBatch(batch)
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
        #endif
        #if DEBUG
        ScreenshotRenderer.runIfRequested()
        ScreenshotRenderer.runBenchmarkIfRequested()
        FlowTests.runIfRequested()
        HeroVideo.runIfRequested()
        #endif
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
}
