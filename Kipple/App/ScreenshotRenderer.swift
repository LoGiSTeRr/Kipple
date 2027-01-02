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
            let scanner = DiskScanner(catalog: catalog, environment: ScanEnvironment(fullDiskAccess: fda, measureRest: true))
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
                lines += restLines(report: report)
                lines += await unknownSpaceLines(report: report, catalog: catalog, fullDiskAccess: fda)
                print(lines.joined(separator: "\n"))
                exit(0)
            } catch {
                log("scan failed: \(error)")
                exit(1)
            }
        }
    }

    /// The benchmark's second part: where the rest of the Mac is, and which stones the jar gets.
    nonisolated static func restLines(report: ScanReport) -> [String] {
        let rest = report.privateBytes
        let places = report.rest?.places ?? []
        let measured = places.reduce(Int64(0)) { $0 + $1.bytes }
        let share = rest > 0 ? String(format: "%.1f%%", Double(measured) / Double(rest) * 100) : "–"
        let home = FileManager.default.homeDirectoryForCurrentUser
        let names = DigestBuilder.defaultRedactions()
        func cell(_ text: String) -> String {
            DigestBuilder.redact(text, home: home, names: names).replacingOccurrences(of: "|", with: "\\|")
        }
        var lines = [
            "",
            "## The rest of the Mac",
            "",
            "- Not on the list, an app, a file of the user's or macOS: \(rest.byteString)",
            "- Measured folder by folder: \(measured.byteString) (\(share)); left over: \((report.rest?.unseenBytes ?? 0).byteString)",
            "- Other accounts: \(report.rest?.otherAccounts ?? 0)",
            "",
            "| Place | Size | Biggest in it |",
            "|---|---|---|",
        ]
        lines += report.places.map { "| \($0.name) | \($0.bytes.byteString) | \(cell(SpacePart.line($0.parts, count: 6) ?? "–")) |" }
        let stones = PebbleBuilder.pebbles(from: report)
        lines += ["", "### The jar: \(stones.count) stones, \(stones.filter(\.isSlice).count) of them without a name of their own", "",
                  "| Stone | Kind | Size | In it |", "|---|---|---|---|"]
        for s in stones.sorted(by: { $0.bytes > $1.bytes }) where s.culpritID == nil {
            lines.append("| \(cell(s.title)) | \(cell("\(s.kind)")) | \(s.bytes.byteString) | \(cell(SpacePart.line(s.contents, count: 4) ?? "–")) |")
        }
        return lines
    }

    /// The benchmark's third part, the "AI analysis off" baseline: how much of the used space Kipple can name, and
    /// the big folders it can't (what "Kipple doesn't recognize these" lists, and what AI analysis would be asked
    /// about). Paths are redacted the way AI analysis redacts them.
    nonisolated static func unknownSpaceLines(report: ScanReport, catalog: CulpritCatalog, fullDiskAccess: Bool) async -> [String] {
        let used = report.disk?.usedBytes ?? 0
        let explained = AppModel.explainedBytes(of: report)
        let rest = max(0, used - explained)
        let percent = AppModel.explainedFraction(of: report).map { String(format: "%.1f%%", $0 * 100) } ?? "unknown"
        let started = Date()
        var unknown: [SpaceCandidate] = []
        var problem: String? = nil
        do {
            unknown = try await UnknownSpaceFinder(catalog: catalog, report: report, fullDiskAccess: fullDiskAccess).find()
        } catch {
            problem = "\(error)"
        }
        let seconds = Date().timeIntervalSince(started)
        let listed = unknown.reduce(Int64(0)) { $0 + $1.bytes }
        let share = rest > 0 ? String(format: " (%.0f%% of what isn't explained)", min(1, Double(listed) / Double(rest)) * 100) : ""
        let home = FileManager.default.homeDirectoryForCurrentUser
        let names = DigestBuilder.defaultRedactions()
        func cell(_ text: String) -> String {
            text.replacingOccurrences(of: "|", with: "\\|").replacingOccurrences(of: "*", with: "\\*")
        }
        var lines = [
            "",
            "## What Kipple can explain (AI analysis off)",
            "",
            "- Used: \(used.byteString)",
            "- Explained (found by the catalog, apps and your files, macOS itself, folders in the rest): \(explained.byteString), \(percent)",
            "- Not explained (\(report.privateTitle.lowercased())): \(rest.byteString)",
            "- Big folders Kipple doesn't recognize: \(unknown.count), \(listed.byteString)\(share)",
            "- Finder time: \(String(format: "%.1f", seconds)) s" + (problem.map { " (failed: \($0))" } ?? ""),
        ]
        guard !unknown.isEmpty else { return lines }
        lines += ["", "| # | Folder (redacted) | Kind | Size | Last changed |", "|---|---|---|---|---|"]
        for c in unknown {
            let path = DigestBuilder.redact(c.url.path, home: home, names: names)
            let kind = c.kind == .group
                ? "group \(DigestBuilder.redact(c.pattern ?? "*", home: home, names: names)) × \(c.members.count)"
                : "folder"
            let changed = c.newestModification.map { $0.formatted(.iso8601.year().month().day()) } ?? "–"
            lines.append("| \(c.id) | \(cell(path)) | \(cell(kind)) | \(c.bytes.byteString) | \(changed) |")
        }
        return lines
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

    /// An updater whose card says this.
    private static func updating(_ card: UpdaterModel.Card) -> UpdaterModel {
        let updater = UpdaterModel()
        updater.preview(card)
        return updater
    }

    private static let newVersion = UpdaterModel.Offer(version: "1.0.1", notes: [
        "Kipple 1.0.1 looks at your whole Mac.",
        "No more gray \"Everything else\" stones. Every stone in the jar is now a real app or folder with its own name and size.",
        "Click a stone to see what's in it. Where it is, the biggest things inside, and a button that shows it in Finder.",
    ])

    static func render(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        log("building sample data")
        let sample = SampleData()
        log("sample data ready: \(sample.catalog.culprits.count) culprits")

        let scenes: [Shot] = [
            Shot(name: "01-welcome", size: CGSize(width: 920, height: 780),
                  setup: { $0.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .idle, fullDiskAccess: false, welcome: true) },
                  view: { AnyView(RootView()) }),
            // A small screen, where the whole page still shows, and the smallest window, where it scrolls.
            Shot(name: "01-welcome-small", size: CGSize(width: 900, height: 640),
                  setup: { $0.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .idle, fullDiskAccess: false, welcome: true) },
                  view: { AnyView(RootView()) }),
            Shot(name: "01-welcome-smallest", size: CGSize(width: 900, height: 500),
                  setup: { $0.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .idle, fullDiskAccess: false, welcome: true) },
                  view: { AnyView(RootView()) }),
            // Right after Start, before the scan: Full Disk Access, asked for properly.
            Shot(name: "01b-access", size: CGSize(width: 1000, height: 860),
                  setup: { $0.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .idle, fullDiskAccess: false, welcome: false) },
                  view: { AnyView(AccessStepView(addedByHand: false)) }),
            Shot(name: "01b2-access-macos-27-3", size: CGSize(width: 1000, height: 860),
                  setup: { $0.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .idle, fullDiskAccess: false, welcome: false) },
                  view: { AnyView(AccessStepView(addedByHand: true)) }),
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
            Shot(name: "09b-confirm-docker", size: CGSize(width: 580, height: 620),
                  setup: sample.loaded,
                  view: { AnyView(FixConfirmationView(plans: sample.plans(for: "docker-disk"))) }),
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
            // What the free analysis found, once its answers are closed; the same after a click on Move to Trash; and
            // when only Kipple's own list has something to clean.
            Shot(name: "12d-license-ai-found", size: CGSize(width: 640, height: 640),
                  setup: { m in
                      sample.loadedUnknown(m, license: .free, ai: true)
                      m.previewPitch(.ai(42_600_000_000))
                  },
                  view: { AnyView(LicenseView()) }),
            Shot(name: "12e-license-ai-trash", size: CGSize(width: 640, height: 700),
                  setup: { m in
                      sample.loadedUnknown(m, license: .free, ai: true)
                      m.previewPitch(.ai(42_600_000_000), reason: "Moving 12.4 GB to the Trash is part of Kipple Pro.")
                  },
                  view: { AnyView(LicenseView()) }),
            Shot(name: "12f-license-clean-up", size: CGSize(width: 640, height: 640),
                  setup: { m in
                      sample.loadedUnknown(m, license: .free, ai: false)
                      m.previewPitch(.cleanUp(18_400_000_000))
                  },
                  view: { AnyView(LicenseView()) }),
            Shot(name: "12b-license-pro", size: CGSize(width: 640, height: 390),   // the sheet is as tall as its content
                  setup: sample.loaded,
                  view: { AnyView(LicenseView()) }),
            // Right after the key worked: Pro is on, and AI is one click away.
            Shot(name: "12c-license-activated", size: CGSize(width: 640, height: 640),
                  setup: { sample.loadedUnknown($0, ai: false) },
                  view: { AnyView(LicenseView(activated: true)) }),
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
            // Without Pro: the first files are free, then the rest waits behind the lock.
            Shot(name: "18e-tidy-free-ready", size: CGSize(width: 1200, height: 860),
                  setup: { m in
                      sample.loadedAs(.free, m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: sample.tidyPlan(), phase: .ready)
                      m.tidy.previewFreeSorted(TidyModel.freeSorts - 6)
                      m.sidebarSelection = .tidy(sample.downloads.path)
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "18f-tidy-free-sorted", size: CGSize(width: 1200, height: 1100),
                  setup: { m in
                      sample.loadedAs(.free, m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: sample.tidyPlan(), phase: .ready)
                      m.tidy.previewSorted(sample.downloads, only: 6)
                      m.sidebarSelection = .tidy(sample.downloads.path)
                  },
                  view: { AnyView(AppShell()) }),
            Shot(name: "18g-tidy-free-sorted-narrow", size: CGSize(width: 900, height: 860),
                  setup: { m in
                      sample.loadedAs(.free, m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: sample.tidyPlan(), phase: .ready)
                      m.tidy.previewSorted(sample.downloads, only: 6)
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
            // An update: the card in the corner of the window, above the bar and the message field where there is one,
            // then every state it can be in, and the row in the menu bar panel.
            Shot(name: "26-update", size: CGSize(width: 1200, height: 860),
                  setup: { m in
                      sample.loaded(m)
                      m.sidebarSelection = .storage
                  },
                  view: { AnyView(RootView().environment(updating(.ready(newVersion)))) }),
            Shot(name: "26b-update-duplicates", size: CGSize(width: 900, height: 700),
                  setup: { m in
                      sample.loaded(m)
                      m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: nil, phase: .idle,
                                         duplicates: sample.duplicates())
                      m.sidebarSelection = .duplicates
                  },
                  view: { AnyView(RootView().environment(updating(.ready(newVersion)))) }),
            Shot(name: "26c-update-support", size: CGSize(width: 1200, height: 860),
                  setup: { m in
                      sample.loaded(m)
                      m.support.loadPreview([])
                      m.sidebarSelection = .support
                  },
                  view: { AnyView(RootView().environment(updating(.downloading(version: "1.0.1", fraction: 0.62)))) }),
            Shot(name: "26d-update-states", size: CGSize(width: 400, height: 1300),
                  setup: sample.loaded,
                  view: {
                      let cards: [UpdaterModel.Card] = [
                          .checking, .upToDate(version: "1.0.0"), .ready(newVersion), .downloading(version: "1.0.1", fraction: 0.4),
                          .waiting(version: "1.0.1"), .installing(version: "1.0.1"), .updated(version: "1.0.1"),
                          .failed(.check), .failed(.update),
                      ]
                      return AnyView(VStack(spacing: 18) {
                          ForEach(Array(cards.enumerated()), id: \.offset) { _, card in UpdateCard().environment(updating(card)) }
                      }.padding(24).background(Paper.background))
                  }),
            Shot(name: "26e-update-notes", size: CGSize(width: 400, height: 380),
                  setup: sample.loaded,
                  view: { AnyView(UpdateCard(showsNotes: true).environment(updating(.ready(newVersion))).padding(24)) }),
            Shot(name: "26f-update-menu-bar", size: CGSize(width: 320, height: 380),
                  setup: {
                      sample.loaded($0)
                      $0.lastWatchCheck = Date().addingTimeInterval(-1800)
                  },
                  view: { AnyView(MenuBarView().environment(updating(.ready(newVersion)))) }),
            // Hovering one of the private stones without Full Disk Access: the whole amount.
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
            // A click on a private stone (a popover in the app): what it is, and what to do.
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
            // AI analysis: the button with its level and balance (Pro, and locked for Free), the consent sheet,
            // running, the answers in the jar and the list (with what they cost), the detail sheets, no credits
            // left, and Settings.
            Shot(name: "24-ai-storage-pro", size: CGSize(width: 980, height: 700),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 13))
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24b-ai-storage-free", size: CGSize(width: 980, height: 700),
                  setup: { $0.loadPreview(report: sample.report(fda: true), disk: sample.disk, license: .free,
                                          phase: .finished, fullDiskAccess: true, welcome: false) },
                  view: { AnyView(MainView()) }),
            Shot(name: "24b2-ai-storage-free-used", size: CGSize(width: 980, height: 700),
                  setup: { m in
                      m.loadPreview(report: sample.report(fda: true), disk: sample.disk, license: .free,
                                    phase: .finished, fullDiskAccess: true, welcome: false)
                      m.previewAI(enabled: false, credits: nil, freeUsed: true)
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24b3-ai-storage-free-compact", size: CGSize(width: 700, height: 700),
                  setup: { $0.loadPreview(report: sample.report(fda: true), disk: sample.disk, license: .free,
                                          phase: .finished, fullDiskAccess: true, welcome: false) },
                  view: { AnyView(MainView()) }),
            Shot(name: "24c2-ai-consent-free", size: CGSize(width: 620, height: 720),
                  setup: { $0.loadPreview(report: sample.report(fda: true), disk: sample.disk, license: .free,
                                          phase: .finished, fullDiskAccess: true, welcome: false) },
                  view: { AnyView(AIConsentView(analyzeAfter: true)) }),
            Shot(name: "24g2-ai-detail-free", size: CGSize(width: 660, height: 680),
                  setup: { m in
                      m.loadPreview(report: sample.report(fda: true), disk: sample.disk, license: .free,
                                    phase: .finished, fullDiskAccess: true, welcome: false)
                      let ai = sample.aiFindings()
                      m.previewAI(enabled: false, credits: nil, lastRun: AIRunCost(charged: 0, remaining: nil, ownKey: false, free: true),
                                  phase: .done, freeUsed: true, results: ai.results, info: ai.info, analyzedAt: Date())
                  },
                  view: { AnyView(DetailHost(id: AIFindings.reviewCulpritID)) }),
            Shot(name: "24c-ai-consent", size: CGSize(width: 620, height: 720),
                  setup: sample.loaded,
                  view: { AnyView(AIConsentView(analyzeAfter: true)) }),
            // AI as part of the scan: said during it, asked under the jar (Free and Pro, known and unknown number), at
            // work, and what it found.
            Shot(name: "24q-ai-scan-agreed", size: CGSize(width: 980, height: 760),
                  setup: { m in
                      m.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .scanning, progress: sample.scanProgress,
                                    fullDiskAccess: true, welcome: false)
                      m.previewAI(enabled: false, credits: nil, freeAgreed: true)
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24q2-ai-scan-asks", size: CGSize(width: 980, height: 800),
                  setup: { m in
                      m.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .scanning, progress: sample.scanProgress,
                                    fullDiskAccess: true, welcome: false)
                      m.previewAI(enabled: false, credits: nil, asks: true)
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24q3-ai-asks-free", size: CGSize(width: 980, height: 860),
                  setup: { m in
                      sample.loadedUnknown(m, license: .free, ai: false)
                      m.previewAI(enabled: false, credits: nil, asks: true)
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24q4-ai-asks-pro-compact", size: CGSize(width: 700, height: 1100),
                  setup: { m in
                      sample.loadedUnknown(m, ai: false)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 13), withScan: false, asks: true)
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24q5-ai-first-look", size: CGSize(width: 980, height: 760),
                  setup: { m in
                      sample.loadedUnknown(m, license: .free, ai: false)
                      m.previewAI(enabled: false, credits: nil, phase: .asking, freeAgreed: true, kind: .firstLook, asking: 6)
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24q6-ai-first-answer", size: CGSize(width: 980, height: 760),
                  setup: { m in
                      sample.loadedUnknown(m, license: .free, ai: true)
                      let ai = sample.aiFindings()
                      let named = ai.results.flatMap(\.items).filter { ai.info[$0.id]?.verdict?.verdict != .unsure }
                      let count = Set(named.compactMap { ai.info[$0.id]?.candidateID }).count
                      let bytes = named.reduce(Int64(0)) { $0 + $1.bytes }
                      let removable = ai.results.first { $0.culprit.id == AIFindings.reviewCulpritID }?.totalBytes ?? 0
                      m.previewAI(enabled: false, credits: nil, lastRun: AIRunCost(charged: 0, remaining: nil, ownKey: false, free: true),
                                  phase: .done, note: AppModel.aiExplained(count, bytes: bytes, removable: removable, new: false),
                                  freeUsed: true, results: ai.results, info: ai.info, analyzedAt: Date(), kind: .firstLook,
                                  noteOpens: AIFindings.reviewCulpritID)
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24q7-ai-consent-welcome", size: CGSize(width: 620, height: 720),
                  setup: { $0.loadPreview(report: nil, disk: sample.disk, license: .free, phase: .idle, fullDiskAccess: false, welcome: true) },
                  view: { AnyView(AIConsentView(analyzeAfter: true)) }),
            Shot(name: "24d-ai-running", size: CGSize(width: 980, height: 700),
                  setup: { m in
                      sample.loaded(m)
                      var p = ScanProgress.Snapshot()
                      p.filesVisited = 183_204; p.bytesMeasured = 61_800_000_000
                      p.completedJobs = 9; p.totalJobs = 24; p.currentName = "Projects"
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 13), phase: .finding(p))
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24e-ai-asking-compact", size: CGSize(width: 700, height: 980),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 13), phase: .asking)
                  },
                  view: { AnyView(MainView()) }),
            // After a scan the folder search runs, so AI answers always sit under "Kipple doesn't recognize these".
            Shot(name: "24f-ai-results", size: CGSize(width: 980, height: 3300),
                  setup: { sample.loadedUnknown($0, ai: true) },
                  view: { AnyView(MainView()) }),
            Shot(name: "24g-ai-detail", size: CGSize(width: 660, height: 680),
                  setup: { m in
                      sample.loaded(m)
                      let ai = sample.aiFindings()
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 14), lastRun: sample.aiLastRun, phase: .done,
                                  results: ai.results, info: ai.info, analyzedAt: Date())
                  },
                  view: { AnyView(DetailHost(id: AIFindings.reviewCulpritID)) }),
            Shot(name: "24h-ai-detail-keep", size: CGSize(width: 660, height: 680),
                  setup: { m in
                      sample.loaded(m)
                      let ai = sample.aiFindings()
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 14), lastRun: sample.aiLastRun, phase: .done,
                                  results: ai.results, info: ai.info, analyzedAt: Date())
                  },
                  view: { AnyView(DetailHost(id: AIFindings.keepCulpritID)) }),
            Shot(name: "24h2-ai-confirm", size: CGSize(width: 580, height: 620),
                  setup: { m in
                      sample.loaded(m)
                      let ai = sample.aiFindings()
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 14), lastRun: sample.aiLastRun, phase: .done,
                                  results: ai.results, info: ai.info, analyzedAt: Date())
                  },
                  view: {
                      let review = sample.aiFindings().results[0]
                      return AnyView(FixConfirmationView(plans: [FixPlan(culprit: review.culprit, items: Array(review.items.prefix(4)))]))
                  }),
            Shot(name: "24i-ai-no-credits", size: CGSize(width: 980, height: 700),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 300),
                                  note: AppModel.aiNothingToAnalyze + " " + AppModel.aiNotCharged)
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24j-ai-settings", size: CGSize(width: 540, height: 980),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 13))
                  },
                  view: {
                      AnyView(SettingsHost { AISettingsSection(show: { _ in }, expanded: true) })
                  }),
            // AI credits: the level chooser (the caption's popover), the sheet when they run out (and when Deep
            // doesn't fit), a code from a link, the own-key mode on the Storage screen, and Settings with a code that
            // didn't work and the own key empty, working, and refused.
            Shot(name: "24k-ai-level-chooser", size: CGSize(width: 380, height: 300),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 13))
                  },
                  view: { AnyView(AILevelChooser()) }),
            Shot(name: "24l-ai-out-of-credits", size: CGSize(width: 620, height: 720),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 300))
                  },
                  view: { AnyView(AICreditsView(reason: .outOfCredits(.quick))) }),
            Shot(name: "24l2-ai-out-of-credits-buy", size: CGSize(width: 620, height: 720),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 300))
                      m.previewCreditsPurchaseURL = URL(string: "https://whop.com/checkout/example")
                  },
                  view: { AnyView(AICreditsView(reason: .outOfCredits(.quick))) }),
            Shot(name: "24m-ai-not-enough-for-deep", size: CGSize(width: 620, height: 820),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 290), level: .deep)
                  },
                  view: { AnyView(AICreditsView(reason: .outOfCredits(.deep), addingKey: true, typedKey: "sk-ant-api03-flow")) }),
            Shot(name: "24n-ai-redeem-link", size: CGSize(width: 620, height: 520),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 287))
                  },
                  view: { AnyView(AICreditsView(reason: .redeem(code: "A1B2C-3D4E5-F6G7H-8I9J0"),
                                                redeemError: AppModel.redeemMessage(.codeUsed))) }),
            Shot(name: "24o-ai-own-key-storage", size: CGSize(width: 980, height: 700),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 13), ownKeyHint: "…x7Qa", useOwnKey: true)
                  },
                  view: { AnyView(MainView()) }),
            Shot(name: "24p-ai-settings-redeem-error", size: CGSize(width: 540, height: 760),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 313, purchased: 300))
                  },
                  view: {
                      AnyView(SettingsHost {
                          AISettingsSection(show: { _ in }, redeeming: true, code: "ZZZZ-0000",
                                            redeemError: AppModel.redeemMessage(.unknownCode))
                      })
                  }),
            Shot(name: "24q-ai-settings-own-key-empty", size: CGSize(width: 540, height: 820),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 13), useOwnKey: true)
                  },
                  view: { AnyView(SettingsHost { AISettingsSection(show: { _ in }) }) }),
            Shot(name: "24r-ai-settings-own-key-ok", size: CGSize(width: 540, height: 820),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 13), ownKeyHint: "…x7Qa",
                                  ownKeyStatus: .ok, useOwnKey: true)
                  },
                  view: { AnyView(SettingsHost { AISettingsSection(show: { _ in }) }) }),
            Shot(name: "24s-ai-settings-own-key-invalid", size: CGSize(width: 540, height: 820),
                  setup: { m in
                      sample.loaded(m)
                      m.previewAI(enabled: true, credits: sample.aiCredits(spent: 13),
                                  ownKeyStatus: .failed(AppModel.ownKeyMessage(.ownKeyInvalid)), useOwnKey: true)
                  },
                  view: { AnyView(SettingsHost { AISettingsSection(show: { _ in }, typedKey: "sk-ant-api03-wrong") }) }),
            // "Kipple doesn't recognize these": the big folders nothing on Kipple's list explains (free), the explained
            // share under the legend, "Ask AI about these" (locked for Free), the answers merged into the rows, the
            // compact window, what a click on a folder, an app's data or a legend row says, and the moment it's still looking.
            Shot(name: "25-unknown-pro", size: CGSize(width: 980, height: 4000),
                  setup: { sample.loadedUnknown($0, ai: false) },
                  view: { AnyView(MainView()) }),
            Shot(name: "25b-unknown-free", size: CGSize(width: 980, height: 4000),
                  setup: { sample.loadedUnknown($0, license: .free, ai: false) },
                  view: { AnyView(MainView()) }),
            Shot(name: "25c-unknown-ai-compact", size: CGSize(width: 700, height: 4800),
                  setup: { sample.loadedUnknown($0, ai: true) },
                  view: { AnyView(MainView()) }),
            Shot(name: "25d-unknown-legend", size: CGSize(width: 980, height: 700),
                  setup: { sample.loadedUnknown($0, ai: false) },
                  view: { AnyView(MainView()) }),
            Shot(name: "25e-jar-info-folder", size: CGSize(width: 380, height: 420),
                  setup: { sample.loadedDeveloper($0) },
                  view: { AnyView(JarInfoHost(kind: .folders)) }),
            Shot(name: "25j-jar-info-app-data", size: CGSize(width: 380, height: 420),
                  setup: { sample.loadedDeveloper($0) },
                  view: { AnyView(JarInfoHost(kind: .appData)) }),
            Shot(name: "25k-jar-info-legend", size: CGSize(width: 380, height: 520),
                  setup: { sample.loadedDeveloper($0) },
                  view: { AnyView(JarInfoHost(kind: .folders, whole: true)) }),
            // A developer's full 494 GB Mac, most of it in places that aren't on Kipple's list: every stone is a real
            // folder or app, none of them gray.
            Shot(name: "25l-developer", size: CGSize(width: 980, height: 700),
                  setup: { sample.loadedDeveloper($0) },
                  view: { AnyView(MainView()) }),
            Shot(name: "25m-developer-hover", size: CGSize(width: 980, height: 700),
                  setup: { sample.loadedDeveloper($0); $0.jar.previewHover(.folders) },
                  view: { AnyView(MainView()) }),
            Shot(name: "25n-developer-focus", size: CGSize(width: 980, height: 700),
                  setup: { sample.loadedDeveloper($0); $0.jar.focus = .appData },
                  view: { AnyView(MainView()) }),
            Shot(name: "25o-developer-whole-page", size: CGSize(width: 980, height: 3200),
                  setup: { sample.loadedDeveloper($0) },
                  view: { AnyView(MainView()) }),
            Shot(name: "25f-unknown-looking", size: CGSize(width: 940, height: 160),
                  setup: { m in
                      m.loadPreview(report: sample.unknownReport(), disk: sample.roomyDisk, license: .free,
                                    phase: .finished, fullDiskAccess: true, welcome: false)
                      m.previewUnknown([], phase: .looking)
                  },
                  view: { AnyView(UnknownSectionHost().padding(20).background(Paper.background)) }),
            // Long names truncate in the middle, like the other rows; a compact window keeps the size and buttons.
            Shot(name: "25g-unknown-long-names-compact", size: CGSize(width: 640, height: 520),
                  setup: { m in
                      sample.loadedUnknown(m, license: .free, ai: false)
                      m.previewUnknown(sample.longNameFolders())
                  },
                  view: { AnyView(UnknownSectionHost().padding(20).background(Paper.background)) }),
            // One folder left out of AI analysis with its row's menu, and where Settings brings it back.
            Shot(name: "25h-unknown-left-out", size: CGSize(width: 940, height: 820),
                  setup: { m in
                      sample.loadedUnknown(m, license: .free, ai: false)
                      if let row = m.unknownRows.first(where: { $0.id == "c4" }) { m.leaveOutOfAI(row) }
                  },
                  view: { AnyView(UnknownSectionHost().padding(20).background(Paper.background)) }),
            Shot(name: "25i-settings-left-out", size: CGSize(width: 540, height: 760),
                  setup: { m in
                      sample.loadedUnknown(m, ai: false)
                      for row in m.unknownRows.prefix(2) { m.leaveOutOfAI(row) }
                  },
                  view: { AnyView(SettingsHost { AISettingsSection(show: { _ in }) }) }),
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
        // KIPPLE_RENDER_ONLY="13-,25": only the screens whose names start with one of these.
        let only = (ProcessInfo.processInfo.environment["KIPPLE_RENDER_ONLY"] ?? "").split(separator: ",").map(String.init)
        func wanted(_ name: String) -> Bool { only.isEmpty || only.contains { name.hasPrefix($0) } }
        for film in films where wanted(film.name) {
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
            for scene in scenes where wanted(scene.name) {
                log("\(scene.name)-\(suffix): model")
                let started = Date()
                let model = AppModel()
                scene.setup(model)
                let root = scene.view()
                    .environment(model)
                    .environment(model.tidy)
                    .environment(UpdaterModel())
                    .frame(width: scene.size.width, height: scene.size.height, alignment: .top)
                    .background(Color(nsColor: .windowBackgroundColor))
                snapshot(root, size: scene.size, appearance: NSAppearance(named: appearanceName),
                               to: dir.appendingPathComponent("\(scene.name)-\(suffix).png"))
                log("rendered \(scene.name)-\(suffix) in \(String(format: "%.1f", Date().timeIntervalSince(started))) s")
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

/// AI analysis values for screenshots and flow tests.
enum AISamples {
    static func verdict(_ id: String, _ title: String, whatItIs: String, verdict: AIVerdictKind, confidence: AIConfidence,
                        comesBack: String = "", advice: String = "") -> AIVerdict {
        AIVerdict(id: id, title: title, whatItIs: whatItIs, verdict: verdict, confidence: confidence,
                  comesBack: comesBack, advice: advice)
    }

    /// A license's balance: 300 included per license, plus any packs bought.
    static func credits(spent: Int, included: Int = 300, purchased: Int = 0) -> AICredits {
        AICredits(included: included, purchased: purchased, spent: spent, remaining: max(0, included + purchased - spent))
    }
}

/// A Settings section on its own, as the Settings window shows it.
private struct SettingsHost<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        Form { content }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(Paper.background)
            .tint(Paper.accent)
    }
}

