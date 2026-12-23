import SwiftUI
import AppKit
import KippleCore
import os

/// A summary shown after a fix.
struct FixSummary: Identifiable {
    let id = UUID()
    var reports: [FixReport]
    /// Free space before and after, measured: what a permanent clean (Empty Trash, snapshots) really gave back.
    var freeBefore: Int64? = nil
    var freeAfter: Int64? = nil

    var bytes: Int64 { reports.reduce(0) { $0 + $1.bytes } }
    var succeededCount: Int { reports.reduce(0) { $0 + $1.succeeded.count } }
    var failures: [FixFailure] { reports.flatMap(\.failed) }
    var movedToTrash: Bool { reports.contains { $0.movedToTrash && !$0.succeeded.isEmpty } }
    /// Warnings that the Removal Log couldn't be written (each said once).
    var logWarnings: [String] { Array(Set(reports.compactMap(\.logError))).sorted() }
}

/// The last clean that moved things to the Trash, offered for Put Back right on the Storage screen.
struct LastClean: Equatable {
    var bytes: Int64
    var paths: [String]
    var date: Date
}

/// One folder AI analysis looked at: which candidate it belongs to (a group of render bundles is one), and the answer.
struct AIItemInfo: Equatable {
    var candidateID: String
    var verdict: AIVerdict?
    /// For a group: the shared name pattern ("bundle-*").
    var pattern: String?
    var memberCount: Int
}

/// One row of "Kipple doesn't recognise these": a big folder (or a set of look-alike folders in one place) that
/// nothing on Kipple's list explains, and what AI analysis said about it, when it was asked.
struct UnknownFolderRow: Identifiable, Equatable {
    var candidate: SpaceCandidate
    /// What's still there: folders cleaned since (through AI analysis) are left out.
    var members: [URL]
    var bytes: Int64
    /// What the last AI analysis said, when it looked at these folders.
    var ai: AIItemInfo?
    /// The AI analysis result in the list that holds these folders now (Found by AI analysis, or keep).
    var aiCulpritID: String?

    var id: String { candidate.id }
    var isGroup: Bool { candidate.kind == .group }
}

enum ActiveSheet: Identifiable {
    case detail(String)
    case confirm([FixPlan])
    case result(FixSummary)
    case fullDiskAccess
    case license
    /// Talk to Daniel in a sheet, while the welcome or access step covers the window.
    case help
    /// What AI analysis sends, and a yes before it's on. `analyzeAfter`: the Storage button opened it, so
    /// turning it on also runs the analysis that was asked for.
    case aiConsent(analyzeAfter: Bool)

