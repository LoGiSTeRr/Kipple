#if DEBUG
import SwiftUI
import AppKit
import KippleCore

/// Debug-only. With `KIPPLE_RENDER_SCREENSHOTS=/some/dir` set, the app renders every screen with
/// realistic sample data, in light and dark mode, writes PNGs and quits. CI uses this so the UI can
/// be reviewed from any machine (see the `ci-logs` branch, folder `screenshots/`).
@MainActor
enum ScreenshotRenderer {
    nonisolated static func log(_ message: String) {
        FileHandle.standardError.write(Data((message + "\n").utf8))
    }

    /// `KIPPLE_SCAN_BENCHMARK=1`: scan this Mac for real (read-only), print what was found and how long it took, quit.
    static func runBenchmarkIfRequested() {
        guard ProcessInfo.processInfo.environment["KIPPLE_SCAN_BENCHMARK"] != nil else { return }
        Task.detached {
            let started = Date()
            let fda = FullDiskAccess.isGranted()
            guard let catalog = try? CatalogLoader.loadDefault().catalog else { log("catalog failed"); exit(2) }
            let progress = ScanProgress()
            let scanner = DiskScanner(catalog: catalog, environment: ScanEnvironment(fullDiskAccess: fda))
            do {
                let report = try await scanner.scan(progress: progress)
                let p = progress.snapshot
                var lines = [
                    "# Real-disk scan benchmark",
                    "",
                    "- Duration: \(String(format: "%.1f", Date().timeIntervalSince(started))) s",
                    "- Files measured: \(p.filesVisited), \(p.bytesMeasured.byteString)",
                    "- Jobs: \(p.completedJobs)/\(p.totalJobs)",
                    "- Full Disk Access: \(fda)",
                    "- Disk: \(report.disk.map { "\($0.usedBytes.byteString) used of \($0.totalBytes.byteString), \($0.availableBytes.byteString) free" } ?? "unknown")",
                    "- Found by culprits: \(report.culpritBytes.byteString); context: \(report.contextBytes.byteString); unexplained: \(report.unexplainedBytes.byteString)",
                    "- Of that, macOS itself: \(report.macOSBytes.byteString) (\(report.systemBytes == nil ? "estimated, the system volume couldn't be measured" : "measured from the system volume")); \(report.privateTitle.lowercased()): \(report.privateBytes.byteString)",
                    "- System volume probe: \(DiskInfo.systemVolumeProbe())",
                    "",
                    "| Culprit | Status | Size | Items | Biggest item |",
                    "|---|---|---|---|---|",
                ]
                for r in report.results {
                    let status: String = switch r.status {
                    case .found: "found"
                    case .empty: "empty"
                    case .needsFullDiskAccess: "needs FDA"
                    case .unreadable: "unreadable"
                    case .unavailable(let why): "unavailable: \(why)"
                    }
                    let biggest = r.items.first.map { "\($0.title) (\($0.bytes.byteString))" } ?? "–"
                    lines.append("| \(r.culprit.id) | \(status) | \(r.sizeIsKnown ? r.totalBytes.byteString : "?") | \(r.items.count) | \(biggest) |")
                }
                lines.append("")
                lines += report.context.map { "- Context \($0.name): \($0.bytes.byteString)" }
                print(lines.joined(separator: "\n"))
                exit(0)
            } catch {
                log("scan failed: \(error)")
                exit(1)
            }
        }
    }