/// The "Kipple doesn't recognize these" section on its own, with the model's rows (like MainView passes them).
private struct UnknownSectionHost: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        UnknownFoldersSection(rows: model.unknownRows)
            .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

/// Sheets read results from the model by id, like the real app does.
/// A click on the biggest stone of a kind, or on its row in the legend (`whole`).
private struct JarInfoHost: View {
    let kind: JarInfo.Kind
    var whole = false
    @Environment(AppModel.self) private var model

    var body: some View {
        if let info = model.jar.previewInfo(kind, whole: whole) { JarInfoView(info: info) }
    }
}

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

    /// Somewhere in the middle of a scan.
    var scanProgress: ScanProgress.Snapshot {
        var p = ScanProgress.Snapshot()
        p.filesVisited = 412_883
        p.bytesMeasured = 96_400_000_000
        p.completedJobs = 61
        p.totalJobs = 140
        p.currentName = "App caches"
        return p
    }

    func loaded(_ model: AppModel) { loadedAs(.pro(licensee: "License 7F2A"), model) }

    func loadedAs(_ license: LicenseState, _ model: AppModel) {
        model.loadPreview(report: report(fda: true), disk: disk, license: license,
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
                ScanItem(id: "2026-12-09-091500", title: "Snapshot from 9 Dec 2026 at 09:15",
                         subtitle: "The newest. Your next backup builds on it.", token: "2026-12-09-091500", isSuggested: false),
            ], note: "macOS doesn't say how much space these use."),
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
        let movies = part("Movies", "/Users/anna/Movies", 28.4, [part("Exports", "/Users/anna/Movies/Exports", 18.2),
                                                                 part("Holiday 2025.mov", "/Users/anna/Movies/Holiday 2025.mov", 4.1)])
        let more = fda ? [part("Documents", "/Users/anna/Documents", 14.6), part("Downloads", "/Users/anna/Downloads", 9.3),
                          part("Desktop", "/Users/anna/Desktop", 5.1)] : [part("Music", "/Users/anna/Music", 29.0)]
        return withRest(ScanReport(
            results: all,
            context: [ContextBucket(id: "apps", name: "Apps", symbol: "app", bytes: 41 * gb, parts: appParts),
                      ContextBucket(id: "personal", name: "Your files", symbol: "person", bytes: 62 * gb,
                                    note: fda ? nil : "Desktop, Documents and Downloads are counted once Full Disk Access is on.",
                                    parts: [movies, part("Pictures", "/Users/anna/Pictures", 4.6)] + more)],
            disk: disk, fullDiskAccess: fda, duration: 38, systemBytes: 14 * gb
        ), fda ? [] : [
            RestPlace(kind: .home, parts: [part("Projects", "/Users/anna/Projects", 21.4)]),
            RestPlace(kind: .appData, parts: [part("Orbit Studio", "/Users/anna/Library/Application Support/Orbit Studio", 16.2)]),
        ])
    }

    private func part(_ name: String, _ path: String, _ gbSize: Double, _ inside: [SpacePart] = [], app: String? = nil) -> SpacePart {
        SpacePart(name: name, url: URL(fileURLWithPath: path, isDirectory: !path.hasSuffix(".mov")), bytes: Int64(gbSize * Double(gb)),
                  bundleID: app, inside: inside)
    }

    /// 41 GB of apps.
    private var appParts: [SpacePart] {
        [part("Xcode", "/Applications/Xcode.app", 12.4, app: "com.apple.dt.Xcode"),
         part("Final Cut Pro", "/Applications/Final Cut Pro.app", 6.1, app: "com.apple.FinalCut"),
         part("Adobe Photoshop 2026", "/Applications/Adobe Photoshop 2026/Adobe Photoshop 2026.app", 4.8, app: "com.adobe.Photoshop"),
         part("Logic Pro", "/Applications/Logic Pro.app", 3.2, app: "com.apple.logic10"),
         part("Microsoft Word", "/Applications/Microsoft Word.app", 2.4, app: "com.microsoft.Word"),
         part("Figma", "/Applications/Figma.app", 0.7, app: "com.figma.Desktop")]
    }

    /// The report with these folders in the rest of the Mac, and what's left over worked out as a scan does.
    private func withRest(_ report: ScanReport, _ places: [RestPlace], otherAccounts: Int = 0) -> ScanReport {
        var r = report
        r.rest = RestFindings(places: places, otherAccounts: otherAccounts,
                              unseenBytes: max(0, r.privateBytes - places.reduce(Int64(0)) { $0 + $1.bytes }))
        return r
    }

    func safePlans() -> [FixPlan] {
        let r = report(fda: true)
        return r.found.filter { $0.culprit.risk == .safe && $0.culprit.fix == .trash && !$0.culprit.needsAdmin }
            .prefix(3).map { FixPlan(culprit: $0.culprit, items: $0.items) }
    }

    func plans(for id: String) -> [FixPlan] {
        report(fda: true).found.filter { $0.culprit.id == id }.map { FixPlan(culprit: $0.culprit, items: $0.items) }
    }

    func snapshotPlans() -> [FixPlan] {
        report(fda: true).found.filter { $0.culprit.id == "tm-snapshots" }
            .map { FixPlan(culprit: $0.culprit, items: $0.items.filter(\.isSuggested)) }
    }

    func summary() -> FixSummary {
        let plans = safePlans()
        return FixSummary(reports: plans.map { FixReport(culprit: $0.culprit, succeeded: $0.items, failed: [], movedToTrash: true) })
    }

    // MARK: AI analysis samples

    func aiCredits(spent: Int, purchased: Int = 0) -> AICredits? {
        AISamples.credits(spent: spent, purchased: purchased)
    }

    /// What the analysis on screen cost: one Quick analysis.
    var aiLastRun: AIRunCost { AIRunCost(charged: 1, remaining: 286, ownKey: false) }

    /// What one analysis of Anna's Mac found: a project's Remotion render bundles (a group), an old project's
    /// node_modules, screen recordings to keep, and exports the AI isn't sure about. Built by hand the way
    /// AIFindings.build builds them (the paths don't exist here, and build drops folders that are gone).
    func aiFindings() -> (results: [CulpritResult], info: [String: AIItemInfo]) {
        let home = "/Users/anna"
        let out = "\(home)/Projects/ai-animations/out"
        let bundles = AISamples.verdict("c1", "Remotion render bundles",
            whatItIs: "Copies of the project that Remotion builds before each render.",
            verdict: .rebuildable, confidence: .high,
            comesBack: "Remotion builds a fresh one the next time you render.",
            advice: "Safe to remove. Keep the newest one if you're still rendering that episode.")
        let modules = AISamples.verdict("c2", "Packages of an old web project",
            whatItIs: "The npm packages an old project downloaded. Nothing you wrote is in here.",
            verdict: .rebuildable, confidence: .high,
            comesBack: "Running npm install in the project downloads them again.",
            advice: "Safe to remove unless you're working on this project this week.")
        let recordings = AISamples.verdict("c3", "Screen recordings",
            whatItIs: "Videos of your screen you recorded over the last two months.",
            verdict: .keep, confidence: .high,
            advice: "These are yours. Move the ones you're done with to an external drive if you need the room.")
        let exports = AISamples.verdict("c4", "Video exports",
            whatItIs: "Finished videos exported from a video editor. Some may be the only copy.",
            verdict: .unsure, confidence: .low,
            advice: "Look at them in Finder before removing anything.")

        let oldCopy = AISamples.verdict("c5", "Old copy of a web project",
            whatItIs: "An older copy of a website's code.",
            verdict: .notNeeded, confidence: .medium,
            advice: "Remove it if you have the newer one.")

        func aiItem(_ path: String, _ gbSize: Double, _ v: AIVerdict, group: Bool, daysAgo: Double,
                    caution: String? = nil, kept: String? = nil) -> ScanItem {
            let name = (path as NSString).lastPathComponent
            let subtitle = kept != nil ? AIFindings.keptSubtitle : v.isRemovable ? "Rebuildable · Comes back by itself" : (v.verdict == .keep ? "AI says keep" : "AI isn't sure")
            let texts = kept.map { [v.whatItIs, $0 + " Kipple leaves it alone."] } ?? [v.whatItIs, v.comesBack, v.advice]
            return ScanItem(id: path, title: group ? "\(v.title): \(name)" : v.title, subtitle: subtitle,
                            url: URL(fileURLWithPath: path), bytes: Int64(gbSize * Double(gb)),
                            modified: Date().addingTimeInterval(-daysAgo * 86_400), isSuggested: false,
                            explanation: texts.filter { !$0.isEmpty }.joined(separator: " "),
                            caution: caution)
        }
        let members = [("bundle-a1f3c2", 6.8, 1.0), ("bundle-9be41d", 6.5, 5.0), ("bundle-77d0aa", 6.4, 9.0),
                       ("bundle-c03e5b", 6.3, 14.0), ("bundle-41fa90", 6.2, 21.0), ("bundle-e8b217", 6.2, 28.0)]
        let recent = "Something in it changed in the last two days, so it may still be in use."
        let bundleItems = members.map { member in
            aiItem("\(out)/\(member.0)", member.1, bundles, group: true, daysAgo: member.2, caution: member.2 < 2 ? recent : nil)
        }
        let modulesItem = aiItem("\(home)/Code/old-site/node_modules", 4.2, modules, group: false, daysAgo: 410)
        let recordingsItem = aiItem("\(home)/Recordings", 12.6, recordings, group: false, daysAgo: 3)
        let exportsItem = aiItem("\(home)/Movies/Exports", 28.7, exports, group: false, daysAgo: 60)
        // The AI would let this one go; Kipple looked inside and doesn't.
        let oldCopyItem = aiItem("\(home)/Code/client-portal-old", 2.3, oldCopy, group: false, daysAgo: 220,
                                 kept: "There's a code project in it that may exist only on this Mac (\u{201C}client-portal-old\u{201D}).")

        let review = Culprit(id: AIFindings.reviewCulpritID, name: "Found by AI analysis", category: .aiAnalysis,
                             symbol: "sparkles",
                             summary: "Big folders Kipple didn't know, that AI analysis says can be rebuilt or aren't needed.",
                             risk: .review, fix: .trash, itemize: .whole,
                             paths: (bundleItems + [modulesItem]).compactMap { $0.url?.path })
        let keep = Culprit(id: AIFindings.keepCulpritID, name: "AI analysis: keep", category: .aiAnalysis,
                           symbol: "sparkles",
                           summary: "Big folders to keep, or that AI analysis isn't sure about.",
                           risk: .guideOnly, fix: .guide,
                           guideSteps: ["Kipple leaves these folders alone.",
                                        "If you still want to free space here, click Show in Finder and look inside first."])
        var info: [String: AIItemInfo] = [:]
        for item in bundleItems {
            info[item.id] = AIItemInfo(candidateID: "c1", verdict: bundles, pattern: "bundle-*", memberCount: members.count)
        }
        info[modulesItem.id] = AIItemInfo(candidateID: "c2", verdict: modules, pattern: nil, memberCount: 1)
        info[recordingsItem.id] = AIItemInfo(candidateID: "c3", verdict: recordings, pattern: nil, memberCount: 1)
        info[exportsItem.id] = AIItemInfo(candidateID: "c4", verdict: exports, pattern: nil, memberCount: 1)
        info[oldCopyItem.id] = AIItemInfo(candidateID: "c5", verdict: oldCopy, pattern: nil, memberCount: 1)
        return ([CulpritResult(culprit: review, status: .found, items: bundleItems + [modulesItem]),
                 CulpritResult(culprit: keep, status: .found, items: [exportsItem, recordingsItem, oldCopyItem])], info)
    }

    // MARK: Folders Kipple doesn't recognize

    /// A fuller 1 TB Mac for the "Kipple doesn't recognize these" scenes: Kipple's list, apps and files explain most
    /// of it, and about 150 GB is in the rest of the Mac, where the folders below live.
    let roomyDisk = DiskInfo(totalBytes: 994_660_000_000, availableBytes: 112_400_000_000)

    func unknownReport() -> ScanReport {
        var r = report(fda: true)
        r.disk = roomyDisk
        let home = "/Users/anna"
        r.context = [
            ContextBucket(id: "apps", name: "Apps", symbol: "app", bytes: 41 * gb, parts: appParts),
            ContextBucket(id: "personal", name: "Your files", symbol: "person", bytes: 210 * gb, parts: [
                part("Movies", "\(home)/Movies", 96.3, [part("Wedding films", "\(home)/Movies/Wedding films", 51.2),
                                                        part("Exports", "\(home)/Movies/Exports", 28.7),
                                                        part("Holiday 2025.mov", "\(home)/Movies/Holiday 2025.mov", 9.4)]),
                part("Documents", "\(home)/Documents", 61.5, [part("Archive", "\(home)/Documents/Archive", 38.0),
                                                              part("Clients", "\(home)/Documents/Clients", 14.9)]),
                part("Downloads", "\(home)/Downloads", 24.2), part("Desktop", "\(home)/Desktop", 12.8),
                part("Music", "\(home)/Music", 9.6), part("Pictures", "\(home)/Pictures", 5.6),
            ]),
        ]
        let out = part("out", "\(home)/Projects/ai-animations/out", 38.4)
        return withRest(r, [
            RestPlace(kind: .home, parts: [
                part("Projects", "\(home)/Projects", 46.7, [part("ai-animations", "\(home)/Projects/ai-animations", 41.3, [out]),
                                                            part("website", "\(home)/Projects/website", 3.2)]),
                part("Recordings", "\(home)/Recordings", 12.6), part("Code", "\(home)/Code", 11.8),
                part("Datasets", "\(home)/Datasets", 9.1),
            ]),
            RestPlace(kind: .appData, parts: [part("Orbit Studio", "\(home)/Library/Application Support/Orbit Studio", 16.2),
                                              part("Figma", "\(home)/Library/Application Support/Figma", 1.4)]),
            RestPlace(kind: .sharedFolder, parts: [part("Epic Games", "/Users/Shared/Epic Games", 11.8)]),
            RestPlace(kind: .library, parts: [part("Logic", "/Library/Application Support/Logic", 7.9)]),
            RestPlace(kind: .tools, parts: [part("Homebrew", "/opt/homebrew", 5.3)]),
            RestPlace(kind: .appleApps, parts: [part("Mail", "\(home)/Library/Mail", 3.6)]),
            RestPlace(kind: .system, parts: [part("Temporary files", "/private/var/folders", 3.9), part("Startup files", "/System/Volumes/Preboot", 0.7)]),
        ])
    }

    /// A developer's Mac with 309 GB outside Kipple's list, the kind that used to show as gray "Everything else".
    func developerReport() -> ScanReport {
        let home = "/Users/anna", library = "/Users/anna/Library"
        func result(_ id: String, _ items: [ScanItem]) -> CulpritResult? {
            catalog.culprit(id: id).map { CulpritResult(culprit: $0, status: .found, items: items) }
        }
        let results: [CulpritResult?] = [
            result("project-build-files", [item("storefront", 11.2), item("api-server", 6.8), item("mobile", 5.1)]),
            result("xcode-derived-data", [item("Storefront-fhqzvb", 9.8), item("Weather-abcxyz", 6.2)]),
            result("simulator-runtimes", [item("iOS 18.4", 8.3, suggested: false)]),
            result("app-caches", [item("Google Chrome", 3.2, bundleID: "com.google.Chrome"), item("Slack", 1.4)]),
            result("ai-coding-chats", [item("Claude Code chats", 6.4, suggested: false)]),
            result("photos-library", [item("Photos Library", 19.5)]),
        ]
        let report = ScanReport(
            results: results.compactMap { $0 }.sorted { $0.totalBytes > $1.totalBytes },
            context: [ContextBucket(id: "apps", name: "Apps", symbol: "app", bytes: 41 * gb, parts: appParts),
                      ContextBucket(id: "personal", name: "Your files", symbol: "person", bytes: 25 * gb, parts: [
                          part("Downloads", "\(home)/Downloads", 13.2, [part("Recordings", "\(home)/Downloads/Recordings", 8.8)]),
                          part("Documents", "\(home)/Documents", 7.4), part("Desktop", "\(home)/Desktop", 4.4)])],
            disk: DiskInfo(totalBytes: 494_380_000_000, availableBytes: 25_600_000_000), fullDiskAccess: true, duration: 41,
            systemBytes: 14 * gb)
        let simulators = ["iPhone 17 Pro", "iPhone 16e", "iPad Air"].enumerated().map { n, name in
            part(name, "\(library)/Developer/CoreSimulator/Devices/\(name)", [31.0, 22.5, 14.1][n])
        }
        return withRest(report, [
            RestPlace(kind: .home, parts: [
                part("Projects", "\(home)/Projects", 92.6, [
                    part("storefront", "\(home)/Projects/storefront", 34.8, [part("media", "\(home)/Projects/storefront/media", 21.3),
                                                                             part(".git", "\(home)/Projects/storefront/.git", 9.6)]),
                    part("ml-experiments", "\(home)/Projects/ml-experiments", 27.2, [part("datasets", "\(home)/Projects/ml-experiments/datasets", 24.0)]),
                    part("mobile", "\(home)/Projects/mobile", 14.9), part("api-server", "\(home)/Projects/api-server", 6.3),
                ]),
                part("Android emulators", "\(home)/.android", 17.4), part("Tool caches", "\(home)/.cache", 9.2),
                part(".rustup", "\(home)/.rustup", 4.6), part(".local", "\(home)/.local", 2.2), part("go", "\(home)/go", 1.1),
            ]),
            RestPlace(kind: .appData, parts: [
                part("iPhone simulators", "\(library)/Developer/CoreSimulator", 71.9, simulators),
                part("Telegram", "\(library)/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram", 18.3, app: "ru.keepcoder.Telegram"),
                part("Claude", "\(library)/Application Support/Claude", 11.7, app: "com.anthropic.claudefordesktop"),
                part("Google", "\(library)/Application Support/Google", 8.6), part("Android", "\(library)/Android", 7.9),
                part("Code", "\(library)/Application Support/Code", 4.1, app: "com.microsoft.VSCode"),
                part("Notion", "\(library)/Application Support/Notion", 0.8), part("Zoom", "\(library)/Application Support/zoom.us", 0.6),
            ]),
            RestPlace(kind: .library, parts: [part("Developer", "/Library/Developer/CommandLineTools", 3.7)]),
            RestPlace(kind: .tools, parts: [part("Homebrew", "/opt/homebrew", 12.8, [part("Cellar", "/opt/homebrew/Cellar", 11.1)])]),
            RestPlace(kind: .appleApps, parts: [part("Mail", "\(library)/Mail", 2.9)]),
            RestPlace(kind: .system, parts: [part("Temporary files", "/private/var/folders", 8.4), part("Startup files", "/System/Volumes/Preboot", 2.1),
                                             part("System databases", "/private/var/db", 1.3)]),
        ])
    }

    func loadedDeveloper(_ model: AppModel) {
        let report = developerReport()
        model.loadPreview(report: report, disk: report.disk!, license: .pro(licensee: "License 7F2A"), phase: .finished,
                          fullDiskAccess: true, welcome: false)
    }

    /// What the search finds on Anna's Mac: the render bundles (a group), video exports, an app's own folder,
    /// recordings, a dataset, an old project's packages. The same folders AI analysis answers for in aiFindings.
    func unknownFolders() -> [SpaceCandidate] {
        let home = "/Users/anna"
        func ago(_ days: Double) -> Date { Date().addingTimeInterval(-days * 86_400) }
        func folder(_ id: String, _ path: String, _ gbSize: Double, _ days: Double) -> SpaceCandidate {
            let url = URL(fileURLWithPath: path, isDirectory: true)
            return SpaceCandidate(id: id, kind: .folder, url: url, members: [url], bytes: Int64(gbSize * Double(gb)),
                                  newestModification: ago(days))
        }
        let out = "\(home)/Projects/ai-animations/out"
        let bundles = ["bundle-a1f3c2", "bundle-9be41d", "bundle-77d0aa", "bundle-c03e5b", "bundle-41fa90", "bundle-e8b217"]
            .map { URL(fileURLWithPath: "\(out)/\($0)", isDirectory: true) }
        return [
            SpaceCandidate(id: "c1", kind: .group, url: URL(fileURLWithPath: out, isDirectory: true), members: bundles,
                           pattern: "bundle-*", bytes: Int64(38.4 * Double(gb)), newestModification: ago(2)),
            folder("c2", "\(home)/Movies/Exports", 28.7, 60),
            folder("c3", "\(home)/Library/Application Support/Orbit Studio", 16.2, 1),
            folder("c4", "\(home)/Recordings", 12.6, 3),
            folder("c5", "\(home)/Datasets/street-scenes-2025", 9.1, 140),
            folder("c6", "\(home)/Code/old-site/node_modules", 4.2, 410),
        ]
    }

    /// Names that don't fit: a deep folder with a long name, and a group with a long pattern.
    func longNameFolders() -> [SpaceCandidate] {
        let base = "/Users/anna/Library/Application Support/Orbit Studio Professional Edition/Render Cache/Projects"
        let deep = URL(fileURLWithPath: "\(base)/Wedding of Sam and Alex, full ceremony, 4K masters (final final v3)",
                       isDirectory: true)
        let parent = URL(fileURLWithPath: "/Users/anna/Projects/a-very-long-project-name-for-the-winter-campaign/out",
                         isDirectory: true)
        let members = (1...12).map { parent.appendingPathComponent("render-bundle-winter-campaign-\($0)", isDirectory: true) }
        return [
            SpaceCandidate(id: "c1", kind: .folder, url: deep, members: [deep], bytes: 61 * gb,
                           newestModification: Date().addingTimeInterval(-5 * 86_400)),
            SpaceCandidate(id: "c2", kind: .group, url: parent, members: members, pattern: "render-bundle-winter-campaign-*",
                           bytes: 22 * gb, newestModification: Date().addingTimeInterval(-86_400)),
        ]
    }

    /// The roomy Mac, scanned, with the folder search done; optionally with AI analysis's answers merged.
    func loadedUnknown(_ model: AppModel, license: LicenseState = .pro(licensee: "License 7F2A"), ai: Bool) {
        model.loadPreview(report: unknownReport(), disk: roomyDisk, license: license, phase: .finished,
                          fullDiskAccess: true, welcome: false)
        model.previewUnknown(unknownFolders())
        if ai {
            let answers = aiFindings()
            model.previewAI(enabled: license.isPro, credits: license.isPro ? aiCredits(spent: 14) : nil,
                            lastRun: license.isPro ? aiLastRun : AIRunCost(charged: 0, remaining: nil, ownKey: false, free: true),
                            phase: .done, freeUsed: !license.isPro,
                            results: answers.results, info: answers.info, analyzedAt: Date())
        } else if license.isPro {
            model.previewAI(enabled: true, credits: aiCredits(spent: 13))
        }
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
            item("statement_88412.pdf", "Northbank bank statement 2026-10-31.pdf", .bankStatement, "Northbank", nil, "$", date(2026, 10, 31)),
            item("IMG_4240.HEIC", "Beach 2026-11-04 at 19.22.10.HEIC", .photo, nil, nil, "$", date(2026, 11, 4)),
            item("Screenshot 2026-11-28 at 10.14.03.png", "Flight status screenshot 2026-11-28 at 10.14.03.png", .screenshot),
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
        func group(_ name: String, _ size: Int64, _ paths: [String], sharing: SharedStorage? = nil) -> DuplicateGroup {
            let files = paths.map { DuplicateFile(url: URL(fileURLWithPath: "\(home)/\($0)/\(name)"), storage: sharing) }
            return DuplicateGroup(id: name, size: size, files: files, keep: files[0].url)
        }
        return [
            group("Holiday video.mov", 1_840_000_000, ["Movies", "Downloads", "Desktop"]),
            group("Figma-124.5.dmg", 210_000_000, ["Downloads", "Desktop"]),
            group("Thesis final.pdf", 18_400_000, ["Documents", "Downloads"]),
            group("Team offsite.key", 640_000_000, ["Documents", "Desktop"], sharing: SharedStorage(id: 7, users: 2)),   // made in Finder
        ]
    }

    func batches() -> [ChangeBatch] {
        let d = downloads.path
        let changes = [
            FileChange(kind: .move, from: "\(d)/168623.pdf", to: "\(docs.path)/Invoices/Kitepost Hosting invoice $1,511.52 2026-10-09.pdf",
                       bytes: 240_000, folderLabel: "Invoices"),
            FileChange(kind: .move, from: "\(d)/IMG_4240.HEIC", to: "\(docs.path)/Pictures/Beach 2026-11-04 at 19.22.10.HEIC",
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