    var id: String {
        switch self {
        case .detail(let id): "detail-\(id)"
        case .confirm(let plans): "confirm-" + plans.map(\.id.uuidString).joined(separator: ",")
        case .result(let s): "result-\(s.id)"
        case .fullDiskAccess: "fda"
        case .license: "license"
        case .help: "help"
        case .aiConsent: "ai-consent"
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
    /// The system's own words for the last scan failure, for the Tell Daniel draft.
    private(set) var scanErrorDetail: String? = nil

    /// A scan failure in plain words, with what to do next.
    static func plainScanError(_ error: Error) -> String {
        let ns = error as NSError
        let code = ns.domain == NSPOSIXErrorDomain ? ns.code : (ns.userInfo[NSUnderlyingErrorKey] as? NSError)?.code ?? -1
        switch (ns.domain, ns.code, code) {
        case (NSCocoaErrorDomain, NSFileReadNoPermissionError, _), (_, _, Int(EPERM)), (_, _, Int(EACCES)):
            return "macOS didn't let it read a folder. Turning on Full Disk Access usually fixes this."
        case (NSCocoaErrorDomain, NSFileReadNoSuchFileError, _), (NSCocoaErrorDomain, NSFileNoSuchFileError, _), (_, _, Int(ENOENT)):
            return "a folder disappeared while it looked (a drive ejected, or an app cleaning up). Look again."
        case (_, _, Int(EBUSY)), (_, _, Int(EIO)):
            return "the disk was busy or didn't answer. Wait a moment, then look again."
        default:
            return "something unexpected happened. Look again; if it keeps happening, tell Daniel."
        }
    }

    var phase: Phase = .idle
    var progress = ScanProgress.Snapshot()
    private(set) var report: ScanReport? = nil {
        didSet {
            derive()
            // A notification clicked before the scan had results: show that space hog once they're in.
            if let id = pendingCulprit, result(id: id) != nil {
                pendingCulprit = nil
                sheet = .detail(id)
            }
        }
    }
    @ObservationIgnored private var pendingCulprit: String? = nil
    private(set) var disk: DiskInfo? = nil
    private(set) var fullDiskAccess: Bool
    private(set) var licenseState: LicenseState = .free {
        didSet {
            if case .pro(let label) = licenseState {
                UserDefaults.standard.set(label, forKey: DefaultsKey.lastLicensee)
            } else {
                UserDefaults.standard.removeObject(forKey: DefaultsKey.lastLicensee)
            }
        }
    }
    /// A note under the license in Settings (e.g. the server couldn't free the key).
    var licenseNote: String? = nil
    @ObservationIgnored private var licenseCheckedAt: Date?
    var sheet: ActiveSheet? = nil
    var sidebarSelection: SidebarItem? = .storage
    var isFixing = false
    var growthAlerts: [GrowthAlert] = []
    /// What the last clean moved to the Trash (for Put Back on the Storage screen).
    var lastClean: LastClean? = nil
    /// Bumped whenever the Removal Log changes (a clean, a Put Back), so an open log window reloads.
    var logRevision = 0
    /// A short note after Put Back, when something couldn't come back.
    var cleanNote: String? = nil
    var lastWatchCheck: Date? = nil

    // MARK: AI analysis state

    enum AIPhase: Equatable {
        case idle
        /// Looking for big folders Kipple doesn't recognise (on this Mac, nothing sent yet).
        case finding(ScanProgress.Snapshot)
        /// The descriptions went to the license server; waiting for the answers.
        case asking
        case failed(String)
        case done
    }

    /// Off until the user turns it on (the consent sheet, or Settings › AI analysis).
    var aiEnabled: Bool {
        didSet {
            guard !isPreview else { return }
            UserDefaults.standard.set(aiEnabled, forKey: DefaultsKey.aiEnabled)
        }
    }
    /// The last quota the server gave (kept between launches, so the button can say what's left right away).
    private(set) var aiQuota: AIQuota? = nil
    var aiPhase: AIPhase = .idle
    /// A friendly word after an analysis that didn't need the server ("everything big is already explained").
    var aiNote: String? = nil
    /// The last analysis's results and the culprits the path guard gets for them.
    private(set) var aiFindings: AIFindingsResult? = nil
    /// Per analysed folder (by path): which candidate it came from and what the AI said, for the detail sheet.
    private(set) var aiItemInfo: [String: AIItemInfo] = [:] {
        didSet { deriveUnknown() }
    }
    /// When the findings on screen were analysed.
    private(set) var aiAnalyzedAt: Date? = nil

    // MARK: Folders Kipple doesn't recognise

    enum UnknownPhase: Equatable {
        case idle
        /// Looking for big folders nothing on Kipple's list explains (after a scan, in the background).
        case looking
        case done
        case failed
    }

    private(set) var unknownPhase: UnknownPhase = .idle
    /// The last search's folders, biggest first (at most 20, each at least 1 GB).
    private(set) var unknownFolders: [SpaceCandidate] = [] {
        didSet { deriveUnknown() }
    }
    /// What the Storage list shows: the folders above, minus what was cleaned since, with the AI's answers.
    private(set) var unknownRows: [UnknownFolderRow] = []
    /// Cleaned since the search (path → bytes), so their rows shrink or go; Put Back brings them back.
    @ObservationIgnored private var unknownRemoved: [String: Int64] = [:]
    @ObservationIgnored private var unknownTask: Task<Void, Never>?
    /// The scan (its finish time) the folders above were found for.
    @ObservationIgnored private var unknownReportDate: Date?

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

    @ObservationIgnored let license: any LicenseService = LicenseServices.make()
    @ObservationIgnored let removalLog = RemovalLog()
    @ObservationIgnored let identity = AppIdentityProvider()
    @ObservationIgnored let tidy = TidyModel()
    /// "Talk to Daniel": messages to the founder and his replies.
    @ObservationIgnored let support = SupportModel()
    /// The Storage jar. It only shows what the scan found and what the user cleaned.
    @ObservationIgnored let jar = JarModel()
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    /// Items cleaned since the scan, so Put Back can bring them back into the list.
    @ObservationIgnored private var removedItems: [String: (culpritID: String, item: ScanItem)] = [:]
    @ObservationIgnored private var cachedWatcher: GrowthWatcher? = nil
    /// AI analysis through the license server (or a stand-in that says it isn't available). Flow tests and
    /// previews put a fake here.
    @ObservationIgnored var aiAnalyzer: any AIAnalyzing = AIServices.make()
    /// The last analysis, kept for the next launch (Application Support/Kipple/ai-analysis.json).
    @ObservationIgnored var aiStore = AIAnalysisStore()
    @ObservationIgnored private var aiTask: Task<Void, Never>?
    /// True while the scan that AI analysis started first is running (Cancel stops it too).
    @ObservationIgnored private var aiStartedScan = false
    /// Flow tests only (debug builds): the license key AI analysis sends, so the whole button path can run against
    /// the fake server without a real key. Nothing else ever sets it.
    @ObservationIgnored var aiKeyOverride: String? = nil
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
        aiEnabled = defaults.bool(forKey: DefaultsKey.aiEnabled)
        aiQuota = defaults.data(forKey: DefaultsKey.aiQuota).flatMap { try? JSONDecoder().decode(AIQuota.self, from: $0) }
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
        // Show what the last check confirmed right away; the real check runs next and corrects it. Without this,
        // a Pro user sees locks and "Get Kipple Pro" at every launch until the check returns (seconds, offline).
        // Faking the value only lasts until that check: the service itself decides.
        if let label = defaults.string(forKey: DefaultsKey.lastLicensee) { licenseState = .pro(licensee: label) }
        tidy.app = self
        support.app = self
        if support.hasConversation { Task { await self.support.refresh() } }
        // Kipple often runs in the menu bar with its window closed: while a question waits for Daniel, look for his
        // answer now and then, so the "Daniel replied" note arrives without opening anything.
        Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15 * 60))
                guard let self else { return }
                if self.support.hasConversation && self.support.waitingForReply { await self.support.refresh() }
            }
        }
        let identity = self.identity
        jar.iconFor = { identity.identity(for: $0)?.icon }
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

    // Derived from the report once per change (views read these many times per frame).
    private(set) var foundResults: [CulpritResult] = []
    private(set) var fixableResults: [CulpritResult] = []
    private(set) var guideResults: [CulpritResult] = []
    private(set) var hiddenByFullDiskAccess: [CulpritResult] = []
    private(set) var safeResults: [CulpritResult] = []
    private(set) var reviewResults: [CulpritResult] = []
    /// What AI analysis found ("Found by AI analysis", then "AI analysis: keep"). Also in the lists above, by risk.
    private(set) var aiResults: [CulpritResult] = []

    private func derive() {
        foundResults = report?.found ?? []
        fixableResults = foundResults.filter { $0.culprit.risk != .guideOnly }
        guideResults = (report?.results ?? []).filter {
            $0.culprit.risk == .guideOnly && ($0.status == .found || $0.status == .unreadable)
        }
        hiddenByFullDiskAccess = report?.hiddenByFullDiskAccess ?? []
        safeResults = foundResults.filter { $0.culprit.risk == .safe }
        reviewResults = foundResults.filter { $0.culprit.risk == .review }
        aiResults = foundResults.filter { Self.isAI($0.culprit) }
            .sorted { ($0.culprit.risk == .review ? 0 : 1, -$0.totalBytes) < ($1.culprit.risk == .review ? 0 : 1, -$1.totalBytes) }
        deriveUnknown()
    }

    /// The rows of "Kipple doesn't recognise these": the last search's folders, without what was cleaned since,
    /// each with what AI analysis said about it (and where its answer sits in the list).
    private func deriveUnknown() {
        guard !unknownFolders.isEmpty else {
            if !unknownRows.isEmpty { unknownRows = [] }
            return
        }
        var holder: [String: String] = [:]
        for result in aiResults {
            for item in result.items {
                if let url = item.url { holder[Self.normalizedPath(url)] = result.id }
            }
        }
        let removed = unknownRemoved
        var rows: [UnknownFolderRow] = []
        for candidate in unknownFolders {
            var gone: Int64 = 0
            var members: [URL] = []
            var info: AIItemInfo? = nil
            var culpritID: String? = nil
            for member in candidate.members {
                let path = Self.normalizedPath(member)
                if let bytes = removed[path] {
                    gone += bytes
                    continue
                }
                members.append(member)
                if info == nil { info = aiItemInfo[path] }
                if culpritID == nil { culpritID = holder[path] }
            }
            guard !members.isEmpty else { continue }
            rows.append(UnknownFolderRow(candidate: candidate, members: members, bytes: max(0, candidate.bytes - gone),
                                         ai: info, aiCulpritID: culpritID))
        }
        if rows != unknownRows { unknownRows = rows }
    }

    /// Rows nothing explains yet: no AI answer in the list for them. These are part of the grey "Everything else".
    var unexplainedUnknownRows: [UnknownFolderRow] { unknownRows.filter { $0.aiCulpritID == nil } }

    // MARK: How much Kipple can explain

    /// What Kipple can name: what it found (its list, and AI analysis's answers), apps and your files, and macOS.
    /// TODO: use ScanReport's own explained number once KippleCore has it.
    nonisolated static func explainedBytes(of report: ScanReport) -> Int64 {
        report.culpritBytes + report.contextBytes + report.macOSBytes
    }

    /// Share of the used space Kipple can name (0…1), or nil without a disk measurement.
    nonisolated static func explainedFraction(of report: ScanReport) -> Double? {
        guard let used = report.disk?.usedBytes, used > 0 else { return nil }
        return min(1, max(0, Double(explainedBytes(of: report)) / Double(used)))
    }

    /// For the legend: nil while Kipple is looking, or when the disk couldn't be measured.
    var explainedFraction: Double? {
        guard phase != .scanning, let report else { return nil }
        return Self.explainedFraction(of: report)
    }

    /// "Kipple can name 91% of what's on your Mac". Rounded down, so it never claims more than it can.
    static func explainedLine(_ fraction: Double) -> String {
        if fraction >= 0.995 { return "Kipple can name nearly everything on your Mac" }
        return "Kipple can name \(Int((fraction * 100).rounded(.down)))% of what's on your Mac"
    }

    /// What a click on the grey "Everything else" (or "Private folders") pebble says. When Kipple found big
    /// folders it doesn't recognise, it says they're listed below instead of calling everything small.
    var privateMessage: String {
        guard let report else { return "Folders macOS keeps private until you allow Full Disk Access." }
        guard !unexplainedUnknownRows.isEmpty else { return report.privateMessage }
        if report.fullDiskAccess {
            return "App data across your Library, developer tools, shared system files, and big folders that aren't on Kipple's list. The biggest of these are listed below, under \"Kipple doesn't recognise these\"."
        }
        return report.privateMessage + " Some of it is big folders Kipple can see but doesn't recognise. The biggest are listed below."
    }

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

    /// Safe things the one Clean up button leaves for their own click: they ask for the password, or macOS's own
    /// tool removes them (simulators). Named under the button, so its amount and the "safe" total add up.
    var safeOneByOne: [CulpritResult] {
        safeResults.filter { r in
            r.sizeIsKnown && r.totalBytes > 0 && r.culprit.id != PebbleBuilder.trashCulpritID
                && (r.culprit.fix != .trash || r.culprit.needsAdmin)
        }
    }

    func result(id: String) -> CulpritResult? { report?.results.first { $0.id == id } }

    var menuBarTitle: String {
        guard let disk else { return "Kipple" }
        return "\(disk.availableBytes.byteString) free"
    }

    // MARK: Scanning

    func finishWelcome() {
        hasSeenWelcome = true
        refreshFullDiskAccess()
        // Without Full Disk Access the access step comes first (RootView shows it); the scan starts from there.
        if !needsAccessStep { startScan() }
    }

    /// Set by "Continue without it" on the access step. The first time it's for this launch only: next time Kipple
    /// asks again, because without access most of the disk stays a grey "private" stone. The second time is a
    /// clear answer: the full-window step stays away for 30 days (the in-app banner and Let Kipple Look… remain).
    var accessStepDismissed: Bool = {
        guard let until = UserDefaults.standard.object(forKey: "accessStepSkippedUntil") as? Date else { return false }
        return until > Date()
    }()
    /// A CI screenshot's model: views don't check the real disk or permissions.
    @ObservationIgnored var isPreview = false
    /// The "Kipple can check N more places" banner, closed with its ✕ (until next launch).
    var accessBannerClosed = false

    /// The full-window access step, before the scan: Kipple can't explain a Mac it can't see.
    var needsAccessStep: Bool { hasSeenWelcome && !fullDiskAccess && !accessStepDismissed }

    func continueWithoutAccess() {
        accessStepDismissed = true
        let defaults = UserDefaults.standard
        let skips = defaults.integer(forKey: "accessStepSkips") + 1
        defaults.set(skips, forKey: "accessStepSkips")
        if skips >= 2 {
            defaults.set(Date().addingTimeInterval(30 * 86_400), forKey: "accessStepSkippedUntil")
            defaults.set(0, forKey: "accessStepSkips")
        }
        if phase == .idle { startScan() }
    }

    /// The access step noticed access turned on (it checks every second while it's up).
    func accessGranted() {
        guard fullDiskAccess else { return }
        accessStepDismissed = true
        // The user is in System Settings: bring Kipple back to the front, so they see it carry on.
        NSApp.activate()
        if phase != .scanning { startScan() }
    }

    func startScan() {
        // Not while files are moving: the scan would measure them mid-move and bring cleaned items back.
        guard phase != .scanning, !isFixing, !tidy.isBusy, !AutoTidyWatcher.isBusy else { return }
        scanTask?.cancel()
        // The folder search belongs to the last scan: this one starts a fresh search when it's done.
        unknownTask?.cancel()
        unknownTask = nil
        if unknownPhase == .looking { unknownPhase = .idle }
        refreshFullDiskAccess()
        phase = .scanning
        progress = .init()
        jar.beginScan()
        lastClean = nil
        cleanNote = nil
        let tracker = ScanProgress()
        let scanner = DiskScanner(catalog: catalog, environment: ScanEnvironment(fullDiskAccess: fullDiskAccess))

        scanTask = Task {
            let poller = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    let now = tracker.snapshot
                    if self?.progress != now { self?.progress = now }   // no redraw when nothing moved
                    try? await Task.sleep(for: .milliseconds(150))
                }
            }
            defer { poller.cancel() }
            do {
                let scanned = self.withoutHidden(try await scanner.scan(progress: tracker))
                // The last AI analysis isn't part of the catalog: its answers come back into every new report.
                let report = await self.restoreSavedAIFindings(into: scanned)
                self.report = report
                self.disk = report.disk ?? DiskInfo.current()
                self.phase = .finished
                self.jar.load(report: report, disk: self.disk, animated: true)
                let free = self.disk.map { "\($0.availableBytes.byteString) free" } ?? "Done"
                let safe = self.safeFoundBytes
                AccessibilityNotification.Announcement("Done looking. \(free)" + (safe > 0 ? "; \(safe.byteString) is safe to clean." : ".")).post()
                // Looked while the person did something else: one bounce in the Dock says the jar is ready.
                if !NSApp.isActive { NSApp.requestUserAttention(.informationalRequest) }
                // Then, quietly: the big folders nothing on Kipple's list explains.
                self.findUnknownFolders(for: report)
            } catch is CancellationError {
                self.phase = self.report == nil ? .idle : .finished
                self.jar.endScan()
            } catch {
                self.scanErrorDetail = error.localizedDescription   // the raw text goes to Daniel, not on screen
                self.phase = .failed(Self.plainScanError(error))
                self.jar.endScan()
            }
        }
    }

    func cancelScan() {
        scanTask?.cancel()
    }

    // MARK: Folders Kipple doesn't recognise

    /// After every finished scan: the big folders nothing on Kipple's list explains, looked for quietly in the
    /// background (low priority, read-only, on this Mac). A new scan cancels it; it never holds up the jar or Clean
    /// up. Free: Kipple lists them, and only AI analysis (Pro) says what they are.
    /// `home` and `minimumBytes` are for flow tests (a throwaway home with small folders).
    func findUnknownFolders(for report: ScanReport, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                            minimumBytes: Int64 = UnknownSpaceFinder.defaultMinimumBytes) {
        unknownTask?.cancel()
        unknownPhase = .looking
        let finder = UnknownSpaceFinder(home: home, catalog: catalog, report: withoutAI(report),
                                        fullDiskAccess: fullDiskAccess, minimumBytes: minimumBytes)
        let reportDate = report.finishedAt
        // Background priority for the whole task: awaiting it never lifts it above the rest of the Mac.
        unknownTask = Task(priority: .background) { [weak self] in
            let found = try? await finder.find()
            guard !Task.isCancelled, let self else { return }
            if let found {
                self.setUnknownFolders(found, reportDate: reportDate)
                self.unknownPhase = .done
            } else {
                self.unknownPhase = .failed
            }
            self.unknownTask = nil
        }
    }

    /// Waits for the search above, when one is running (flow tests).
    func waitForUnknownFolders() async {
        await unknownTask?.value
    }

    private func setUnknownFolders(_ found: [SpaceCandidate], reportDate: Date) {
        unknownRemoved = [:]
        unknownReportDate = reportDate
        unknownFolders = found
    }

    func refreshDisk() {
        disk = DiskInfo.current()
    }

    func refreshFullDiskAccess() {
        // The access step asks every second: an @Observable write redraws even when the value is the same.
        let now = FullDiskAccess.isGranted()
        if now != fullDiskAccess { fullDiskAccess = now }
    }

    private func appBecameActive() {
        // Kipple can stay open for weeks (the menu bar watcher): look at the license again about once a day.
        if let checked = licenseCheckedAt, Date().timeIntervalSince(checked) > 86_400 {
            Task { await loadLicense() }
        } else {
            Task { await refreshAIQuota() }   // at most once a day, and only for Pro with AI analysis on
        }
        let had = fullDiskAccess
        let availableBefore = disk?.availableBytes
        // A reply from Daniel may have come in while Kipple was in the background.
        if support.hasConversation { Task { await support.refresh() } }
        refreshFullDiskAccess()
        refreshDisk()
        refreshTrash(availableBefore: availableBefore)
        // The user just came back from System Settings with access turned on.
        if !had && fullDiskAccess && hasSeenWelcome {
            if case .fullDiskAccess = sheet { sheet = nil }
            accessStepDismissed = true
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
            guard isPro else {
                needPro("Cleaning \(result.culprit.name) is part of Kipple Pro.") { [weak self] in self?.fixTapped(result) }
                return
            }
            requestFix(result, items: result.items)
        }
    }

    /// While a scan runs, its results will replace the list: a clean made now would be undone on screen
    /// (the scan measured those items before they went to the Trash). Cleaning waits for the scan.
    var canClean: Bool { phase != .scanning && !isFixing }

    /// A key from a kipple://activate?key=… link, waiting for the license sheet.
    @ObservationIgnored private var pendingKey: String?

    func handle(url: URL) {
        guard url.scheme == "kipple", url.host == "activate",
              let key = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "key" })?.value,
              !key.isEmpty else { return }
        pendingKey = key
        sheet = .license
    }

    func takePendingKey() -> String? {
        defer { pendingKey = nil }
        return pendingKey
    }

    // MARK: Hidden space hogs

    /// Space hogs the user asked Kipple never to suggest again (Settings can bring them back).
    private(set) var hiddenCulprits: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "hiddenCulprits") ?? [])

    func hide(_ culpritID: String) {
        hiddenCulprits.insert(culpritID)
        UserDefaults.standard.set(Array(hiddenCulprits), forKey: "hiddenCulprits")
        if let report {
            self.report = withoutHidden(report)
            jar.load(report: self.report!, disk: disk, animated: false, force: true, keepCleaned: true)
        }
        sheet = nil
    }

    func unhideAll() {
        hiddenCulprits = []
        UserDefaults.standard.removeObject(forKey: "hiddenCulprits")
        startScan()
    }

    private func withoutHidden(_ report: ScanReport) -> ScanReport {
        guard !hiddenCulprits.isEmpty else { return report }
        var r = report
        r.results.removeAll { hiddenCulprits.contains($0.culprit.id) }
        return r
    }

    /// From a notification or the menu bar: show that space hog.
    func openCulprit(_ id: String) {
        sidebarSelection = .storage
        if result(id: id) != nil { sheet = .detail(id) } else { pendingCulprit = id }
    }

    func requestFix(_ result: CulpritResult, items: [ScanItem]) {
        guard canClean else {
            // A pebble dropped on the bin while Kipple looks again: say why nothing happened.
            if phase == .scanning { cleanNote = "Kipple is still looking. Try again when it's done." }
            return
        }
        guard isPro else {
            needPro("Cleaning \(result.culprit.name) is part of Kipple Pro.") { [weak self] in self?.requestFix(result, items: items) }
            return
        }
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

    /// A pebble dragged out of the jar onto the Trash. Safe things go to the confirmation list (Pro);
    /// things that are yours to decide open their list, so you choose item by item. Kipple never guesses.
    func droppedInTrash(_ pebble: Pebble) {
        guard let id = pebble.culpritID, let result = result(id: id), pebble.isMovable else { return }
        let ids = Set(pebble.itemIDs)
        let items = result.items.filter { ids.contains($0.id) }
        if result.culprit.risk == .safe && result.culprit.fix == .trash && !items.isEmpty {
            requestFix(result, items: items)
        } else {
            detailPreselection = ids
            sheet = .detail(id)
        }
    }

    /// Items to tick when the detail sheet opens (the pebble that was dragged). Read once.
    @ObservationIgnored private var detailPreselection: Set<String>?

    func takeDetailPreselection() -> Set<String>? {
        defer { detailPreselection = nil }
        return detailPreselection
    }

    /// Everything safe the scan found, as the jar's legend counts it (the Trash is the bin, not a pebble).
    var safeFoundBytes: Int64 {
        safeResults.filter { $0.sizeIsKnown && $0.culprit.id != PebbleBuilder.trashCulpritID }
            .reduce(0) { $0 + $1.totalBytes }
    }

    /// The bin's Empty Trash button.
    /// What the person just tried that needs Pro, said at the top of the license sheet.
    var proReason: String? = nil
    /// …and that action, carried on once Pro is on (no hunting for the button again).
    @ObservationIgnored private var afterPro: (@MainActor () -> Void)?

    /// Free tried something Pro does: open the license sheet saying what, and resume it after activation.
    func needPro(_ reason: String, then action: @escaping @MainActor () -> Void) {
        proReason = reason
        afterPro = action
        sheet = .license
    }

    /// The license sheet closed: with Pro on, do what was blocked; either way, forget it.
    func licenseSheetClosed() {
        let action = afterPro
        afterPro = nil
        proReason = nil
        guard isPro, let action else { return }
        // Let the license sheet finish closing, then carry on: a new sheet can't open mid-dismissal.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            action()
        }
    }

    func emptyTrashTapped() {
        guard canClean else { return }
        guard isPro else { needPro("Emptying the Trash from Kipple is part of Kipple Pro.") { [weak self] in self?.emptyTrashTapped() }; return }
        guard let plan = emptyTrashPlan else { return }
        sheet = .confirm([plan])
    }

    func cleanAllSafe() {
        guard canClean else { return }
        guard isPro else {
            needPro("Cleaning up \(safeCleanBytes.byteString) in one click is part of Kipple Pro.") { [weak self] in self?.cleanAllSafe() }
            return
        }
        let plans = safeCleanPlans
        guard !plans.isEmpty else { return }
        sheet = .confirm(plans)
    }

    func startEmergencyFix() {
        guard canClean else { return }
        guard isPro else {
            needPro("Freeing up space in one click is part of Kipple Pro.") { [weak self] in self?.startEmergencyFix() }
            return
        }
        let plans = emergencyPlans
        guard !plans.isEmpty else { return }
        sheet = .confirm(plans)
    }

    /// Run confirmed plans.
    func perform(_ plans: [FixPlan]) async {
        guard !isFixing else { return } // a double click must not run the same plan twice
        // Results from long ago may no longer be true (an app reinstalled since: its "leftovers" are live data
        // again). Look again first; the user cleans from fresh results.
        if let report, Date().timeIntervalSince(report.finishedAt) > 12 * 3600 {
            let when = report.finishedAt.formatted(date: .abbreviated, time: .shortened)
            sheet = nil
            startScan()
            cleanNote = "These results were from \(when), so Kipple is looking again first. Clean up from the fresh results in a moment."
            return
        }
        isFixing = true
        defer { isFixing = false }
        refreshDisk()
        let freeBefore = disk?.availableBytes
        let fixer = makeFixer()
        var reports: [FixReport] = []
        for plan in plans {
            reports.append(await fixer.execute(plan))
        }
        apply(reports)
        logRevision += 1
        refreshDisk()
        let summary = FixSummary(reports: reports, freeBefore: freeBefore, freeAfter: disk?.availableBytes)
        // For support: counts only, never paths or names.
        Log.fixes.info("clean: \(summary.succeededCount, privacy: .public) done, \(summary.failures.count, privacy: .public) stayed, \(summary.bytes, privacy: .public) bytes")
        sheet = .result(summary)
        AccessibilityNotification.Announcement(summary.succeededCount == 0
            ? "Nothing was removed."
            : "Done. \(summary.bytes.byteString) \(summary.movedToTrash ? "moved to the Trash" : "removed").").post()
    }

    /// The plan for "Empty Trash", offered after moving things to the Trash.
    /// The Trash as it is now (the bin's measurement), not the list the scan saw: emptying it removes everything
    /// in it, including what was just cleaned and things the user put there themselves.
    var emptyTrashPlan: FixPlan? {
        guard let culprit = catalog.culprit(id: "trash") else { return nil }
        let bytes = jar.trashBytes > 0 ? jar.trashBytes : (result(id: "trash")?.totalBytes ?? 0)
        let item = ScanItem(id: "trash", title: "Everything in the Trash, including things you put there yourself",
                            url: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash"),
                            bytes: bytes)
        return FixPlan(culprit: culprit, items: [item])
    }

    /// Flow tests only (debug builds): culprits for their throwaway folder, so the real Fixer and its path guard
    /// can clean it. Nothing else ever sets it.
    @ObservationIgnored var extraCulprits: [Culprit] = []
    /// The catalog, plus the folders the last AI analysis called removable (exactly those, nothing above or beside).
    private var fixerCulprits: [Culprit] { catalog.culprits + extraCulprits + (aiFindings?.culprits ?? []) }

    private func makeFixer() -> Fixer {
        Fixer(
            pathGuard: PathGuard(culprits: fixerCulprits),
            privileged: AppleScriptPrivileged(),
            log: removalLog
        )
    }

    /// Remove fixed items from the results so the list matches reality without a rescan.
    /// The jar plays it once no sheet covers it.
    /// Items a clean moved to the Trash are counted in the Trash's result under this prefix.
    static let inTrashPrefix = "in-trash:"

    private func apply(_ reports: [FixReport]) {
        let trashed = reports.filter(\.movedToTrash)
        jar.enqueueRemoval(removed: Set(reports.flatMap { $0.succeeded.map(\.id) }),
                           inTrash: Set(trashed.flatMap { $0.succeeded.map(\.id) }))
        let all = trashed.flatMap { $0.succeeded.compactMap { $0.url?.path } }
        // Items inside a folder that went too have no log entry of their own (they come back with the folder):
        // only the top ones are Put Back's to count.
        let paths = all.filter { p in !all.contains { $0 != p && p.hasPrefix($0.hasSuffix("/") ? $0 : $0 + "/") } }
        if !paths.isEmpty {
            // Several cleans in a row add up: Put Back brings back all of them, and the strip shows the sum.
            let bytes = trashed.reduce(0) { $0 + $1.bytes }
            if let earlier = lastClean {
                lastClean = LastClean(bytes: earlier.bytes + bytes, paths: earlier.paths + paths, date: earlier.date)
            } else {
                lastClean = LastClean(bytes: bytes, paths: paths, date: Date())
            }
            cleanNote = nil
        }
        if reports.contains(where: { $0.culprit.id == PebbleBuilder.trashCulpritID && !$0.succeeded.isEmpty }) {
            jar.enqueueTrashEmptied()
            lastClean = nil
        }
        // Folders cleaned through AI analysis leave "Kipple doesn't recognise these" too (Put Back returns them).
        let cleanedFolders = reports.flatMap(\.succeeded).compactMap { item in item.url.map { (Self.normalizedPath($0), item.bytes) } }
        if !unknownFolders.isEmpty && !cleanedFolders.isEmpty {
            for (path, bytes) in cleanedFolders { unknownRemoved[path] = bytes }
            deriveUnknown()
        }
        guard var report else { return }
        for fix in reports where !fix.succeeded.isEmpty {
            guard let i = report.results.firstIndex(where: { $0.id == fix.culprit.id }) else { continue }
            // The Trash was emptied: everything the scan listed in it is gone, and none of it can come back.
            if fix.culprit.id == PebbleBuilder.trashCulpritID {
                report.results[i].items = []
                report.results[i].status = .empty
                continue
            }
            for item in fix.succeeded { removedItems[item.id] = (fix.culprit.id, item) }
            let done = Set(fix.succeeded.map(\.id))
            report.results[i].items.removeAll { done.contains($0.id) }
            if report.results[i].items.isEmpty { report.results[i].status = .empty }
            // Moved to the Trash, the bytes are still on the disk: count them there, or the space nothing
            // explains ("Everything else") would grow by exactly what was just cleaned.
            if fix.movedToTrash, let t = report.results.firstIndex(where: { $0.id == PebbleBuilder.trashCulpritID }),
               report.results[t].status == .found || report.results[t].status == .empty {
                report.results[t].items += fix.succeeded.map { item in
                    var moved = item
                    moved.id = Self.inTrashPrefix + item.id
                    return moved
                }
                report.results[t].status = .found
            }
        }
        report.results.sort { $0.totalBytes > $1.totalBytes }
        self.report = report
    }

    // MARK: Put Back and the Trash

    /// Put Back everything the last clean moved to the Trash (the Storage screen's undo).
    func putBackLastClean() async {
        guard let clean = lastClean else { return }
        lastClean = nil
        let wanted = Set(clean.paths)
        // One entry per path, the newest: a cache that regrew and was cleaned again has older entries too,
        // and putting those back after the newest would fail (the place is taken again).
        var seen = Set<String>()
        let entries = await removalLog.entries().filter { e in
            // Only this clean's entries (written just before it was recorded), never an older copy of the same folder.
            guard e.date >= clean.date.addingTimeInterval(-3600), let path = e.originalPath, wanted.contains(path),
                  !seen.contains(path), e.canPutBack else { return false }
            seen.insert(path)
            return true
        }
        // Already put back one by one in the Removal Log: not "couldn't be put back".
        let alreadyBack = Set(await removalLog.entries().filter { e in
            e.restored && e.date >= clean.date.addingTimeInterval(-3600) && e.originalPath.map(wanted.contains) == true
        }.compactMap(\.originalPath)).subtracting(entries.compactMap(\.originalPath))
        var back: [String] = []
        var failed = 0
        for e in entries {
            do {
                try await removalLog.putBack(e.id)
                if let p = e.originalPath { back.append(p) }
            } catch {
                failed += 1
            }
        }
        let missing = max(0, wanted.count - back.count - failed - alreadyBack.count)
        didPutBack(paths: back)
        if failed + missing > 0 {
            cleanNote = "\(failed + missing) of \(wanted.count) couldn't be put back (maybe the Trash was emptied). The Removal Log has the details."
        }
    }

    /// Things came back from the Trash: show them again in the list and in the jar.
    func didPutBack(paths: [String]) {
        // Whatever was inside a folder that came back came back with it.
        let prefixes = paths.map { $0.hasSuffix("/") ? $0 : $0 + "/" }
        let wanted = Set(paths)
        func matches(_ path: String) -> Bool { wanted.contains(path) || prefixes.contains { path.hasPrefix($0) } }
        // An item's id is usually its path; one whose id isn't (AI analysis findings) is matched by its path too.
        let inside = removedItems.compactMap { key, removed in
            matches(key) || removed.item.url.map({ matches($0.path) }) == true ? key : nil
        }
        let ids = wanted.union(inside)
        let removedBefore = unknownRemoved.count
        unknownRemoved = unknownRemoved.filter { !matches($0.key) }
        if unknownRemoved.count != removedBefore { deriveUnknown() }
        guard !ids.isEmpty else { return }
        logRevision += 1
        if var report {
            for id in ids {
                guard let removed = removedItems.removeValue(forKey: id),
                      let i = report.results.firstIndex(where: { $0.id == removed.culpritID }) else { continue }
                report.results[i].items.append(removed.item)
                report.results[i].status = .found
                // Back out of the Trash: no longer counted there.
                if let t = report.results.firstIndex(where: { $0.id == PebbleBuilder.trashCulpritID }) {
                    report.results[t].items.removeAll { $0.id == Self.inTrashPrefix + id }
                }
            }
            report.results.sort { $0.totalBytes > $1.totalBytes }
            self.report = report
        }
        jar.enqueueRestore(ids)
        // Put Back from the strip under the jar has no sheet to close, so play it now (found by the CI flow test).
        if sheet == nil { jar.playQueued() }
        refreshDisk()
    }

    /// Measure the Trash again: the user may have emptied it in Finder (or put things back) while away.
    /// Without Full Disk Access the Trash can't be read; then a jump in free space that matches it says it was emptied.
    @ObservationIgnored private var trashMeasuredAt: Date?

    private func refreshTrash(availableBefore: Int64?) {
        guard report != nil, !jar.hasQueuedChanges else { return }
        // A big Trash takes a moment to measure: not on every ⌘-Tab, at most once a minute.
        if let last = trashMeasuredAt, Date().timeIntervalSince(last) < 60 { return }
        trashMeasuredAt = Date()
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
        Task {
            let m = await Task.detached(priority: .utility) { SizeMeasurer.measure(url) }.value
            guard !jar.hasQueuedChanges else { return }
            if !m.rootUnreadable && !m.hadErrors {
                jar.setTrash(bytes: m.allocatedBytes)
            } else if let before = availableBefore, let now = disk?.availableBytes, jar.trashBytes > 0,
                      now - before >= jar.trashBytes * 8 / 10 {
                jar.setTrash(bytes: 0)
            }
        }
    }

    // MARK: License

    func loadLicense() async {
        licenseCheckedAt = Date()
        licenseState = await license.currentState()
        // A key Kipple still remembers but that isn't Pro right now says why, instead of a silent "Free".
        if !licenseState.isPro, let problem = await license.problem() {
            licenseNote = problem.errorDescription
        } else if licenseState.isPro {
            licenseNote = nil
        }
        updateMenuBar()
        if licenseState.isPro && watcherEnabled { watcher.start() }
        if licenseState.isPro && aiEnabled { Task { await self.refreshAIQuota() } }
    }

    /// The key this Mac remembers (refused or expired), to check again in one click.
    func rememberedKey() async -> String? { await license.rememberedKey() }

    func activate(key: String) async throws {
        licenseState = try await license.activate(key: key)
        licenseNote = nil
        updateMenuBar()
    }

    /// Kipple › Uninstall Kipple…: everything the FAQ asks people to do by hand, in one confirmed step. The license
    /// is freed for another Mac, the login item and Auto-tidy go, Kipple's own settings and records go, and the app
    /// moves itself to the Trash. The person's files are never touched; what Kipple put in the Trash stays there.
    func uninstall() async {
        let alert = NSAlert()
        alert.messageText = "Uninstall Kipple?"
        alert.informativeText = (isPro ? "Your license is freed on this Mac, so the key works on another one. " : "")
            + "Kipple stops opening at login, removes its own settings, History and Removal Log, and moves itself to "
            + "the Trash. Your files stay exactly as they are, and anything Kipple put in the Trash stays there."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Uninstall")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        if isPro, !(await license.deactivate()) {
            let offline = NSAlert()
            offline.messageText = "Kipple couldn't reach its license server"
            offline.informativeText = "Your key stays bound to this Mac until it's freed. Connect to the internet and "
                + "try again, or uninstall anyway and ask Daniel (hello@kippleclean.app) to free the key."
            offline.addButton(withTitle: "Try Later")
            offline.addButton(withTitle: "Uninstall Anyway")
            guard offline.runModal() == .alertSecondButtonReturn else { return }
        }
        await license.forget()
        LoginItem.set(false)
        tidy.autoTidyEnabled = false
        try? FileManager.default.removeItem(at: AppPaths.supportDirectory)
        if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        // The app itself last: to the Trash (Finder's Put Back can bring it back), then quit.
        _ = try? await NSWorkspace.shared.recycle([Bundle.main.bundleURL])
        NSApp.terminate(nil)
    }

    /// Settings › Forget This Key: a refunded or refused key stops showing its warning.
    func forgetLicense() async {
        await license.forget()
        licenseNote = nil
        licenseState = .free
        UserDefaults.standard.removeObject(forKey: DefaultsKey.lastLicensee)
        updateMenuBar()
    }

    func deactivateLicense() async {
        guard await license.deactivate() else {
            licenseNote = "Couldn't reach Kipple's license server, so the key is still on this Mac. Connect to the internet and try again."
            return
        }
        licenseNote = nil
        licenseState = .free
        updateMenuBar()
    }

    var purchaseURL: URL? {
        (Bundle.main.object(forInfoDictionaryKey: "KipplePurchaseURL") as? String).flatMap(URL.init(string:))
    }

    /// The Family checkout (up to 3 Macs): the same page with ?plan=family.
    var familyPurchaseURL: URL? {
        guard let base = purchaseURL, var parts = URLComponents(url: base, resolvingAgainstBaseURL: false) else { return nil }
        parts.queryItems = (parts.queryItems ?? []) + [URLQueryItem(name: "plan", value: "family")]
        return parts.url
    }

    // MARK: AI analysis

    /// What the license sheet says when Free presses AI analysis.
    static let aiProReason = "AI analysis explains the big folders Kipple doesn't recognise, in plain English."
    static let aiNothingToAnalyze = "Everything big on this Mac is already explained. No AI analysis was used."

    /// A result AI analysis made (not one from the catalog).
    static func isAI(_ culprit: Culprit) -> Bool {
        culprit.category == .aiAnalysis || culprit.id == AIFindings.reviewCulpritID || culprit.id == AIFindings.keepCulpritID
    }

    var aiIsRunning: Bool {
        switch aiPhase {
        case .finding, .asking: true
        case .idle, .failed, .done: false
        }
    }

    /// Analyses left this month, when the server has said (Pro with AI analysis on).
    var aiRemaining: Int? { aiQuota?.remaining(at: Date()) }

    /// All of this month's analyses are used: the button waits for the next month.
    var aiUsedUp: Bool { isPro && aiEnabled && aiRemaining == 0 }

    /// The AI analysis button can be pressed (Free and "not on yet" can: they lead to Pro and to the consent sheet).
    var canStartAIAnalysis: Bool { !aiIsRunning && phase != .scanning && !isFixing && !aiUsedUp }

    /// "1 January": the day the next month's analyses arrive (the quota resets at midnight UTC).
    static func aiDay(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.day().month(.wide)
        style.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return date.formatted(style)
    }

    /// Under the button: what's left, or when the next one comes. Nil when there's nothing to say.
    var aiCaption: String? {
        guard isPro, aiEnabled, let quota = aiQuota else { return nil }
        let left = quota.remaining(at: Date())
        if left == 0 { return "Next one on \(Self.aiDay(quota.resetsAt))" }
        return "\(left) left this month"
    }

    /// Settings: "2 of 3 left this month · resets 1 January".
    var aiQuotaLine: String? {
        guard let quota = aiQuota else { return nil }
        let now = Date()
        let left = quota.remaining(at: now)
        let resets = quota.resetsAt > now ? " · resets \(Self.aiDay(quota.resetsAt))" : ""
        return "\(left) of \(quota.limit) left this month" + resets
    }

    /// The Storage screen's AI analysis button. Free → Pro (and carries on after); not on yet → the consent sheet;
    /// then: a scan if there's none, the folders Kipple doesn't recognise, the AI's answers, merged into the list.
    func runAIAnalysis() {
        guard !aiIsRunning, phase != .scanning, !isFixing else { return }
        guard isPro else {
            needPro(Self.aiProReason) { [weak self] in self?.runAIAnalysis() }
            return
        }
        guard aiEnabled else {
            sheet = .aiConsent(analyzeAfter: true)
            return
        }
        if let quota = aiQuota, quota.remaining(at: Date()) == 0 {
            aiPhase = .failed(AIAnalysisError.quotaUsedUp(quota).errorDescription
                              ?? "This month's analyses are used up. The next one comes on \(Self.aiDay(quota.resetsAt)).")
            return
        }
        aiNote = nil
        aiPhase = .finding(.init())
        aiTask = Task { [weak self] in
            await self?.performAIAnalysis()
        }
    }

    func cancelAIAnalysis() {
        aiTask?.cancel()
        aiTask = nil
        if aiStartedScan && phase == .scanning { cancelScan() }
        aiStartedScan = false
        aiPhase = .idle
    }

    /// The consent sheet's yes: on, and (from the Storage button) the analysis that was asked for.
    func acceptAIConsent(analyze: Bool) {
        aiEnabled = true
        sheet = nil
        Task { await refreshAIQuota(force: true) }
        guard analyze else { return }
        // Let the sheet finish closing first: the results open the detail sheet.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            self?.runAIAnalysis()
        }
    }

    private func performAIAnalysis() async {
        // 1. Something to go on: a scan, when there's none yet.
        if report == nil {
            aiStartedScan = true
            startScan()
            await scanTask?.value
            aiStartedScan = false
            if Task.isCancelled { aiPhase = .idle; return }
        }
        guard let base = report else {
            aiPhase = .failed("Kipple couldn't finish looking at your Mac, so there was nothing to analyze. No AI analysis was used.")
            return
        }

        // 2. The big folders Kipple doesn't recognise (on this Mac, read-only). Earlier AI answers are left out of
        // what counts as explained, so this analysis looks at those folders again and replaces them. When the list
        // on screen was found for this very scan (and nothing was cleaned since), AI is asked about exactly those.
        let candidates: [SpaceCandidate]
        if unknownPhase == .done, unknownReportDate == base.finishedAt, unknownRemoved.isEmpty {
            candidates = unknownFolders
        } else {
            unknownTask?.cancel()
            unknownTask = nil
            unknownPhase = .looking
            let tracker = ScanProgress()
            let finder = UnknownSpaceFinder(catalog: catalog, report: withoutAI(base), fullDiskAccess: fullDiskAccess)
            aiPhase = .finding(tracker.snapshot)
            let poller = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    let now = tracker.snapshot
                    if let self, case .finding(let shown) = self.aiPhase, shown != now { self.aiPhase = .finding(now) }
                    try? await Task.sleep(for: .milliseconds(150))
                }
            }
            do {
                candidates = try await finder.find(progress: tracker)
                poller.cancel()
            } catch {
                poller.cancel()
                unknownPhase = unknownFolders.isEmpty ? .idle : .done
                if Task.isCancelled || error is CancellationError { aiPhase = .idle; return }
                aiPhase = .failed("Kipple couldn't look through your folders this time. No AI analysis was used. Try again in a moment.")
                return
            }
            // The list on screen is what AI is asked about.
            setUnknownFolders(candidates, reportDate: base.finishedAt)
            unknownPhase = .done
        }
        if Task.isCancelled { aiPhase = .idle; return }
        guard !candidates.isEmpty else {
            aiPhase = .done
            aiNote = Self.aiNothingToAnalyze
            AccessibilityNotification.Announcement(Self.aiNothingToAnalyze).post()
            return
        }

        // 3. Short, redacted descriptions (names and sizes, never contents). One folder at a time, so Cancel
        // is heard between them.
        var digests: [FolderDigest] = []
        for candidate in candidates {
            if Task.isCancelled { aiPhase = .idle; return }
            digests.append(await Task.detached(priority: .userInitiated) { DigestBuilder.digest(for: candidate) }.value)
        }
        if Task.isCancelled { aiPhase = .idle; return }
        let rememberedKey: String?
        if let override = aiKeyOverride {
            rememberedKey = override
        } else {
            rememberedKey = await license.rememberedKey()
        }
        guard let key = rememberedKey else {
            aiPhase = .failed(AIAnalysisError.notPro.errorDescription ?? "AI analysis needs Kipple Pro on this Mac.")
            return
        }

        // 4. The answers. Once the server has answered, they're kept even if Cancel came in meanwhile:
        // the analysis was used.
        aiPhase = .asking
        AccessibilityNotification.Announcement("Asking AI about \(digests.count) folder\(digests.count == 1 ? "" : "s").").post()
        let answer: (verdicts: [AIVerdict], quota: AIQuota)
        do {
            answer = try await aiAnalyzer.analyze(key: key, machine: MachineID.hashed, digests: digests)
        } catch let error as AIAnalysisError {
            if case .quotaUsedUp(let quota) = error { setAIQuota(quota) }
            if Task.isCancelled { aiPhase = .idle; return }
            aiPhase = .failed(error.errorDescription ?? "AI analysis didn't work this time. No analysis was used.")
            return
        } catch {
            if Task.isCancelled || error is CancellationError { aiPhase = .idle; return }
            aiPhase = .failed("AI analysis didn't work this time. No analysis was used. Try again in a moment.")
            return
        }
        setAIQuota(answer.quota)

        // 5. The safety rules (what may become removable), then 6. into the list, the jar and the path guard.
        let record = AIAnalysisRecord(analyzedAt: Date(), candidates: candidates, verdicts: answer.verdicts)
        let findings = await Task.detached(priority: .userInitiated) {
            AIFindings.build(candidates: record.candidates, verdicts: record.verdicts, analyzedAt: record.analyzedAt)
        }.value
        aiStore.save(record)
        applyAIFindings(findings, record: record)
        aiPhase = .done
        aiTask = nil

        let named = findings.results.reduce(0) { $0 + $1.items.count }
        if named == 0 {
            aiNote = "AI analysis looked at \(candidates.count) folder\(candidates.count == 1 ? "" : "s") but couldn't say what they are. Nothing changed."
            return
        }
        let removable = result(id: AIFindings.reviewCulpritID)
        AccessibilityNotification.Announcement("AI analysis done."
            + (removable.map { " \($0.totalBytes.byteString) may be yours to remove." } ?? "")).post()
        if sheet == nil {
            if removable != nil {
                sheet = .detail(AIFindings.reviewCulpritID)
            } else if result(id: AIFindings.keepCulpritID) != nil {
                sheet = .detail(AIFindings.keepCulpritID)
            }
        }
    }

    /// Findings into the report (replacing any earlier ones), the jar and the path guard. Not saved here: a real
    /// analysis saves its record; flow tests don't.
    func applyAIFindings(_ findings: AIFindingsResult, record: AIAnalysisRecord?) {
        aiFindings = findings
        aiItemInfo = Self.itemInfo(from: record)
        aiAnalyzedAt = findings.analyzedAt
        guard let report else { return }
        let merged = merging(findings.results, into: report)
        self.report = merged
        // New pebbles drop in; the ones already there stay, and what was cleaned this session stays cleaned.
        jar.load(report: merged, disk: disk, animated: true, force: true, keepCleaned: true)
    }

    /// Saved answers last this long. Folders change: an old "rebuildable" must not keep a folder removable.
    static let aiRecordLifetime: TimeInterval = 30 * 86_400

    /// The saved analysis, back in a fresh scan's report (at launch and after every rescan). Folders that are gone
    /// since are dropped by build. One older than 30 days is forgotten (its file deleted) and shows nothing.
    func restoreSavedAIFindings(into report: ScanReport) async -> ScanReport {
        guard let record = aiStore.load() else { return report }
        guard Date().timeIntervalSince(record.analyzedAt) <= Self.aiRecordLifetime else {
            aiStore.save(nil)
            aiFindings = nil
            aiItemInfo = [:]
            aiAnalyzedAt = nil
            return withoutAI(report)
        }
        let findings = await Task.detached(priority: .userInitiated) {
            AIFindings.build(candidates: record.candidates, verdicts: record.verdicts, analyzedAt: record.analyzedAt)
        }.value
        aiFindings = findings
        aiItemInfo = Self.itemInfo(from: record)
        aiAnalyzedAt = record.analyzedAt
        return merging(findings.results, into: report)
    }

    /// The report without AI analysis results.
    private func withoutAI(_ report: ScanReport) -> ScanReport {
        var r = report
        r.results.removeAll { Self.isAI($0.culprit) }
        return r
    }

    /// AI results into a report: earlier ones replaced, and nothing counted twice (a folder a catalog item now
    /// covers stays that item's).
    private func merging(_ ai: [CulpritResult], into report: ScanReport) -> ScanReport {
        var r = withoutAI(report)
        let claimed = Set(r.results.filter { $0.status == .found }
            .flatMap { $0.items.compactMap { $0.url.map { Self.normalizedPath($0) } } })
        for var result in ai {
            result.items.removeAll { item in
                guard let url = item.url else { return false }
                return Self.isInside(Self.normalizedPath(url), anyOf: claimed)
            }
            guard !result.items.isEmpty else { continue }
            r.results.append(result)
        }
        r.results.sort { $0.totalBytes > $1.totalBytes }
        return withoutHidden(r)
    }

    nonisolated static func normalizedPath(_ url: URL) -> String {
        let path = url.standardizedFileURL.path
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    private static func isInside(_ path: String, anyOf set: Set<String>) -> Bool {
        guard !set.isEmpty else { return false }
        var p = path
        while p.count > 1 {
            if set.contains(p) { return true }
            p = (p as NSString).deletingLastPathComponent
        }
        return false
    }

    private static func itemInfo(from record: AIAnalysisRecord?) -> [String: AIItemInfo] {
        guard let record else { return [:] }
        var out: [String: AIItemInfo] = [:]
        for c in record.candidates {
            let info = AIItemInfo(candidateID: c.id, verdict: record.verdicts.first { $0.id == c.id },
                                  pattern: c.pattern, memberCount: c.members.count)
            for member in c.members { out[normalizedPath(member)] = info }
            if c.kind == .folder { out[normalizedPath(c.url)] = info }
        }
        return out
    }

    /// What the AI said about this folder (and which group it belongs to).
    func aiInfo(for item: ScanItem) -> AIItemInfo? {
        if let url = item.url, let info = aiItemInfo[Self.normalizedPath(url)] { return info }
        return aiItemInfo[item.id]
    }

    private func setAIQuota(_ quota: AIQuota) {
        aiQuota = quota
        guard !isPreview else { return }
        if let data = try? JSONEncoder().encode(quota) { UserDefaults.standard.set(data, forKey: DefaultsKey.aiQuota) }
    }

    /// What's left this month, from the server: at launch and when Kipple comes back to the front (at most once a
    /// day), and when AI analysis is turned on. Only for Pro with AI analysis on. A failure keeps what was known.
    func refreshAIQuota(force: Bool = false) async {
        guard isPro, aiEnabled, !isPreview else { return }
        let defaults = UserDefaults.standard
        if !force, let checked = defaults.object(forKey: DefaultsKey.aiQuotaCheckedAt) as? Date,
           Date().timeIntervalSince(checked) < 86_400 { return }
        guard let key = await license.rememberedKey() else { return }
        defaults.set(Date(), forKey: DefaultsKey.aiQuotaCheckedAt)
        if let quota = try? await aiAnalyzer.quota(key: key, machine: MachineID.hashed) {
            setAIQuota(quota)
        }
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
        isPreview = true
        if let report {
            jar.load(report: report, disk: disk, animated: false)
        } else if phase == .scanning {
            jar.beginScan()
        }
    }

    /// AI analysis for a screenshot: on or off, a quota, a phase, and (optionally) results already merged.
    /// Call after loadPreview. Nothing is saved and nothing goes online.
    func previewAI(enabled: Bool, quota: AIQuota?, phase: AIPhase = .idle, note: String? = nil,
                   results: [CulpritResult] = [], info: [String: AIItemInfo] = [:], analyzedAt: Date? = nil) {
        isPreview = true
        aiEnabled = enabled
        aiQuota = quota
        aiPhase = phase
        aiNote = note
        aiItemInfo = info
        aiAnalyzedAt = analyzedAt
        guard !results.isEmpty, let report else { return }
        let merged = merging(results, into: report)
        self.report = merged
        jar.load(report: merged, disk: disk, animated: false, force: true)
    }

    /// "Kipple doesn't recognise these" for a screenshot: the folders a search found (or one still looking).
    /// Call after loadPreview (and before previewAI, or after: the rows pick up AI answers either way).
    func previewUnknown(_ folders: [SpaceCandidate], phase: UnknownPhase = .done) {
        isPreview = true
        setUnknownFolders(folders, reportDate: report?.finishedAt ?? Date())
        unknownPhase = phase
    }

    /// The jar right after "Clean up": safe items in the Trash. Screenshots only; nothing is touched.
    func previewCleanedSafe() {
        let plans = safeCleanPlans
        let ids = Set(plans.flatMap { $0.items.map(\.id) })
        // Moving to the Trash doesn't free space until it's emptied, so the disk stays as it is.
        jar.enqueueRemoval(removed: ids, inTrash: ids)
        jar.playQueued()
        lastClean = LastClean(bytes: plans.reduce(0) { $0 + $1.totalBytes }, paths: Array(ids), date: Date())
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

/// Kipple's log in Console.app (subsystem app.kipple): what happened, never which files.
enum Log {
    static let fixes = Logger(subsystem: "app.kipple", category: "clean")
    static let tidy = Logger(subsystem: "app.kipple", category: "tidy")
}
