import SwiftUI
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
            }
            CommandGroup(after: .newItem) {
                Button("Scan Again") { model.startScan() }
                    .keyboardShortcut("r")
                    .disabled(model.phase == .scanning || !model.hasSeenWelcome)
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

private struct OpenLogButton: View {
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button("Removal Log") { openWindow(id: WindowID.log) }
            .keyboardShortcut("l", modifiers: [.command, .shift])
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        ScreenshotRenderer.runIfRequested()
        ScreenshotRenderer.runBenchmarkIfRequested()
        FlowTests.runIfRequested()
        HeroVideo.runIfRequested()
        #endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running in the menu bar when the watcher is on.
        !UserDefaults.standard.bool(forKey: DefaultsKey.menuBarActive)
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