    static func runIfRequested() {
        guard let path = ProcessInfo.processInfo.environment["KIPPLE_RENDER_SCREENSHOTS"] else { return }
        log("screenshot renderer starting: \(path)")
        // Let SwiftUI finish launching (its own windows, scenes) before we start.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            MainActor.assumeIsolated {
                log("rendering…")
                render(to: URL(fileURLWithPath: path))
                log("done")
                // Leave no trace: previews set "welcome seen" etc.
                if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
                exit(0)
            }
        }
    }

    struct Shot {
        var name: String
        var size: CGSize
        var setup: (AppModel) -> Void
        var view: () -> AnyView
    }

    /// A filmstrip: one model, several frames. Each frame's step moves the scene on (the jar's pretend clock,
    /// or the sort's progress) and may return the desk's film progress.
    struct Film {
        var name: String
        var size: CGSize
        var setup: (AppModel) -> Void
        var view: () -> AnyView
        var frames: [(label: String, step: (AppModel) -> Double?)]
    }

    static func render(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        log("building sample data")
        let sample = SampleData()
        log("sample data ready: \(sample.catalog.culprits.count) culprits")

        let scenes: [Shot] = [
            Shot(name: "01-welcome", size: CGSize(width: 920, height: 780),
                  setup: { $0.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .idle, fullDiskAccess: false, welcome: true) },
                  view: { AnyView(RootView()) }),
            // Right after Start, before the scan: Full Disk Access, asked for properly.
            Shot(name: "01b-access", size: CGSize(width: 1000, height: 860),
                  setup: { $0.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .idle, fullDiskAccess: false, welcome: false) },
                  view: { AnyView(AccessStepView()) }),
            Shot(name: "02-scanning", size: CGSize(width: 980, height: 760),
                  setup: {
                      var p = ScanProgress.Snapshot()
                      p.filesVisited = 412_883; p.bytesMeasured = 96_400_000_000
                      p.completedJobs = 61; p.totalJobs = 140; p.currentName = "App caches"
                      $0.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .scanning, progress: p,
                                     fullDiskAccess: false, welcome: false)
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "03-results-free", size: CGSize(width: 980, height: 2300),
                  setup: { $0.loadPreview(report: sample.report(fda: false), disk: sample.disk, license: .free,
                                          phase: .finished, fullDiskAccess: false, welcome: false) },
                  view: { AnyView(MainView()) }),
            Shot(name: "04-emergency-pro", size: CGSize(width: 980, height: 1000),
                  setup: { $0.loadPreview(report: sample.report(fda: true), disk: sample.lowDisk,
                                          license: .pro(licensee: "License 7F2A"), phase: .finished,
                                          fullDiskAccess: true, welcome: false) },
                  view: { AnyView(MainView()) }),
            Shot(name: "04b-storage-cleaned", size: CGSize(width: 980, height: 760),
                  setup: { m in
                      sample.loaded(m)
                      m.previewCleanedSafe()
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "04c-storage-hover", size: CGSize(width: 980, height: 700),
                  setup: { m in
                      sample.loaded(m)
                      m.jar.previewHover()
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "04d-storage-drag", size: CGSize(width: 980, height: 700),
                  setup: { m in
                      sample.loaded(m)
                      m.jar.previewDrag()
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "04e-storage-compact", size: CGSize(width: 700, height: 980),
                  setup: sample.loaded,
                  view: { AnyView(MainView()) }),
            Shot(name: "04f-storage-dust", size: CGSize(width: 980, height: 700),
                  setup: { m in
                      sample.loaded(m)
                      m.jar.previewDust()
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "04g-storage-rescan", size: CGSize(width: 980, height: 700),
                  setup: { m in
                      sample.loaded(m)
                      m.phase = .scanning
                      m.jar.beginScan()
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "05-detail-review", size: CGSize(width: 660, height: 680),
                  setup: sample.loaded,
                  view: { AnyView(DetailHost(id: "ios-backups")) }),
            Shot(name: "06-detail-safe", size: CGSize(width: 660, height: 680),
                  setup: sample.loaded,
                  view: { AnyView(DetailHost(id: "app-caches")) }),
            Shot(name: "07-detail-guide", size: CGSize(width: 660, height: 680),
                  setup: sample.loaded,
                  view: { AnyView(DetailHost(id: "photos-library")) }),
            Shot(name: "08-confirm-trash", size: CGSize(width: 580, height: 620),
                  setup: sample.loaded,
                  view: { AnyView(FixConfirmationView(plans: sample.safePlans())) }),
            Shot(name: "09-confirm-permanent", size: CGSize(width: 580, height: 620),
                  setup: sample.loaded,
                  view: { AnyView(FixConfirmationView(plans: sample.snapshotPlans())) }),
            Shot(name: "10-result", size: CGSize(width: 520, height: 420),
                  setup: sample.loaded,
                  view: { AnyView(FixResultView(summary: sample.summary())) }),
            Shot(name: "11-full-disk-access", size: CGSize(width: 580, height: 740),
                  setup: sample.loaded,
                  view: { AnyView(FullDiskAccessView()) }),
            // 640 tall: the sheet must fit the smallest window (it once didn't, and "Not now" took no clicks).
            Shot(name: "12-license", size: CGSize(width: 640, height: 640),
                  setup: { $0.loadPreview(report: sample.report(fda: false), disk: sample.disk, license: .free,
                                          phase: .finished, fullDiskAccess: false, welcome: false) },
                  view: { AnyView(LicenseView()) }),
            Shot(name: "12b-license-pro", size: CGSize(width: 640, height: 390),   // the sheet is as tall as its content
                  setup: sample.loaded,
                  view: { AnyView(LicenseView()) }),
            Shot(name: "13b-settings-free", size: CGSize(width: 520, height: 560),
                  setup: { $0.loadPreview(report: sample.report(fda: false), disk: sample.disk, license: .free,
                                          phase: .finished, fullDiskAccess: false, welcome: false) },
                  view: { AnyView(SettingsView().environment(UpdaterModel())) }),
            Shot(name: "13-settings", size: CGSize(width: 520, height: 560),
                  setup: sample.loaded,
                  view: { AnyView(SettingsView().environment(UpdaterModel())) }),
            Shot(name: "14-menu-bar", size: CGSize(width: 320, height: 330),
                  setup: {
                      sample.loaded($0)
                      $0.growthAlerts = sample.alerts
                      $0.lastWatchCheck = Date().addingTimeInterval(-1800)
                  },
                  view: { AnyView(MenuBarView()) }),
            Shot(name: "15-app-storage", size: CGSize(width: 1200, height: 860),
                  setup: { m in
                      sample.loaded(m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: sample.tidyPlan(), phase: .ready)
                      m.sidebarSelection = .storage
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "16-tidy-choose", size: CGSize(width: 1200, height: 860),
                  setup: { m in
                      sample.loaded(m)
                      m.tidy.loadPreview(settings: nil, folder: sample.downloads, plan: nil, phase: .idle)
                      m.sidebarSelection = .tidy(sample.downloads.path)
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "17-tidy-read", size: CGSize(width: 1200, height: 860),
                  setup: { m in
                      sample.loaded(m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: nil, phase: .idle)
                      m.sidebarSelection = .tidy(sample.downloads.path)
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "18-tidy-ready", size: CGSize(width: 1200, height: 1100),
                  setup: { m in
                      sample.loaded(m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: sample.tidyPlan(), phase: .ready)
                      m.sidebarSelection = .tidy(sample.downloads.path)
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "18b-tidy-reading", size: CGSize(width: 1200, height: 860),
                  setup: { m in
                      sample.loaded(m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: nil, phase: .idle)
                      m.tidy.previewReading(sample.downloads, files: sample.tidyPlan().items.map(\.source))
                      m.sidebarSelection = .tidy(sample.downloads.path)
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "18c-tidy-sorted", size: CGSize(width: 1200, height: 860),
                  setup: { m in
                      sample.loaded(m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: sample.tidyPlan(), phase: .ready)
                      m.tidy.previewSorted(sample.downloads)
                      m.sidebarSelection = .tidy(sample.downloads.path)
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "18d-tidy-ready-narrow", size: CGSize(width: 900, height: 860),
                  setup: { m in
                      sample.loaded(m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: sample.tidyPlan(), phase: .ready)
                      m.sidebarSelection = .tidy(sample.downloads.path)
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "19-duplicates", size: CGSize(width: 1200, height: 900),
                  setup: { m in
                      sample.loaded(m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: nil, phase: .idle,
                                         duplicates: sample.duplicates())
                      m.sidebarSelection = .duplicates
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "20-history", size: CGSize(width: 1200, height: 900),
                  setup: { m in
                      sample.loaded(m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: nil, phase: .idle,
                                         batches: sample.batches())
                      m.sidebarSelection = .history
                  },
                  view: { AnyView(AppShell()) }),
            // Hovering one of the grey stones without Full Disk Access: its part, and the whole.
            Shot(name: "04h-storage-hover-private", size: CGSize(width: 980, height: 700),
                  setup: { m in
                      m.loadPreview(report: sample.report(fda: false), disk: sample.disk, license: .free,
                                    phase: .finished, fullDiskAccess: false, welcome: false)
                      m.jar.previewHoverPrivate()
                  },
                  view: { AnyView(MainView()) }),
            // The leftovers of an app that's gone (what the first tester cleaned).
            Shot(name: "06b-detail-leftovers", size: CGSize(width: 660, height: 680),
                  setup: sample.loaded,
                  view: { AnyView(DetailHost(id: "leftovers")) }),
            // A click on a grey stone (a popover in the app): what it is, and what to do.
            Shot(name: "22-jar-info-private", size: CGSize(width: 380, height: 300),
                  setup: { $0.loadPreview(report: sample.report(fda: false), disk: sample.disk, license: .free,
                                          phase: .finished, fullDiskAccess: false, welcome: false) },
                  view: { AnyView(JarInfoView(info: JarInfo(id: "private#0", kind: .hidden, bytes: 162 * sample.gb, anchor: .center))) }),
            Shot(name: "22b-jar-info-macos", size: CGSize(width: 380, height: 300),
                  setup: sample.loaded,
                  view: { AnyView(JarInfoView(info: JarInfo(id: "system#0", kind: .system, bytes: 14 * sample.gb, anchor: .center))) }),
            Shot(name: "22c-jar-info-apps", size: CGSize(width: 380, height: 300),
                  setup: sample.loaded,
                  view: { AnyView(JarInfoView(info: JarInfo(id: "apps#0", kind: .apps, bytes: 41 * sample.gb, anchor: .center))) }),
            // "Continue without it": are you sure?
            Shot(name: "01c-access-skip", size: CGSize(width: 560, height: 560),
                  setup: { $0.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .idle, fullDiskAccess: false, welcome: false) },
                  view: { AnyView(SkipAccessView(turnOn: {}, skip: {})) }),
            // Talk to Daniel: the first visit, then a conversation.
            Shot(name: "21-support-new", size: CGSize(width: 1200, height: 860),
                  setup: { m in
                      sample.loaded(m)
                      m.support.loadPreview([])
                      m.sidebarSelection = .support
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "21b-support-chat", size: CGSize(width: 1200, height: 860),
                  setup: { m in
                      sample.loaded(m)
                      m.support.loadPreview([
                          SupportMessage(id: "1", from: "you", text: "Love the jar! Where do sorted files go by default?", at: "2026-12-16T21:04:00Z"),
                          SupportMessage(id: "2", from: "daniel", text: "Thank you! Into Documents, one folder per kind (Invoices, Receipts, Travel…). You can change it in Settings › Tidy.", at: "2026-12-16T21:31:00Z"),
                          SupportMessage(id: "3", from: "you", text: "Perfect, found it. Thanks!", at: "2026-12-16T21:33:00Z"),
                      ], email: "anna@example.com")
                      m.sidebarSelection = .support
                  },
                  view: { AnyView(AppShell()) }),
        ]

        // Filmstrips of the motion (light only): the jar's pour and reveal, dust into the Trash, files flying into folders.
        func advance(_ seconds: Double) -> (AppModel) -> Double? { { $0.jar.filmAdvance(by: seconds); return nil } }
        func sortAt(_ p: Double) -> (AppModel) -> Double? { { $0.tidy.previewSortFilm(sample.downloads, progress: p); return p } }
        let films: [Film] = [
            Film(name: "F1-jar-pour", size: CGSize(width: 980, height: 700),
                 setup: { m in
                     sample.loaded(m)
                     if let report = m.report { m.jar.filmPour(report: report, disk: m.disk) }
                 },
                 view: { AnyView(MainView()) },
                 frames: [("0.25s", advance(0.25)), ("0.60s", advance(0.35)), ("1.00s", advance(0.4)),
                          ("1.60s", advance(0.6)), ("2.60s", advance(1.0)), ("4.50s", advance(1.9))]),
            Film(name: "F2-jar-dust", size: CGSize(width: 980, height: 700),
                 setup: { m in
                     sample.loaded(m)
                     m.jar.filmStart()
                     m.previewCleanedSafe()
                 },
                 view: { AnyView(MainView()) },
                 frames: [("0.20s", advance(0.2)), ("0.55s", advance(0.35)), ("0.95s", advance(0.4)),
                          ("1.50s", advance(0.55)), ("2.40s", advance(0.9))]),
            Film(name: "F3-desk-sort", size: CGSize(width: 1200, height: 860),
                 setup: { m in
                     sample.loaded(m)
                     m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: sample.tidyPlan(), phase: .ready)
                     m.sidebarSelection = .tidy(sample.downloads.path)
                 },
                 view: { AnyView(AppShell()) },
                 frames: [("10pct", sortAt(0.1)), ("30pct", sortAt(0.3)), ("50pct", sortAt(0.5)),
                          ("75pct", sortAt(0.75)), ("100pct", sortAt(1.0))]),
        ]
        for film in films {
            let model = AppModel()
            film.setup(model)
            for frame in film.frames {
                let progress = frame.step(model)
                let root = film.view()
                    .environment(model)
                    .environment(model.tidy)
                    .environment(\.deskFilm, progress)
                    .frame(width: film.size.width, height: film.size.height, alignment: .top)
                    .background(Color(nsColor: .windowBackgroundColor))
                snapshot(root, size: film.size, appearance: NSAppearance(named: .aqua),
                         to: dir.appendingPathComponent("\(film.name)-\(frame.label)-light.png"))
                log("rendered \(film.name) \(frame.label)")
            }
        }

        for (suffix, appearanceName) in [("light", NSAppearance.Name.aqua), ("dark", NSAppearance.Name.darkAqua)] {
            for scene in scenes {
                log("\(scene.name)-\(suffix): model")
                let model = AppModel()
                scene.setup(model)
                let root = scene.view()
                    .environment(model)
                    .environment(model.tidy)
                    .frame(width: scene.size.width, height: scene.size.height, alignment: .top)
                    .background(Color(nsColor: .windowBackgroundColor))
                snapshot(root, size: scene.size, appearance: NSAppearance(named: appearanceName),
                               to: dir.appendingPathComponent("\(scene.name)-\(suffix).png"))
                log("rendered \(scene.name)-\(suffix)")
            }
        }
    }

    static func snapshot(_ view: some View, size: CGSize, appearance: NSAppearance?, to url: URL) {
        log("  hosting view")
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(origin: .zero, size: size)
        log("  window")
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = appearance
        window.contentView = hosting
        window.setContentSize(size)
        // Key + active, so prominent buttons render in the accent colour like in real use.
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        log("  settle")
        // Spin the run loop so SwiftUI lays out, loads fonts and finishes first-frame work.
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        hosting.layoutSubtreeIfNeeded()
        log("  capture")
        if let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) {
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
            let data = rep.representation(using: .png, properties: [:])
            do {
                try data?.write(to: url)
            } catch {
                log("  write failed: \(error)")
            }
        } else {
            log("  no bitmap rep")
        }
        window.orderOut(nil)
        window.contentView = nil
    }
}

/// Sheets read results from the model by id, like the real app does.
private struct DetailHost: View {
    let id: String
    @Environment(AppModel.self) private var model
    var body: some View {
        if let result = model.result(id: id) { CulpritDetailView(result: result) }
    }
}

/// Realistic numbers for a full 500 GB MacBook.
@MainActor
struct SampleData {
    let catalog = (try? CatalogLoader.loadDefault().catalog) ?? CulpritCatalog(schemaVersion: 1, catalogVersion: 0, culprits: [])
    let disk = DiskInfo(totalBytes: 494_380_000_000, availableBytes: 38_200_000_000)
    let lowDisk = DiskInfo(totalBytes: 494_380_000_000, availableBytes: 6_400_000_000)
    let gb: Int64 = 1_000_000_000

    func loaded(_ model: AppModel) {
        model.loadPreview(report: report(fda: true), disk: disk, license: .pro(licensee: "License 7F2A"),
                          phase: .finished, fullDiskAccess: true, welcome: false)
    }

    var alerts: [GrowthAlert] {
        [GrowthAlert(culpritID: "whatsapp-media", name: "WhatsApp photos & videos", grownBytes: 14 * gb,
                     since: Date().addingTimeInterval(-7 * 86_400)),
         GrowthAlert(culpritID: "xcode-derived-data", name: "Xcode build files", grownBytes: 6 * gb,
                     since: Date().addingTimeInterval(-7 * 86_400))]
    }

    private func item(_ title: String, _ gbSize: Double, subtitle: String? = nil, bundleID: String? = nil,
                      suggested: Bool = true, path: String? = nil, modified: Date? = nil) -> ScanItem {
        ScanItem(id: path ?? title, title: title, subtitle: subtitle,
                 url: URL(fileURLWithPath: path ?? "/tmp/\(title)"), bundleID: bundleID,
                 bytes: Int64(gbSize * Double(gb)), modified: modified, isSuggested: suggested)
    }

    func report(fda: Bool) -> ScanReport {
        func result(_ id: String, _ items: [ScanItem], status: CulpritStatus = .found, note: String? = nil) -> CulpritResult? {
            guard let c = catalog.culprit(id: id) else { return nil }
            return CulpritResult(culprit: c, status: status, items: items, note: note)
        }
        var results: [CulpritResult?] = [
            result("adobe-media-cache", [item("Media Cache Files", 137.2), item("Media Cache database", 2.1)]),
            result("xcode-derived-data", [item("Kipple-fhqzvbwk", 9.8), item("Weather-abcxyz", 6.2), item("OldProject-qqq", 4.4)]),
            result("app-caches", [item("Spotify", 7.9, bundleID: "com.spotify.client"),
                                  item("Google Chrome", 3.2, bundleID: "com.google.Chrome"),
                                  item("Slack", 1.4, bundleID: "com.tinyspeck.slackmacgap"),
                                  item("Figma", 0.9, bundleID: "com.figma.Desktop")]),
            result("macos-installers", [item("Install macOS Sequoia", 14.8)]),
            result("package-caches", [item("Homebrew", 4.1), item("npm", 2.7), item("Gradle", 1.9)]),
            result("aerial-videos", [item("Tahoe Day", 1.1), item("Sequoia Night", 0.9), item("Coastal Fog", 0.8)]),
            result("logs", [item("DiagnosticReports", 0.6), item("JetBrains", 0.4)]),
            result("ios-backups", [item("Anna's iPhone", 64.2, subtitle: "iPhone 15 Pro · Backed up 3 March 2026", suggested: false),
                                   item("Old iPad", 21.7, subtitle: "iPad Air · Backed up 12 June 2022", suggested: false)]),
            result("simulator-runtimes", [item("iOS 17.2", 7.1, subtitle: "No simulators use this", suggested: true),
                                          item("iOS 18.4", 8.3, subtitle: "Used by 4 simulators", suggested: false)]),
            result("docker-disk", [item("Docker disk", 31.4)]),
            result("leftovers", [item("com.oldvendor.photoeditor", 3.8, suggested: false, modified: date(2024, 2, 2))]),
            result("tm-snapshots", [
                ScanItem(id: "2026-12-08-101010", title: "Snapshot from 8 Dec 2026 at 10:10", token: "2026-12-08-101010"),
                ScanItem(id: "2026-12-09-091500", title: "Snapshot from 9 Dec 2026 at 09:15", token: "2026-12-09-091500"),
            ], note: "macOS doesn't say how much space these use. It also removes them by itself when space runs low."),
            result("trash", [item("Everything in the Trash", 5.3)]),
            result("photos-library", [item("Photos Library", 88.5)]),
            result("messages-attachments", [item("Attachments", 23.6)]),
            result("spotlight-index", [], status: .unreadable),
        ]
        if !fda {
            results = results.map { r in
                guard let r, r.culprit.needsFullDiskAccess else { return r }
                return CulpritResult(culprit: r.culprit, status: .needsFullDiskAccess)
            }
            results.append(result("whatsapp-media", [], status: .needsFullDiskAccess))
            results.append(result("mail-downloads", [], status: .needsFullDiskAccess))
        } else {
            results.append(result("whatsapp-media", [item("Family group", 9.4), item("Work chat", 4.6)]))
        }
        let all = results.compactMap { $0 }.sorted { $0.totalBytes > $1.totalBytes }
        return ScanReport(
            results: all,
            context: [ContextBucket(id: "apps", name: "Apps", symbol: "app", bytes: 41 * gb),
                      ContextBucket(id: "personal", name: "Your files", symbol: "person", bytes: 62 * gb,
                                    note: fda ? nil : "Desktop, Documents and Downloads are counted once Full Disk Access is on.")],
            disk: disk, fullDiskAccess: fda, duration: 38, systemBytes: 14 * gb
        )
    }

    func safePlans() -> [FixPlan] {
        let r = report(fda: true)
        return r.found.filter { $0.culprit.risk == .safe && $0.culprit.fix == .trash && !$0.culprit.needsAdmin }
            .prefix(3).map { FixPlan(culprit: $0.culprit, items: $0.items) }
    }

    func snapshotPlans() -> [FixPlan] {
        report(fda: true).found.filter { $0.culprit.id == "tm-snapshots" }
            .map { FixPlan(culprit: $0.culprit, items: $0.items) }
    }

    func summary() -> FixSummary {
        let plans = safePlans()
        return FixSummary(reports: plans.map { FixReport(culprit: $0.culprit, succeeded: $0.items, failed: [], movedToTrash: true) })
    }

    // MARK: Tidy samples

    var downloads: TidyFolder { TidyFolder(path: "/Users/anna/Downloads") }
    private var docs: URL { URL(fileURLWithPath: "/Users/anna/Documents", isDirectory: true) }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        DateComponents(calendar: .init(identifier: .gregorian), year: y, month: m, day: d, hour: 12).date!
    }

    func tidyPlan() -> TidyPlan {
        func item(_ old: String, _ new: String?, _ kind: FileKind, _ org: String? = nil, _ amount: String? = nil,
                  _ currency: String = "$", _ when: Date? = nil, status: TidyItem.Status = .ready, size: Int64 = 240_000) -> TidyItem {
            let insight = Insight(kind: kind, confidence: status == .notSure ? 0.3 : 0.9, date: when, organization: org,
                                  amount: amount.map { Money(amount: Decimal(string: $0)!, currency: currency) })
            return TidyItem(source: downloads.url.appendingPathComponent(old), insight: insight, status: status,
                            newName: new ?? old,
                            destinationFolder: status == .notSure ? downloads.url : docs.appendingPathComponent(kind.folderName),
                            size: size, isIncluded: status != .notSure)
        }
        let items = [
            item("168623.pdf", "Kitepost Hosting invoice $1,511.52 2026-10-09.pdf", .invoice, "Kitepost Hosting", "1511.52", "$", date(2026, 10, 9)),
            item("document (20).pdf", "Western Power invoice £84.20 2026-10-29.pdf", .invoice, "Western Power", "84.20", "£", date(2026, 10, 29)),
            item("Receipt_9217889.pdf", "ZipRide receipt €27.75 2026-11-02.pdf", .receipt, "ZipRide", "27.75", "€", date(2026, 11, 2)),
            item("document.pdf", "Indus Airways ticket 2026-11-16.pdf", .ticket, "Indus Airways", nil, "$", date(2026, 11, 16)),
            item("scan0004.pdf", "Contract 2026-09-01.pdf", .contract, nil, nil, "$", date(2026, 9, 1)),
            item("statement_oct.pdf", "Northbank bank statement 2026-10-31.pdf", .bankStatement, "Northbank", nil, "$", date(2026, 10, 31)),
            item("IMG_4240.HEIC", "Photo 2026-11-04 at 19.22.10.HEIC", .photo, nil, nil, "$", date(2026, 11, 4)),
            item("Screenshot 2026-11-28 at 10.14.03.png", nil, .screenshot, status: .nameKept),
            item("Notion-3.12.0.dmg", nil, .installer, status: .nameKept, size: 98_000_000),
            item("Figma-124.5.dmg", nil, .installer, status: .nameKept, size: 210_000_000),
            item("tax-pack-2025.zip", nil, .archive, status: .nameKept),
            item("budget-q4.xlsx", nil, .spreadsheet, status: .nameKept),
            item("x7f2a9.bin", nil, .other, status: .notSure),
        ]
        return TidyPlan(folder: downloads.url, items: items, skipped: [("movie.mp4.crdownload", "It's still downloading.")])
    }

    func duplicates() -> [DuplicateGroup] {
        let home = "/Users/anna"
        func group(_ name: String, _ size: Int64, _ paths: [String]) -> DuplicateGroup {
            let files = paths.map { DuplicateFile(url: URL(fileURLWithPath: "\(home)/\($0)/\(name)")) }
            return DuplicateGroup(id: name, size: size, files: files, keep: files[0].url)
        }
        return [
            group("Holiday video.mov", 1_840_000_000, ["Movies", "Downloads", "Desktop"]),
            group("Figma-124.5.dmg", 210_000_000, ["Downloads", "Desktop"]),
            group("Thesis final.pdf", 18_400_000, ["Documents", "Downloads", "Desktop", "Documents/Old"]),
        ]
    }

    func batches() -> [ChangeBatch] {
        let d = downloads.path
        let changes = [
            FileChange(kind: .move, from: "\(d)/168623.pdf", to: "\(docs.path)/Invoices/Kitepost Hosting invoice $1,511.52 2026-10-09.pdf",
                       bytes: 240_000, folderLabel: "Invoices"),
            FileChange(kind: .move, from: "\(d)/IMG_4240.HEIC", to: "\(docs.path)/Pictures/Photo 2026-11-04 at 19.22.10.HEIC",
                       bytes: 3_200_000, folderLabel: "Pictures"),
            FileChange(kind: .move, from: "\(d)/Notion-3.12.0.dmg", to: "\(docs.path)/Installers/Notion-3.12.0.dmg",
                       bytes: 98_000_000, folderLabel: "Installers"),
            FileChange(kind: .move, from: "\(d)/document.pdf", to: "\(docs.path)/Travel/Indus Airways ticket 2026-11-16.pdf",
                       bytes: 120_000, folderLabel: "Travel", undone: true),
        ]
        return [
            ChangeBatch(date: Date().addingTimeInterval(-600), title: "Tidied Downloads", changes: changes),
            ChangeBatch(date: Date().addingTimeInterval(-86_400), title: "Auto-tidied Downloads", changes: Array(changes.prefix(2)),
                        isAutomatic: true),
            ChangeBatch(date: Date().addingTimeInterval(-3 * 86_400), title: "Removed duplicate copies",
                        changes: [FileChange(kind: .trash, from: "\(d)/Figma-124.5.dmg", to: "/Users/anna/.Trash/Figma-124.5.dmg",
                                             bytes: 210_000_000, folderLabel: "Trash")]),
        ]
    }
}
#endif
