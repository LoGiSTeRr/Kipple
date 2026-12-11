import SwiftUI
import AppKit
import KippleCore

/// A summary shown after a fix.
struct FixSummary: Identifiable {
    let id = UUID()
    var reports: [FixReport]

    var bytes: Int64 { reports.reduce(0) { $0 + $1.bytes } }
    var succeededCount: Int { reports.reduce(0) { $0 + $1.succeeded.count } }
    var failures: [FixFailure] { reports.flatMap(\.failed) }
    var movedToTrash: Bool { reports.contains { $0.movedToTrash && !$0.succeeded.isEmpty } }
}

enum ActiveSheet: Identifiable {
    case detail(String)
    case confirm([FixPlan])
    case result(FixSummary)
    case fullDiskAccess
    case license

    var id: String {
        switch self {
        case .detail(let id): "detail-\(id)"
        case .confirm: "confirm"
        case .result(let s): "result-\(s.id)"
        case .fullDiskAccess: "fda"
        case .license: "license"
        }
    }
}

@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable {
        case idle
        case scanning
        case finished
        case failed(String)
    }

    // MARK: State

    private(set) var catalog: CulpritCatalog
    private(set) var catalogSource: CatalogSource
    private(set) var catalogError: String? = nil

    var phase: Phase = .idle
    var progress = ScanProgress.Snapshot()
    private(set) var report: ScanReport? = nil
    private(set) var disk: DiskInfo? = nil
    private(set) var fullDiskAccess: Bool
    private(set) var licenseState: LicenseState = .free
    var sheet: ActiveSheet? = nil
    var sidebarSelection: SidebarItem? = .storage
    var isFixing = false
    var growthAlerts: [GrowthAlert] = []
    var lastWatchCheck: Date? = nil

    var hasSeenWelcome: Bool {
        didSet { UserDefaults.standard.set(hasSeenWelcome, forKey: DefaultsKey.hasSeenWelcome) }
    }

    var watcherEnabled: Bool {
        didSet {
            UserDefaults.standard.set(watcherEnabled, forKey: DefaultsKey.watcherEnabled)
            updateMenuBar()
        }
    }

    /// Bound to the MenuBarExtra. Only shown for Pro with the watcher on.
    ///
    /// SwiftUI writes this binding back on every scene update. An @Observable property announces a
    /// change on *every* write, even of the same value, which re-runs the scene and writes again:
    /// an endless update loop (100% CPU at launch). So equal writes are ignored here.
    @ObservationIgnored private var menuBarInsertedStorage = false
    var menuBarInserted: Bool {
        get {
            access(keyPath: \.menuBarInserted)
            return menuBarInsertedStorage
        }
        set {
            guard newValue != menuBarInsertedStorage else { return }
            withMutation(keyPath: \.menuBarInserted) { menuBarInsertedStorage = newValue }
            // The user removed the icon from the menu bar: treat that as turning the watcher off.
            if !newValue && watcherEnabled && licenseState.isPro { watcherEnabled = false }
        }
    }

    // MARK: Services

    @ObservationIgnored let license: any LicenseService = StubLicenseService()
    @ObservationIgnored let removalLog = RemovalLog()
    @ObservationIgnored let identity = AppIdentityProvider()
    @ObservationIgnored let tidy = TidyModel()
    /// The Storage jar. It only shows what the scan found and what the user cleaned.
    @ObservationIgnored let jar = JarModel()
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var cachedWatcher: GrowthWatcher? = nil
    var watcher: GrowthWatcher {
        if let cachedWatcher { return cachedWatcher }
        let w = GrowthWatcher(model: self)
        cachedWatcher = w
        return w
    }

    init() {
        let defaults = UserDefaults.standard
        hasSeenWelcome = defaults.bool(forKey: DefaultsKey.hasSeenWelcome)
        watcherEnabled = defaults.bool(forKey: DefaultsKey.watcherEnabled)
        fullDiskAccess = FullDiskAccess.isGranted()
        disk = DiskInfo.current()
        do {
            let loaded = try CatalogLoader.loadDefault()
            catalog = loaded.catalog
            catalogSource = loaded.source
        } catch {
            catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 0, culprits: [])
            catalogSource = .bundled
            catalogError = error.localizedDescription
        }
        tidy.app = self
        Task { await self.loadLicense() }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.appBecameActive() }
        }
    }

    // MARK: Derived

    var isPro: Bool { licenseState.isPro }
    var isEmergency: Bool { disk?.isCriticallyLow ?? false }

    var foundResults: [CulpritResult] { report?.found ?? [] }
    var fixableResults: [CulpritResult] { foundResults.filter { $0.culprit.risk != .guideOnly } }
    var guideResults: [CulpritResult] {
        (report?.results ?? []).filter { $0.culprit.risk == .guideOnly && ($0.status == .found || $0.status == .unreadable) }
    }
    var hiddenByFullDiskAccess: [CulpritResult] { report?.hiddenByFullDiskAccess ?? [] }
    var safeResults: [CulpritResult] { foundResults.filter { $0.culprit.risk == .safe } }
    var reviewResults: [CulpritResult] { foundResults.filter { $0.culprit.risk == .review } }

    /// Everything Kipple could remove (safe + review), with known sizes.
    var freeableBytes: Int64 {
        fixableResults.filter(\.sizeIsKnown).reduce(0) { $0 + $1.totalBytes }
    }

    /// What "Clean up safe items" moves to the Trash: safe, one-click, no password needed.
    var safeCleanPlans: [FixPlan] {
        safeResults
            .filter { $0.culprit.fix == .trash && !$0.culprit.needsAdmin && $0.totalBytes > 0 }
            .map { FixPlan(culprit: $0.culprit, items: $0.items) }
    }
    var safeCleanBytes: Int64 { safeCleanPlans.reduce(0) { $0 + $1.totalBytes } }

    func result(id: String) -> CulpritResult? { report?.results.first { $0.id == id } }

    var menuBarTitle: String {
        guard let disk else { return "Kipple" }
        return "\(disk.availableBytes.byteString) free"
    }

    // MARK: Scanning

    func finishWelcome() {
        hasSeenWelcome = true
        startScan()
    }

    func startScan() {
        guard phase != .scanning else { return }
        scanTask?.cancel()
        refreshFullDiskAccess()
        phase = .scanning
        progress = .init()
        if report == nil { jar.beginScan() }
        let tracker = ScanProgress()
        let scanner = DiskScanner(catalog: catalog, environment: ScanEnvironment(fullDiskAccess: fullDiskAccess))

        scanTask = Task {
            let poller = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    self?.progress = tracker.snapshot
                    try? await Task.sleep(for: .milliseconds(150))
                }
            }
            defer { poller.cancel() }
            do {
                let report = try await scanner.scan(progress: tracker)
                self.report = report
                self.disk = report.disk ?? DiskInfo.current()
                self.phase = .finished
                self.jar.load(report: report, disk: self.disk, animated: true)
            } catch is CancellationError {
                self.phase = self.report == nil ? .idle : .finished
            } catch {
                self.phase = .failed(error.localizedDescription)
            }
        }
    }

    func cancelScan() {
        scanTask?.cancel()
    }

    func refreshDisk() {
        disk = DiskInfo.current()
    }

    func refreshFullDiskAccess() {
        fullDiskAccess = FullDiskAccess.isGranted()
    }

    private func appBecameActive() {
        let had = fullDiskAccess
        refreshFullDiskAccess()
        refreshDisk()
        // The user just came back from System Settings with access turned on.
        if !had && fullDiskAccess && hasSeenWelcome {
            if case .fullDiskAccess = sheet { sheet = nil }
            startScan()
        }
    }

    // MARK: Full Disk Access

    func openFullDiskAccessSettings() {
        FullDiskAccess.registerWithSystem()
        NSWorkspace.shared.open(FullDiskAccess.settingsURL)
        UserDefaults.standard.set(true, forKey: DefaultsKey.fdaExplained)
    }

    // MARK: Fixing

    /// The Fix button. Guide-only → detail sheet. Free → license sheet. Review → detail sheet to pick items.
    func fixTapped(_ result: CulpritResult) {
        switch result.culprit.risk {
        case .guideOnly, .review:
            sheet = .detail(result.id)
        case .safe:
            guard isPro else { sheet = .license; return }
            requestFix(result, items: result.items)
        }
    }

    func requestFix(_ result: CulpritResult, items: [ScanItem]) {
        guard isPro else { sheet = .license; return }
        guard !items.isEmpty else { return }
        sheet = .confirm([FixPlan(culprit: result.culprit, items: items)])
    }

    /// Emergency mode: the three biggest one-click safe fixes, so the Mac is usable again.
    var emergencyPlans: [FixPlan] {
        foundResults
            .filter { $0.culprit.risk == .safe && $0.culprit.fix == .trash && !$0.culprit.needsAdmin && $0.totalBytes > 0 }
            .sorted { $0.totalBytes > $1.totalBytes }
            .prefix(3)
            .map { FixPlan(culprit: $0.culprit, items: $0.items) }
    }

    /// A pebble dragged out of the jar onto the Trash. Same as Fix: Pro, then the confirmation list.
    func droppedInTrash(_ pebble: Pebble) {
        guard let id = pebble.culpritID, let result = result(id: id), pebble.isMovable else { return }
        let ids = Set(pebble.itemIDs)
        let items = result.items.filter { ids.contains($0.id) }
        if result.culprit.fix == .trash {
            requestFix(result, items: items)
        } else {
            sheet = .detail(id)
        }
    }

    func cleanAllSafe() {
        guard isPro else { sheet = .license; return }
        let plans = safeCleanPlans
        guard !plans.isEmpty else { return }
        sheet = .confirm(plans)
    }

    func startEmergencyFix() {
        guard isPro else { sheet = .license; return }
        let plans = emergencyPlans
        guard !plans.isEmpty else { return }
        sheet = .confirm(plans)
    }

    /// Run confirmed plans.
    func perform(_ plans: [FixPlan]) async {
        isFixing = true
        defer { isFixing = false }
        let fixer = makeFixer()
        var reports: [FixReport] = []
        for plan in plans {
            reports.append(await fixer.execute(plan))
        }
        apply(reports)
        refreshDisk()
        sheet = .result(FixSummary(reports: reports))
    }

    /// The plan for "Empty Trash", offered after moving things to the Trash.
    var emptyTrashPlan: FixPlan? {
        guard let culprit = catalog.culprit(id: "trash") else { return nil }
        let existing = result(id: "trash")?.items ?? []
        let items = existing.isEmpty
            ? [ScanItem(id: "trash", title: "Everything in the Trash",
                        url: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash"))]
            : existing
        return FixPlan(culprit: culprit, items: items)
    }

    private func makeFixer() -> Fixer {
        Fixer(
            pathGuard: PathGuard(culprits: catalog.culprits),
            privileged: AppleScriptPrivileged(),
            log: removalLog
        )
    }

    /// Remove fixed items from the results so the list matches reality without a rescan.
    private func apply(_ reports: [FixReport]) {
        jar.remove(itemIDs: Set(reports.flatMap { $0.succeeded.map(\.id) }),
                   inTrash: Set(reports.filter(\.movedToTrash).flatMap { $0.succeeded.map(\.id) }))
        if reports.contains(where: { $0.culprit.id == "trash" && !$0.succeeded.isEmpty }) {
            jar.trashEmptied()
        }
        guard var report else { return }
        for fix in reports where !fix.succeeded.isEmpty {
            guard let i = report.results.firstIndex(where: { $0.id == fix.culprit.id }) else { continue }
            let done = Set(fix.succeeded.map(\.id))
            report.results[i].items.removeAll { done.contains($0.id) }
            if report.results[i].items.isEmpty { report.results[i].status = .empty }
        }
        report.results.sort { $0.totalBytes > $1.totalBytes }
        self.report = report
    }

    // MARK: License

    func loadLicense() async {
        licenseState = await license.currentState()
        updateMenuBar()
        if licenseState.isPro && watcherEnabled { watcher.start() }
    }

    func activate(key: String) async throws {
        licenseState = try await license.activate(key: key)
        updateMenuBar()
    }

    func deactivateLicense() async {
        await license.deactivate()
        licenseState = .free
        updateMenuBar()
    }

    var purchaseURL: URL? {
        (Bundle.main.object(forInfoDictionaryKey: "KipplePurchaseURL") as? String).flatMap(URL.init(string:))
    }

    // MARK: Previews (CI screenshots)

    #if DEBUG
    func loadPreview(report: ScanReport?, disk: DiskInfo, license: LicenseState, phase: Phase,
                     progress: ScanProgress.Snapshot = .init(), fullDiskAccess: Bool, welcome: Bool) {
        self.report = report
        self.disk = disk
        self.licenseState = license
        self.phase = phase
        self.progress = progress
        self.fullDiskAccess = fullDiskAccess
        self.hasSeenWelcome = !welcome
        if let report {
            jar.load(report: report, disk: disk, animated: false)
        } else if phase == .scanning {
            jar.beginScan()
        }
    }

    /// The jar right after "Free up": safe items gone, more room. Screenshots only; nothing is touched.
    func previewCleanedSafe() {
        let plans = safeCleanPlans
        let ids = Set(plans.flatMap { $0.items.map(\.id) })
        // Moving to the Trash doesn't free space until it's emptied, so the disk stays as it is.
        jar.remove(itemIDs: ids, inTrash: ids)
        guard var report else { return }
        for i in report.results.indices where report.results[i].culprit.risk == .safe {
            report.results[i].items.removeAll { ids.contains($0.id) }
            if report.results[i].items.isEmpty { report.results[i].status = .empty }
        }
        self.report = report
    }
    #endif

    // MARK: Menu bar & watcher

    private func updateMenuBar() {
        let active = licenseState.isPro && watcherEnabled
        if menuBarInserted != active { menuBarInserted = active }
        UserDefaults.standard.set(active, forKey: DefaultsKey.menuBarActive)
        if active { watcher.start() } else { watcher.stop() }
    }
}
