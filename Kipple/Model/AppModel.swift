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
    /// Docker cleaned up inside its disk, and hands the space to macOS a little later.
    var comesBackSoon: Bool { reports.contains { $0.keepsItems && !$0.succeeded.isEmpty } }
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

/// One row of "Kipple doesn't recognize these": a big folder (or a set of look-alike folders in one place) that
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
    /// The wallet, password manager, mail app or messenger these folders belong to: never described to AI.
    var privateApp: String? = nil
    /// The user left it out of AI analysis: never described to AI either.
    var isLeftOut = false

    /// AI analysis asks about this one. The one place that says so, for the list, the button and the analysis itself.
    var canAskAI: Bool { privateApp == nil && !isLeftOut }

    var id: String { candidate.id }
    var isGroup: Bool { candidate.kind == .group }
    /// The AI would let it go, and Kipple's own look inside doesn't.
    var isKept: Bool { aiCulpritID == AIFindings.keepCulpritID && ai?.verdict?.isRemovable == true }
}

/// Where the user's own Anthropic key stands, for Settings and the credits sheet.
enum OwnKeyStatus: Equatable {
    case unknown
    case checking
    /// Checked and working.
    case ok
    /// Saved, but Anthropic said something worth knowing (no balance on the account, slow down).
    case warning(String)
    /// Not saved: the key didn't work, or Anthropic couldn't be reached.
    case failed(String)
}

/// What the last analysis cost, for the list's last row and the detail sheet.
struct AIRunCost: Equatable {
    var charged: Int
    /// Credits left after it (nil with the user's own key).
    var remaining: Int?
    var ownKey: Bool
    /// The one analysis every Mac gets without Pro.
    var free = false

    /// "Used 1 credit", or "Used your own key" (where the balance is right beside it).
    var used: String {
        if free { return "Your free analysis" }
        return ownKey ? "Used your own key" : "Used \(CreditsText.count(charged))"
    }

    /// "Used 1 credit · 286 left", or "Used your own key".
    var line: String {
        if ownKey || free { return used }
        return used + (remaining.map { " · \($0.formatted()) left" } ?? "")
    }
}

/// What the buy window opens with when Kipple has just shown what it can do on this Mac: the person's own number.
enum ProPitch: Equatable {
    /// What AI found that could go.
    case ai(Int64)
    /// AI found nothing to remove, but Kipple's own list did.
    case cleanUp(Int64)
}

/// Credits, said the same way everywhere.
enum CreditsText {
    /// "1 credit", "287 credits".
    static func count(_ n: Int) -> String { n == 1 ? "1 credit" : "\(n.formatted()) credits" }

    /// "about 1 credit", "about 13 credits".
    static func about(_ level: AILevelInfo) -> String { "about " + count(level.estimate) }
}

/// Why the AI credits sheet opened.
enum AICreditsReason: Equatable {
    /// An analysis at this level needed more credits than are left.
    case outOfCredits(AILevel)
    /// A kipple://redeem link (the code is filled in), or "Redeem a code".
    case redeem(code: String?)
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
    /// Out of AI credits (or a credits code to redeem): buy more, use your own key, or carry on without AI.
    case aiCredits(AICreditsReason)

    var id: String {
        switch self {
        case .detail(let id): "detail-\(id)"
        case .confirm(let plans): "confirm-" + plans.map(\.id.uuidString).joined(separator: ",")
        case .result(let s): "result-\(s.id)"
        case .fullDiskAccess: "fda"
        case .license: "license"
        case .help: "help"
        case .aiConsent: "ai-consent"
        // The code is part of it: a link in the credits email opens a fresh window with its code filled in, also over
        // the "out of credits" one.
        case .aiCredits(.redeem(let code)): "ai-credits-redeem-\(code ?? "")"
        case .aiCredits(.outOfCredits): "ai-credits"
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
    var sheet: ActiveSheet? = nil {
        didSet {
            if case .detail(let id)? = oldValue, sheet == nil { freeAnswersClosed(id) }
        }
    }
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
        /// Looking for big folders Kipple doesn't recognize (on this Mac, nothing sent yet).
        case finding(ScanProgress.Snapshot)
        /// The descriptions went to the license server; waiting for the answers.
        case asking
        case failed(String)
        case done
    }

    /// The level of the analysis that's waiting for its answers (how long that takes depends on it).
    private(set) var aiAskingLevel: AILevel = .quick

    /// Off until the user turns it on (the consent sheet, or Settings › AI analysis).
    var aiEnabled: Bool {
        didSet {
            guard !isPreview else { return }
            UserDefaults.standard.set(aiEnabled, forKey: DefaultsKey.aiEnabled)
        }
    }
    /// The last credit balance the server gave (kept between launches, so the button can show it right away).
    private(set) var aiCredits: AICredits? = nil
    /// Quick and Deep, with what each one typically costs: the server's numbers once it has answered.
    private(set) var aiLevels: [AILevelInfo] = AILevelInfo.defaults
    /// The level the AI analysis button uses: Quick until the user picks Deep.
    var aiLevel: AILevel {
        didSet {
            guard !isPreview else { return }
            UserDefaults.standard.set(aiLevel.rawValue, forKey: DefaultsKey.aiLevel)
        }
    }
    /// With a key saved: analyses go from this Mac straight to Anthropic on the user's own account, and use no
    /// credits. Pro is still needed.
    var aiUseOwnKey: Bool {
        didSet {
            guard !isPreview else { return }
            UserDefaults.standard.set(aiUseOwnKey, forKey: DefaultsKey.aiUseOwnKey)
        }
    }
    /// The saved key's last characters ("…a1b2"), or nil when no key is saved. The key itself stays in the Keychain.
    private(set) var aiOwnKeyHint: String? = nil
    var aiOwnKeyStatus: OwnKeyStatus = .unknown
    /// What the last analysis cost (this session), for the line under AI analysis's section.
    private(set) var aiLastRun: AIRunCost? = nil
    /// Without Pro: this Mac has had its one free analysis. The server counts it too, and has the last word.
    private(set) var aiFreeUsed: Bool {
        didSet {
            guard !isPreview else { return }
            UserDefaults.standard.set(aiFreeUsed, forKey: DefaultsKey.aiFreeUsed)
        }
    }
    /// Free said yes to what the free analysis sends. Kept between launches, because macOS can restart Kipple between
    /// that yes and the first scan (Quit & Reopen, after Full Disk Access). With Pro more is sent (the license key, the
    /// daily look at the credits), so Pro is asked on its own.
    private(set) var aiFreeAgreed: Bool {
        didSet {
            guard !isPreview else { return }
            UserDefaults.standard.set(aiFreeAgreed, forKey: DefaultsKey.aiFreeAgreed)
        }
    }
    /// Pro: after every scan AI explains what's new. Off until the user says yes to it, here or in the consent sheet.
    var aiWithScan: Bool {
        didSet {
            guard !isPreview else { return }
            UserDefaults.standard.set(aiWithScan, forKey: DefaultsKey.aiWithScan)
        }
    }
    /// "May AI look too?" was answered with no: once without Pro, and once with it (that's a different question).
    private var aiAskClosedFree: Bool {
        didSet {
            guard !isPreview else { return }
            UserDefaults.standard.set(aiAskClosedFree, forKey: DefaultsKey.aiAskClosedFree)
        }
    }
    private var aiAskClosedPro: Bool {
        didSet {
            guard !isPreview else { return }
            UserDefaults.standard.set(aiAskClosedPro, forKey: DefaultsKey.aiAskClosedPro)
        }
    }
    /// How the analysis that's running (or ran last) was started.
    enum AIRunKind: Equatable {
        /// With the button: the answers open as soon as they're in.
        case pressed
        /// With the scan, the first time after the yes: it shows what it's doing, and the answers wait behind a button.
        case firstLook
        /// With a later scan (Pro): only what's new is asked about, and only an answer is worth a line.
        case followUp
    }
    private(set) var aiRunKind: AIRunKind = .pressed
    /// How many folders AI is being asked about right now.
    private(set) var aiAskingCount = 0
    /// The yes was given since the last scan: the next one shows what AI does, even when there are earlier answers.
    @ObservationIgnored private var aiYesIsFresh = false
    /// Waits for the folder search of a later scan, then asks about what's new.
    @ObservationIgnored private var aiFollowUpTask: Task<Void, Never>?
    /// A scan was wanted while AI was still answering (Full Disk Access came on, say): it runs right after.
    @ObservationIgnored private var scanAfterAI = false
    /// The free analysis's answers are open for the first time: closing them opens the buy window, once.
    @ObservationIgnored private var aiFreeJustAnswered = false
    var aiPhase: AIPhase = .idle
    /// A friendly word after an analysis that didn't need the server ("everything big is already explained").
    var aiNote: String? = nil {
        didSet { aiNoteOpens = nil }
    }
    /// The answers the note's button opens (after an analysis that came with a scan).
    private(set) var aiNoteOpens: String? = nil
    /// The last analysis's results and the culprits the path guard gets for them.
    private(set) var aiFindings: AIFindingsResult? = nil
    /// Per analysed folder (by path): which candidate it came from and what the AI said, for the detail sheet.
    private(set) var aiItemInfo: [String: AIItemInfo] = [:] {
        didSet { deriveUnknown() }
    }
    /// When the findings on screen were analysed.
    private(set) var aiAnalyzedAt: Date? = nil
    /// After a scan: Kipple is looking inside the folders of the last analysis again, before its answers join the list.
    private(set) var aiIsRestoring = false
    @ObservationIgnored private var aiRestoreTask: Task<Void, Never>?

    // MARK: Folders Kipple doesn't recognize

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
    /// The user's own Anthropic key, in its own Keychain item.
    @ObservationIgnored var ownKeyStore = OwnAPIKeyStore()
    /// Makes the analyzer that talks to Anthropic with the user's own key. Flow tests put a fake here.
    @ObservationIgnored var makeOwnKeyAnalyzer: @MainActor (String) -> any AIAnalyzing = { OwnKeyAnalyzer(apiKey: $0) }
    /// Flow tests only (debug builds): an own key that isn't in the Keychain. Nothing else ever sets it.
    @ObservationIgnored var aiOwnKeyOverride: String? = nil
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
        aiCredits = defaults.data(forKey: DefaultsKey.aiCredits).flatMap { try? JSONDecoder().decode(AICredits.self, from: $0) }
        if let levels = defaults.data(forKey: DefaultsKey.aiLevels).flatMap({ try? JSONDecoder().decode([AILevelInfo].self, from: $0) }),
           !levels.isEmpty {
            aiLevels = levels
        }
        aiLevel = defaults.string(forKey: DefaultsKey.aiLevel).flatMap(AILevel.init(rawValue:)) ?? .quick
        aiUseOwnKey = defaults.bool(forKey: DefaultsKey.aiUseOwnKey)
        aiFreeUsed = defaults.bool(forKey: DefaultsKey.aiFreeUsed)
        aiFreeAgreed = defaults.bool(forKey: DefaultsKey.aiFreeAgreed)
        aiWithScan = defaults.bool(forKey: DefaultsKey.aiWithScan)
        aiAskClosedFree = defaults.bool(forKey: DefaultsKey.aiAskClosedFree)
        aiAskClosedPro = defaults.bool(forKey: DefaultsKey.aiAskClosedPro)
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
        jar.nameFor = { identity.identity(for: $0)?.name }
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
    /// What's already in the Trash is the fastest room there is: after a clean (or before), the red banner says so first.
    var trashComesFirst: Bool { jar.trashBytes >= 1_000_000_000 && emptyTrashPlan != nil }

    // Derived from the report once per change (views read these many times per frame).
    private(set) var foundResults: [CulpritResult] = []
    private(set) var fixableResults: [CulpritResult] = []
    private(set) var guideResults: [CulpritResult] = []
    private(set) var hiddenByFullDiskAccess: [CulpritResult] = []
    private(set) var safeResults: [CulpritResult] = []
    private(set) var reviewResults: [CulpritResult] = []
    /// What AI analysis found ("Found by AI analysis", then "AI analysis: keep"). Also in the lists above, by risk. On
    /// the Storage screen each folder shows once, on its row in "Kipple doesn't recognize these" (`unknownRows`).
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

    /// The rows of "Kipple doesn't recognize these": the last search's folders, without what was cleaned since,
    /// each with what AI analysis said about it (and where its answer sits in the list). A folder AI answered for that
    /// the last search didn't list (it shrank below the list's size, or the search is still running) gets a row too, so
    /// this one list always has every answer.
    private func deriveUnknown() {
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
                // A group can be in both lists: the one with something to choose comes first.
                if let id = holder[path], culpritID == nil || id == AIFindings.reviewCulpritID { culpritID = id }
            }
            guard !members.isEmpty else { continue }
            rows.append(UnknownFolderRow(candidate: candidate, members: members, bytes: max(0, candidate.bytes - gone),
                                         ai: info, aiCulpritID: culpritID, privateApp: PrivatePlaces.name(for: candidate.url),
                                         isLeftOut: aiLeftOut.covers(candidate)))
        }
        let others = answeredRows(besides: rows)
        if !others.isEmpty { rows = (rows + others).sorted { $0.bytes > $1.bytes } }
        if rows != unknownRows { unknownRows = rows }
    }

    /// Rows for AI's answers about folders none of these rows holds: one per folder or look-alike group it was asked about.
    private func answeredRows(besides rows: [UnknownFolderRow]) -> [UnknownFolderRow] {
        guard !aiResults.isEmpty else { return [] }
        let listed = Set(rows.flatMap { $0.members.map { Self.normalizedPath($0) } })
        var order: [String] = []
        var gathered: [String: [(item: ScanItem, url: URL, culpritID: String)]] = [:]
        var alreadyListed: Set<String> = []
        for result in aiResults {
            for item in result.items {
                guard let url = item.url else { continue }
                let path = Self.normalizedPath(url)
                let key = aiItemInfo[path]?.candidateID ?? path
                // Part of a group that has its row: that row opens the answer for all of it.
                if listed.contains(path) { alreadyListed.insert(key) }
                if gathered[key] == nil { order.append(key) }
                gathered[key, default: []].append((item, url, result.id))
            }
        }
        return order.compactMap { key in
            guard !alreadyListed.contains(key), let found = gathered[key], let first = found.first else { return nil }
            let info = aiItemInfo[Self.normalizedPath(first.url)]
            let isGroup = info?.pattern != nil
            let candidate = SpaceCandidate(id: "ai:" + key, kind: isGroup ? .group : .folder,
                                           url: isGroup ? first.url.deletingLastPathComponent() : first.url,
                                           members: found.map { $0.url }, pattern: info?.pattern,
                                           bytes: found.reduce(Int64(0)) { $0 + $1.item.bytes },
                                           newestModification: found.compactMap { $0.item.modified }.max(),
                                           memberBytes: found.map { $0.item.bytes })
            let choosable = found.contains { $0.culpritID == AIFindings.reviewCulpritID }
            return UnknownFolderRow(candidate: candidate, members: candidate.members, bytes: candidate.bytes, ai: info,
                                    aiCulpritID: choosable ? AIFindings.reviewCulpritID : first.culpritID,
                                    isLeftOut: aiLeftOut.covers(candidate))
        }
    }

    // MARK: Folders left out of AI analysis

    /// Kept on this Mac only. Previews (screenshots, flow tests) never write it.
    private(set) var aiLeftOut: AILeftOut = AppModel.savedLeftOut() {
        didSet {
            guard aiLeftOut != oldValue else { return }
            if !isPreview { UserDefaults.standard.set(try? JSONEncoder().encode(aiLeftOut), forKey: DefaultsKey.aiLeftOut) }
            deriveUnknown()
        }
    }

    private static func savedLeftOut() -> AILeftOut {
        UserDefaults.standard.data(forKey: DefaultsKey.aiLeftOut)
            .flatMap { try? JSONDecoder().decode(AILeftOut.self, from: $0) } ?? AILeftOut()
    }

    /// A row's menu. An answer AI already gave stays until the next analysis; what leaves this Mac from now on doesn't
    /// include this folder.
    func leaveOutOfAI(_ row: UnknownFolderRow) { aiLeftOut.add(row.candidate) }
    func includeInAI(_ row: UnknownFolderRow) { aiLeftOut.remove(row.candidate) }
    /// Settings › AI analysis.
    func includeAllInAI() { aiLeftOut.removeAll() }

    /// The short privacy line under a scan. With AI analysis on (or the free one used), folder descriptions do go out
    /// (never files), so "nothing" would be wrong.
    var privacyLine: String {
        AIServices.isOffered && (aiEnabled || aiFreeUsed || aiFreeAgreed) ? "Your files stay on your Mac." : "Nothing leaves your Mac."
    }

    /// Rows nothing explains yet: no AI answer in the list for them.
    var unexplainedUnknownRows: [UnknownFolderRow] { unknownRows.filter { $0.aiCulpritID == nil } }

    // MARK: How much Kipple can explain

    /// What Kipple can name: what it found (its list, and AI analysis's answers), apps and your files, macOS, and the
    /// folders in the rest of the Mac.
    nonisolated static func explainedBytes(of report: ScanReport) -> Int64 { report.explainedBytes }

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

    /// What a click on a "Private folders" pebble says. When Kipple found big
    /// folders it doesn't recognize, it says they're listed below instead of calling everything small.
    var privateMessage: String {
        guard let report else { return "Folders macOS keeps private until you allow Full Disk Access." }
        guard !unexplainedUnknownRows.isEmpty else { return report.privateMessage }
        if report.fullDiskAccess {
            return "App data across your Library, developer tools, shared system files, and big folders that aren't on Kipple's list. The biggest of these are listed below, under \"Kipple doesn't recognize these\"."
        }
        return report.privateMessage + " Some of it is big folders Kipple can see but doesn't recognize. The biggest are listed below."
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

    /// `withAI`: "Start with AI" is the yes to what the welcome screen says AI gets; "Start without AI" is a no.
    func finishWelcome(withAI: Bool = false) {
        if AIServices.isOffered {
            if withAI { agreeToAI() } else { closeAIQuestion() }
        }
        hasSeenWelcome = true
        refreshFullDiskAccess()
        // Without Full Disk Access the access step comes first (RootView shows it); the scan starts from there.
        if !needsAccessStep { startScan() }
    }

    /// Set by "Continue without it" on the access step. The first time it's for this launch only: next time Kipple
    /// asks again, because without access most of the disk stays a gray "private" stone. The second time is a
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
        // Not while AI analysis is on its way: its answers belong to this scan's list (it may start a scan itself).
        guard !aiIsRunning || aiStartedScan else {
            scanAfterAI = true
            return
        }
        scanTask?.cancel()
        aiFollowUpTask?.cancel()
        aiFollowUpTask = nil
        aiNote = nil
        // The folder search belongs to the last scan: this one starts a fresh search when it's done.
        unknownTask?.cancel()
        unknownTask = nil
        if unknownPhase == .looking { unknownPhase = .idle }
        aiRestoreTask?.cancel()
        aiIsRestoring = false
        refreshFullDiskAccess()
        phase = .scanning
        progress = .init()
        jar.beginScan()
        lastClean = nil
        cleanNote = nil
        let tracker = ScanProgress()
        let scanner = DiskScanner(catalog: catalog, environment: ScanEnvironment(fullDiskAccess: fullDiskAccess, measureRest: true))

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
                let report = self.withoutHidden(try await scanner.scan(progress: tracker))
                self.report = report
                self.disk = report.disk ?? DiskInfo.current()
                self.phase = .finished
                self.jar.load(report: report, disk: self.disk, animated: true)
                let free = self.disk.map { "\($0.availableBytes.byteString) free" } ?? "Done"
                let safe = self.safeFoundBytes
                AccessibilityNotification.Announcement("Done looking. \(free)" + (safe > 0 ? "; \(safe.byteString) is safe to clean." : ".")).post()
                // Looked while the person did something else: one bounce in the Dock says the jar is ready.
                if !NSApp.isActive { NSApp.requestUserAttention(.informationalRequest) }
                self.lookFurther(after: report)
            } catch is CancellationError {
                self.phase = self.report == nil ? .idle : .finished
                self.jar.endScan()
                // This scan had stopped the quiet search of the last one: finish that, for the list still on screen.
                if let last = self.report, self.unknownPhase != .done, !self.aiIsRunning { self.findUnknownFolders(for: last) }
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

    /// Right after a scan: the big folders nothing on Kipple's list explains, what AI said about them before, and, with
    /// the user's yes, AI's answers about the ones it hasn't explained yet.
    /// `home` and `minimumBytes` are for flow tests (a throwaway home with small folders).
    func lookFurther(after report: ScanReport, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                     minimumBytes: Int64 = UnknownSpaceFinder.defaultMinimumBytes) {
        let earlier = savedAIRecord()
        let asks = aiComesAfterScan && !aiIsRunning
        // With Pro there may be answers already: then only what's new is asked about, without any fuss.
        let firstLook = asks && (aiYesIsFresh || !isPro || earlier == nil)
        findUnknownFolders(for: report, home: home, minimumBytes: minimumBytes, hurry: firstLook)
        bringBackAIFindings()
        guard asks else { return }
        aiYesIsFresh = false
        if firstLook {
            startAIAnalysis(level: .quick, free: !isPro, kind: .firstLook, minimumBytes: minimumBytes)
            return
        }
        aiFollowUpTask = Task { [weak self] in
            await self?.waitForUnknownFolders()
            // Not while files are moving: the clean finishes its own changes to the list first.
            while let self, self.isFixing, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(300)) }
            guard let self, !Task.isCancelled, self.aiComesAfterScan, self.canStartAIAnalysis, self.unknownPhase == .done,
                  let earlier, !self.newForAI(since: earlier, minimumBytes: minimumBytes).isEmpty else { return }
            self.startAIAnalysis(level: .quick, free: false, kind: .followUp, minimumBytes: minimumBytes)
        }
    }

    /// Waits for what comes after a later scan, up to the question to AI (flow tests).
    func waitForAIFollowUp() async {
        await aiFollowUpTask?.value
    }

    /// The folders on the list AI may be asked about and hasn't been yet.
    private func newForAI(since earlier: AIAnalysisRecord, minimumBytes: Int64) -> [SpaceCandidate] {
        earlier.newFolders(in: unknownFolders.filter { PrivatePlaces.name(for: $0.url) == nil && !aiLeftOut.covers($0) },
                           minimumBytes: minimumBytes)
    }

    /// The last analysis, if its answers still count.
    private func savedAIRecord() -> AIAnalysisRecord? {
        aiStore.load().flatMap { Date().timeIntervalSince($0.analyzedAt) <= Self.aiRecordLifetime ? $0 : nil }
    }

    // MARK: Folders Kipple doesn't recognize

    /// After every finished scan: the big folders nothing on Kipple's list explains, looked for quietly in the
    /// background (low priority, read-only, on this Mac). A new scan cancels it; it never holds up the jar or Clean
    /// up. Free: Kipple lists them, and only AI analysis (Pro) says what they are.
    /// `home` and `minimumBytes` are for flow tests (a throwaway home with small folders).
    /// `hurry`: AI is waiting for the list, and the user for AI.
    func findUnknownFolders(for report: ScanReport, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                            minimumBytes: Int64 = UnknownSpaceFinder.defaultMinimumBytes, hurry: Bool = false) {
        unknownTask?.cancel()
        unknownPhase = .looking
        let finder = UnknownSpaceFinder(home: home, catalog: catalog, report: withoutAI(report),
                                        fullDiskAccess: fullDiskAccess, minimumBytes: minimumBytes)
        let reportDate = report.finishedAt
        // Background priority for the whole task: awaiting it never lifts it above the rest of the Mac.
        unknownTask = Task(priority: hurry ? .userInitiated : .background) { [weak self] in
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
        if now != fullDiskAccess {
            fullDiskAccess = now
            if now { tidy.accessChanged() }
        }
    }

    private func appBecameActive() {
        // Kipple can stay open for weeks (the menu bar watcher): look at the license again about once a day.
        if let checked = licenseCheckedAt, Date().timeIntervalSince(checked) > 86_400 {
            Task { await loadLicense() }
        } else {
            Task { await refreshAICredits() }   // at most once a day, and only for Pro with AI analysis on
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
        // If macOS drops this link too one day, System Settings still opens, and the text says where to go.
        if !NSWorkspace.shared.open(FullDiskAccess.settingsURL) {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
        }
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
    private(set) var pendingKey: String?

    /// kipple://activate?key=… fills in the license key; kipple://redeem?code=… (from a credits pack's email) fills in
    /// the credits code. Nothing is redeemed until the user presses Redeem.
    func handle(url: URL) {
        guard url.scheme == "kipple" else { return }
        func value(_ name: String) -> String? {
            let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == name })?.value
            let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? nil : trimmed
        }
        switch url.host {
        case "activate":
            guard let key = value("key") else { return }
            pendingKey = key
            sheet = .license
        case "redeem":
            guard AIServices.isOffered, let code = value("code") else { return }
            sidebarSelection = .storage
            // Credits belong to a Pro license: without one, say so first, and carry on to the code once Pro is on.
            guard isPro else {
                needPro(Self.aiRedeemProReason) { [weak self] in self?.sheet = .aiCredits(.redeem(code: code)) }
                return
            }
            sheet = .aiCredits(.redeem(code: code))
        default:
            return
        }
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
        hiddenCulprits.isEmpty ? report : report.leavingOut(hiddenCulprits)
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
            // What AI found has no name of its own to clean: say how much was picked instead.
            let ai = Self.isAI(result.culprit)
            let picked = items.reduce(Int64(0)) { $0 + $1.bytes }
            needPro(ai ? "Moving \(picked.byteString) to the Trash is part of Kipple Pro." : "Cleaning \(result.culprit.name) is part of Kipple Pro.",
                    pitch: ai ? .ai(result.totalBytes) : nil) { [weak self] in self?.requestFix(result, items: items) }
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

    /// The folders the detail sheet of AI analysis opens at (the row that was clicked). Read once.
    @ObservationIgnored private var detailFocus: Set<String>?

    /// Opens what AI said, at these folders.
    func openAIAnswer(_ culpritID: String, at folders: [URL]) {
        detailFocus = Set(folders.map(Self.normalizedPath))
        sheet = .detail(culpritID)
    }

    func takeDetailFocus() -> Set<String>? {
        defer { detailFocus = nil }
        return detailFocus
    }

    /// Everything safe the scan found, as the jar's legend counts it (the Trash is the bin, not a pebble).
    var safeFoundBytes: Int64 {
        safeResults.filter { $0.sizeIsKnown && $0.culprit.id != PebbleBuilder.trashCulpritID }
            .reduce(0) { $0 + $1.totalBytes }
    }

    /// The bin's Empty Trash button.
    /// What the person just tried that needs Pro, said at the top of the license sheet.
    var proReason: String? = nil
    /// The number the license sheet opens with (nil: the usual heading).
    private(set) var proPitch: ProPitch? = nil
    /// …and that action, carried on once Pro is on (no hunting for the button again).
    @ObservationIgnored private var afterPro: (@MainActor () -> Void)?

    /// Free tried something Pro does: open the license sheet saying what, and resume it after activation.
    func needPro(_ reason: String?, pitch: ProPitch? = nil, then action: @escaping @MainActor () -> Void) {
        aiFreeJustAnswered = false   // the buy window is open now: it doesn't open again by itself
        proReason = reason
        proPitch = pitch
        afterPro = action
        sheet = .license
    }

    /// The free analysis's answers were just closed: the moment to say what Pro does with them. Once, and only when
    /// there is something to free up.
    private func freeAnswersClosed(_ id: String) {
        guard aiFreeJustAnswered, id == AIFindings.reviewCulpritID || id == AIFindings.keepCulpritID else { return }
        aiFreeJustAnswered = false
        guard !isPro else { return }
        let pitch: ProPitch
        if let found = result(id: AIFindings.reviewCulpritID)?.totalBytes, found > 0 {
            pitch = .ai(found)
        } else if safeCleanBytes > 0 {
            pitch = .cleanUp(safeCleanBytes)
        } else {
            return
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(450))   // let the answers finish closing first
            guard let self, self.sheet == nil, !self.isPro, !self.aiIsRunning, self.phase != .scanning else { return }
            self.needPro(nil, pitch: pitch) { [weak self] in
                guard let self else { return }
                // Back to where they were, now with the way to act on it.
                if case .ai = pitch, self.result(id: AIFindings.reviewCulpritID) != nil {
                    self.sheet = .detail(AIFindings.reviewCulpritID)
                } else {
                    self.cleanAllSafe()
                }
            }
        }
    }

    /// Pro was just turned on, with nothing waiting to be carried on, and there are folders AI can explain: how many.
    var foldersToAskAfterActivation: Int {
        guard AIServices.isOffered, afterPro == nil, canStartAIAnalysis else { return 0 }
        return unknownRows.filter { $0.canAskAI && $0.aiCulpritID == nil }.count
    }

    /// Asks AI once the license sheet has closed.
    func askAIAfterLicenseSheet() {
        afterPro = { [weak self] in self?.runAIAnalysis() }
    }

    /// The license sheet closed: with Pro on, do what was blocked; either way, forget it.
    func licenseSheetClosed() {
        let action = afterPro
        afterPro = nil
        proReason = nil
        proPitch = nil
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
        guard canClean else { return } // a double click must not run the same plan twice, and never during a scan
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

    /// After Empty Trash: what couldn't be removed, with its size. Nil when it all went.
    private static func stayedInTrash(_ report: FixReport) -> ScanItem? {
        report.failed.first { $0.item.id == Fixer.stayedInTrashID }?.item
    }

    private func apply(_ allReports: [FixReport]) {
        // Docker's disk is still there after its cleanup, only smaller: it stays in the list and in the jar, and the
        // next scan measures it again.
        let reports = allReports.filter { !$0.keepsItems }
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
        if let emptied = reports.first(where: { $0.culprit.id == PebbleBuilder.trashCulpritID && !$0.succeeded.isEmpty }) {
            jar.enqueueTrashEmptied(left: Self.stayedInTrash(emptied)?.bytes ?? 0)
            lastClean = nil
        }
        // Folders cleaned through AI analysis leave "Kipple doesn't recognize these" too (Put Back returns them).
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
                let stayed = Self.stayedInTrash(fix)
                report.results[i].items = stayed.map { [$0] } ?? []
                report.results[i].status = stayed == nil ? .empty : .found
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
        if licenseState.isPro && aiEnabled { Task { await self.refreshAICredits() } }
        if !isPreview { loadOwnKeyHint() }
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
        ownKeyStore.save(nil)   // the user's own Anthropic key goes too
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

    /// What the license sheet says when Free presses AI analysis again (the first one is free).
    static let aiProReason = "Your free AI analysis is used. Kipple Pro includes 300 AI credits for more."
    /// …and when a kipple://redeem link arrives without Pro.
    static let aiRedeemProReason = "AI credits are part of Kipple Pro. Your code waits until Pro is on."
    static let aiNothingToAnalyze = "Everything big on this Mac is already explained."
    /// The same without Full Disk Access: most of the disk may be in folders Kipple can't open.
    static let aiNothingWithoutAccess = "Everything big that Kipple can see is already explained. It can't look into Desktop, Documents and app data until you allow Full Disk Access."
    /// Only wallets, password managers, mail and messengers are left.
    static let aiOnlyPrivate = "The big folders left belong to apps Kipple keeps private, so nothing was sent to AI."
    /// The same, and the user left some out.
    static let aiOnlyPrivateOrLeftOut = "The big folders left are private or left out by you, so nothing was sent to AI."
    /// What that cost: nothing. Said after every analysis that didn't happen.
    static let aiNotCharged = "Nothing was charged."
    static let aiFreeKept = "Your free analysis is still there."
    /// The server remembers this Mac from before (Kipple was installed again).
    static let aiFreeWasUsed = "This Mac has already had its free AI analysis. More are part of Kipple Pro."
    static let aiNoCreditsForScan = "There aren't enough AI credits left, so AI didn't look at what's new. Press AI analysis for the ways to carry on."
    static let aiNotSaved = "Kipple couldn't save these answers, maybe because the disk is full. They stay until you scan again or quit."
    static let aiOwnKeyMissing = "Kipple couldn't find your Anthropic API key in the Keychain. Add it again in Settings › AI analysis, or switch to credits there. Nothing was sent."
    /// Where the owner explains how to get an Anthropic API key. Placeholder until that page is written.
    static let ownKeyHelpURL = URL(string: "https://kippleclean.app/help/own-key")!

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

    /// Without Pro, this Mac can still have its one free analysis.
    var aiFreeAvailable: Bool { AIServices.isOffered && !isPro && !aiFreeUsed }

    /// The AI analysis button can be pressed (Free and "not on yet" can: they lead to the consent sheet, or to Pro;
    /// out of credits can: it leads to the credits sheet).
    var canStartAIAnalysis: Bool { !aiIsRunning && phase != .scanning && !isFixing }

    /// Quick or Deep, with the server's numbers (or the built-in ones until it has answered).
    func aiLevelInfo(_ level: AILevel) -> AILevelInfo {
        if let info = aiLevels.first(where: { $0.id == level }) { return info }
        if let info = AILevelInfo.defaults.first(where: { $0.id == level }) { return info }
        return level == .quick
            ? AILevelInfo(id: .quick, label: "Quick", model: "", estimate: 1, reserve: 3)
            : AILevelInfo(id: .deep, label: "Deep", model: "", estimate: 13, reserve: 40)
    }

    /// Analyses go to Anthropic with the user's own key: it's switched on and a key is saved.
    var aiOwnKeyActive: Bool { aiUseOwnKey && (aiOwnKeyHint != nil || aiOwnKeyOverride != nil) }

    /// Credits are known and none are left (own key aside): the button leads to the credits sheet.
    var aiOutOfCredits: Bool { isPro && aiEnabled && !aiOwnKeyActive && aiCredits?.remaining == 0 }

    /// Beside the level under the button: the balance, or "Own API key". Nil when there's nothing to say.
    var aiCaption: String? {
        guard isPro, aiEnabled else { return nil }
        if aiOwnKeyActive { return "Own API key" }
        return aiCredits.map { CreditsText.count($0.remaining) }
    }

    /// Settings: "287 of 600 credits left · 300 included, 300 bought".
    var aiCreditsLine: String? {
        guard let c = aiCredits else { return nil }
        let total = c.included + c.purchased
        let parts = c.purchased > 0 ? " · \(c.included.formatted()) included, \(c.purchased.formatted()) bought" : ""
        return "\(c.remaining.formatted()) of \(CreditsText.count(total)) left" + parts
    }

    #if DEBUG
    /// Screenshots only: draws the credits screens as they look once the checkout link is set.
    @ObservationIgnored var previewCreditsPurchaseURL: URL?
    #endif

    /// The checkout for a credits pack (in the app only, never on the website). Nil until the owner sets it up.
    var creditsPurchaseURL: URL? {
        #if DEBUG
        if let previewCreditsPurchaseURL { return previewCreditsPurchaseURL }
        #endif
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "KippleCreditsPurchaseURL") as? String,
              !raw.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return URL(string: raw)
    }

    /// The Storage screen's AI analysis button. Free → its one free analysis, then Pro (and carries on after); not on
    /// yet → the consent sheet; out of credits → the credits sheet; then: a scan if there's none, the folders Kipple
    /// doesn't recognize, the AI's answers, merged into the list. `level`: Quick or Deep, the chosen one when nil.
    func runAIAnalysis(level: AILevel? = nil) {
        guard AIServices.isOffered, !aiIsRunning, phase != .scanning, !isFixing else { return }
        let level = level ?? aiLevel
        guard isPro else {
            guard aiFreeAvailable else {
                needPro(Self.aiProReason) { [weak self] in self?.runAIAnalysis(level: level) }
                return
            }
            // Nothing leaves the Mac before a yes, free or not.
            guard aiFreeAgreed else {
                sheet = .aiConsent(analyzeAfter: true)
                return
            }
            startAIAnalysis(level: .quick, free: true)
            return
        }
        guard aiEnabled else {
            sheet = .aiConsent(analyzeAfter: true)
            return
        }
        // None left at all: no point asking the server. Anything above zero, the server decides (it knows best).
        if aiOutOfCredits {
            aiPhase = .idle
            sheet = .aiCredits(.outOfCredits(level))
            return
        }
        startAIAnalysis(level: level, free: false)
    }

    // MARK: AI as part of the scan

    /// After this scan AI explains the big folders: the user said yes, and there's an analysis to spend on it.
    var aiComesAfterScan: Bool {
        guard AIServices.isOffered else { return false }
        guard isPro else { return aiFreeAvailable && aiFreeAgreed }
        guard aiEnabled, aiWithScan else { return false }
        if aiOwnKeyActive { return true }
        // Too few left for even the small level: the server would say no at every scan.
        return aiCredits.map { $0.remaining >= aiLevelInfo(.quick).reserve } ?? true
    }

    /// The question under the jar, until it's answered: may AI look too? Not when there's nothing left to explain.
    var asksAboutAI: Bool {
        guard AIServices.isOffered, !aiIsRunning else { return false }
        if phase != .scanning {
            guard report != nil else { return false }
            if unknownPhase == .done && !unexplainedUnknownRows.contains(where: \.canAskAI) { return false }
        }
        return isPro ? !aiWithScan && !aiAskClosedPro && !aiOutOfCredits
            : aiFreeAvailable && !aiFreeAgreed && !aiAskClosedFree
    }

    /// Yes: to everything the screen it was said on lists as sent.
    private func agreeToAI() {
        if isPro {
            aiEnabled = true
            aiWithScan = true
            Task { await refreshAICredits(force: true) }
        } else {
            aiFreeAgreed = true
        }
        aiYesIsFresh = true
    }

    /// The card's yes. While Kipple is still looking, AI waits for the scan to finish.
    func useAIWithScan() {
        agreeToAI()
        guard phase != .scanning, canStartAIAnalysis, report != nil else { return }
        aiYesIsFresh = false
        startAIAnalysis(level: .quick, free: !isPro, kind: .firstLook)
    }

    /// The card's no. The AI analysis button stays where it is.
    func closeAIQuestion() {
        if isPro { aiAskClosedPro = true } else { aiAskClosedFree = true }
    }

    /// Settings, before the free analysis ran: not with the next scan after all.
    func takeBackFreeAI() {
        aiFreeAgreed = false
        aiAskClosedFree = true
    }

    /// The button of the note after such an analysis.
    func openAIAnswers() {
        guard let id = aiNoteOpens, result(id: id) != nil else { return }
        aiNote = nil
        sheet = .detail(id)
    }

    private func startAIAnalysis(level: AILevel, free: Bool, kind: AIRunKind = .pressed,
                                 minimumBytes: Int64 = UnknownSpaceFinder.defaultMinimumBytes) {
        aiFollowUpTask?.cancel()
        aiNote = nil
        aiRun += 1
        let run = aiRun
        aiRunKind = kind
        aiPhase = .finding(.init())
        aiTask = Task { [weak self] in
            await self?.performAIAnalysis(level: level, free: free, run: run, kind: kind, minimumBytes: minimumBytes)
            self?.scanIfWaiting(run)
        }
    }

    /// The scan that had to wait for AI's answers.
    private func scanIfWaiting(_ run: Int) {
        guard run == aiRun, scanAfterAI, !aiIsRunning else { return }
        scanAfterAI = false
        startScan()
    }

    func cancelAIAnalysis() {
        aiTask?.cancel()
        aiTask = nil
        if aiStartedScan && phase == .scanning { cancelScan() }
        aiStartedScan = false
        // Cancelled is a no for the scans to come too, until the AI analysis button asks again.
        if aiIsRunning && aiRunKind == .firstLook && !isPro { takeBackFreeAI() }
        aiPhase = .idle
        scanIfWaiting(aiRun)
    }

    /// The consent sheet's yes: on, and (from the Storage button) the analysis that was asked for.
    func acceptAIConsent(analyze: Bool) {
        sheet = nil
        // The sheet was opened from the welcome screen, to read what's sent: its yes is that screen's yes.
        if !hasSeenWelcome {
            finishWelcome(withAI: true)
            return
        }
        agreeToAI()
        // While Kipple is still looking: right after that.
        guard analyze, phase != .scanning else { return }
        aiYesIsFresh = false
        // Let the sheet finish closing first: the results open the detail sheet.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            self?.runAIAnalysis()
        }
    }

    /// After the credits sheet: more credits, or the user's own key, and the analysis that was asked for.
    func runAIAnalysisAfterSheet(level: AILevel) {
        sheet = nil
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(450))   // let the sheet finish closing first
            self?.runAIAnalysis(level: level)
        }
    }

    /// The analysis that's running now. A cancelled one may still be finishing its last step when the next one starts:
    /// it must not reset the new one's state.
    @ObservationIgnored private var aiRun = 0
    private func showAI(_ phase: AIPhase, _ run: Int) { if run == aiRun { aiPhase = phase } }

    /// `free`: this Mac's one analysis without Pro (no license key, no credits, always Quick).
    /// `kind`: whether it was asked for with the button, or comes with a scan.
    private func performAIAnalysis(level: AILevel, free: Bool, run: Int, kind: AIRunKind, minimumBytes: Int64) async {
        let kept = free ? Self.aiFreeKept : Self.aiNotCharged
        // What a later scan couldn't ask this time, it asks the next: no need to bother anyone with it.
        func failed(_ message: String) -> AIPhase { kind == .followUp ? .idle : .failed(message) }
        // 1. Something to go on: a scan, when there's none yet.
        if report == nil {
            aiStartedScan = true
            startScan()
            await scanTask?.value
            aiStartedScan = false
            if Task.isCancelled { showAI(.idle, run); return }
        }
        guard let base = report else {
            showAI(.failed("Kipple couldn't finish looking at your Mac, so there was nothing to analyze. \(kept)"), run)
            return
        }

        // 2. The big folders Kipple doesn't recognize (on this Mac, read-only). Earlier AI answers are left out of
        // what counts as explained, so this analysis looks at those folders again and replaces them. When the list
        // on screen was found for this very scan (and nothing was cleaned since), AI is asked about exactly those.
        let listed: [SpaceCandidate]
        // With a scan, that list is being made right now.
        if kind != .pressed, unknownPhase == .looking {
            await waitForUnknownFolders()
            if Task.isCancelled { showAI(.idle, run); return }
        }
        if unknownPhase == .done, unknownReportDate == base.finishedAt, unknownRemoved.isEmpty {
            listed = unknownFolders
        } else {
            unknownTask?.cancel()
            unknownTask = nil
            unknownPhase = .looking
            let tracker = ScanProgress()
            let finder = UnknownSpaceFinder(catalog: catalog, report: withoutAI(base), fullDiskAccess: fullDiskAccess)
            showAI(.finding(tracker.snapshot), run)
            let poller = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    let now = tracker.snapshot
                    if let self, self.aiRun == run, case .finding(let shown) = self.aiPhase, shown != now { self.aiPhase = .finding(now) }
                    try? await Task.sleep(for: .milliseconds(150))
                }
            }
            do {
                listed = try await finder.find(progress: tracker)
                poller.cancel()
            } catch {
                poller.cancel()
                if run == aiRun { unknownPhase = unknownFolders.isEmpty ? .idle : .done }
                if Task.isCancelled || error is CancellationError {
                    showAI(.idle, run)
                    // Cancel stopped the quiet search too: start it again, or the list of these folders would be lost.
                    if run == aiRun, unknownFolders.isEmpty { findUnknownFolders(for: base) }
                    return
                }
                showAI(.failed("Kipple couldn't look through your folders this time. \(kept) Try again in a moment."), run)
                return
            }
            // The list on screen is what AI is asked about.
            setUnknownFolders(listed, reportDate: base.finishedAt)
            unknownPhase = .done
        }
        if Task.isCancelled { showAI(.idle, run); return }
        // Wallets, password managers, mail and messengers: AI never hears about those, not even their names.
        // Neither about the ones the user left out.
        let askable = listed.filter { PrivatePlaces.name(for: $0.url) == nil }
        let leftOut = aiLeftOut
        let allowed = askable.filter { !leftOut.covers($0) }
        // With a scan: only what the last analysis hasn't heard of. Its answers about the rest stay.
        let earlierRecord = kind == .pressed ? nil : savedAIRecord()
        let candidates = earlierRecord?.newFolders(in: allowed, minimumBytes: minimumBytes) ?? allowed
        if candidates.isEmpty && !allowed.isEmpty {
            showAI(.idle, run)
            if kind == .firstLook { aiNote = Self.aiNothingToAnalyze + " " + kept }
            return
        }
        guard !candidates.isEmpty else {
            if kind == .followUp { showAI(.idle, run); return }
            let note = (!askable.isEmpty ? Self.aiOnlyPrivateOrLeftOut : !listed.isEmpty ? Self.aiOnlyPrivate : fullDiskAccess ? Self.aiNothingToAnalyze : Self.aiNothingWithoutAccess) + " " + kept
            showAI(.done, run)
            aiNote = note
            AccessibilityNotification.Announcement(note).post()
            return
        }
        // Their own key is switched on but gone (removed from the Keychain, or it couldn't be read): never quietly
        // use credits instead.
        if !free && aiUseOwnKey && loadOwnKey() == nil {
            loadOwnKeyHint()
            showAI(.failed(Self.aiOwnKeyMissing), run)
            return
        }

        // 3. Short, redacted descriptions (names, sizes, dates; never contents), several folders at a time. Cancel
        // stops them all.
        let digests = await withTaskGroup(of: (Int, FolderDigest).self) { group in
            for (index, candidate) in candidates.enumerated() {
                group.addTask(priority: .userInitiated) { (index, DigestBuilder.digest(for: candidate)) }
            }
            var described: [Int: FolderDigest] = [:]
            for await (index, digest) in group { described[index] = digest }
            return candidates.indices.compactMap { described[$0] }
        }
        if Task.isCancelled { showAI(.idle, run); return }
        // With the user's own key, the descriptions go straight to Anthropic and no credits are used (Pro was
        // checked above, on this Mac, like every Pro feature). Otherwise through the license server, with credits.
        // The free one needs no license: the server knows this Mac by its scrambled ID.
        let ownKey = aiUseOwnKey && !free ? loadOwnKey() : nil
        let rememberedKey: String?
        if free {
            rememberedKey = nil
        } else if let override = aiKeyOverride {
            rememberedKey = override
        } else {
            rememberedKey = await license.rememberedKey()
        }
        if !free && ownKey == nil && rememberedKey == nil {
            showAI(failed(AIAnalysisError.notPro.errorDescription ?? "AI analysis needs Kipple Pro on this Mac."), run)
            return
        }
        let analyzer: any AIAnalyzing
        if let ownKey { analyzer = makeOwnKeyAnalyzer(ownKey) } else { analyzer = aiAnalyzer }

        // 4. The answers. Once they're in, they're kept even if Cancel came in meanwhile: the analysis was paid for.
        aiAskingLevel = level
        aiAskingCount = digests.count
        showAI(.asking, run)
        AccessibilityNotification.Announcement("Asking AI about \(digests.count) folder\(digests.count == 1 ? "" : "s").").post()
        let answer: AIAnalysisOutcome
        do {
            if free {
                guard let freeAnalyzer = analyzer as? any AIFreeAnalyzing else { throw AIAnalysisError.notConfigured }
                answer = try await freeAnalyzer.analyzeFree(machine: MachineID.hashed, digests: digests)
            } else {
                // Anthropic gets neither the license key nor this Mac's ID: those are only for Kipple's server.
                answer = try await analyzer.analyze(key: ownKey == nil ? (rememberedKey ?? "") : "",
                                                    machine: ownKey == nil ? MachineID.hashed : "", level: level, digests: digests)
            }
        } catch let error as AIAnalysisError {
            if free {
                if run == aiRun { aiTask = nil }
                // Used before (Kipple was reinstalled, say): the server remembers this Mac.
                if case .freeUsed = error { aiFreeUsed = true }
                if Task.isCancelled { showAI(.idle, run); return }
                if case .freeUsed = error, kind != .pressed {
                    // Nobody pressed anything: say it, without opening the buy window over the first scan.
                    showAI(.idle, run)
                    aiNote = Self.aiFreeWasUsed
                } else if case .freeUsed = error, sheet == nil {
                    showAI(.idle, run)
                    needPro(Self.aiProReason) { [weak self] in self?.runAIAnalysis(level: level) }
                } else {
                    showAI(.failed(error.freeDescription), run)
                }
                return
            }
            if case .noCredits(let credits) = error {
                // Not enough left for this level: nothing was charged. The sheet offers the ways on.
                setAICredits(credits)
                if run == aiRun { aiTask = nil }
                if Task.isCancelled { showAI(.idle, run); return }
                if kind != .pressed {
                    showAI(.idle, run)
                    aiNote = Self.aiNoCreditsForScan
                } else if sheet == nil {
                    showAI(.idle, run)
                    sheet = .aiCredits(.outOfCredits(level))
                } else {
                    showAI(.failed(error.errorDescription ?? "There aren't enough AI credits left for this. Nothing was charged."), run)
                }
                return
            }
            if case .ownKeyInvalid = error { aiOwnKeyStatus = .failed(Self.ownKeyMessage(error)) }
            if Task.isCancelled { showAI(.idle, run); return }
            let message = error.errorDescription ?? "AI analysis didn't work this time. Nothing was charged."
            // Their own key doesn't work (any more): only they can fix that, so it's said with a later scan too.
            switch error {
            case .ownKeyInvalid, .ownKeyNoBalance: showAI(.failed(message), run)
            default: showAI(failed(message), run)
            }
            return
        } catch {
            if Task.isCancelled || error is CancellationError { showAI(.idle, run); return }
            showAI(failed("AI analysis didn't work this time. \(kept) Try again in a moment."), run)
            return
        }
        if let credits = answer.credits { setAICredits(credits) }
        if free { aiFreeUsed = true }
        aiLastRun = AIRunCost(charged: answer.charged,
                              remaining: ownKey == nil && !free ? (answer.credits?.remaining ?? aiCredits?.remaining) : nil,
                              ownKey: ownKey != nil, free: free)

        // 5. The safety rules (what may become removable), then 6. into the list, the jar and the path guard.
        var verdicts = answer.verdicts.map(\.withoutInstructions)
        // No answer for some this time: what AI said about the very same folders before still counts.
        let answered = Set(verdicts.map(\.id))
        let unanswered = candidates.filter { !answered.contains($0.id) }
        if !unanswered.isEmpty, let earlier = aiStore.load(),
           Date().timeIntervalSince(earlier.analyzedAt) <= Self.aiRecordLifetime {
            verdicts += earlier.answers(for: unanswered)
        }
        let record = earlierRecord?.adding(candidates, verdicts: verdicts)
            ?? AIAnalysisRecord(analyzedAt: Date(), candidates: candidates, verdicts: verdicts)
        // The earlier answers may still be on their way back into the list: these replace them.
        aiRestoreTask?.cancel()
        aiIsRestoring = false
        let findings = await Task.detached(priority: .userInitiated) {
            AIFindings.build(candidates: record.candidates, verdicts: record.verdicts, analyzedAt: record.analyzedAt)
        }.value
        let saved = aiStore.save(record)
        applyAIFindings(findings, record: record)
        guard run == aiRun else { return }   // the next analysis is already on its way: its answers replace these
        showAI(.done, run)
        if run == aiRun { aiTask = nil }

        if kind != .pressed {
            aiFreeJustAnswered = free
            tellAfterScan(about: candidates, verdicts: verdicts, later: kind == .followUp)
            if !saved { aiNote = Self.aiNotSaved }
            return
        }
        let named = findings.results.reduce(0) { $0 + $1.items.count }
        if named == 0 {
            aiNote = "AI analysis looked at \(candidates.count) folder\(candidates.count == 1 ? "" : "s") but couldn't say what they are. Nothing changed."
            return
        }
        if !answer.missing.isEmpty {
            aiNote = "AI had no answer for \(answer.missing.count) of the \(candidates.count) folders, so nothing changed for \(answer.missing.count == 1 ? "it" : "them"). Ask again later to try \(answer.missing.count == 1 ? "it" : "them") once more."
        }
        let removable = result(id: AIFindings.reviewCulpritID)
        AccessibilityNotification.Announcement("AI analysis done."
            + (removable.map { " \($0.totalBytes.byteString) may be yours to remove." } ?? "")).post()
        // Paid for, and gone with the next scan if the disk is too full to keep them: say so.
        if !saved { aiNote = Self.aiNotSaved }
        if sheet == nil {
            aiFreeJustAnswered = free
            if removable != nil {
                sheet = .detail(AIFindings.reviewCulpritID)
            } else if result(id: AIFindings.keepCulpritID) != nil {
                sheet = .detail(AIFindings.keepCulpritID)
            }
        } else if aiNote == nil {
            // Another window is open: the answers wait in the list.
            aiNote = "AI analysis is done. Its answers are in the list below."
        }
    }

    /// After an analysis that came with a scan: what AI found, in a line, with a button to it. No window opens by itself.
    private func tellAfterScan(about folders: [SpaceCandidate], verdicts: [AIVerdict], later: Bool) {
        let explained = Set(verdicts.filter { $0.verdict != .unsure }.map(\.id))
        let named = folders.filter { explained.contains($0.id) }
        guard !named.isEmpty else {
            // A later scan has nothing to report then.
            if !later { aiNote = Self.aiCouldNotSay(folders.count) }
            return
        }
        let members = Set(named.flatMap { $0.members.map(Self.normalizedPath) })
        let removable = (result(id: AIFindings.reviewCulpritID)?.items ?? [])
            .filter { $0.url.map { members.contains(Self.normalizedPath($0)) } ?? false }
            .reduce(Int64(0)) { $0 + $1.bytes }
        let note = Self.aiExplained(named.count, bytes: named.reduce(Int64(0)) { $0 + $1.bytes }, removable: removable, new: later)
        aiNote = note
        aiNoteOpens = removable > 0 ? AIFindings.reviewCulpritID
            : result(id: AIFindings.keepCulpritID) != nil ? AIFindings.keepCulpritID : nil
        AccessibilityNotification.Announcement(note).post()
    }

    /// "AI explained 18 big folders, 96 GB in all. 34.2 GB of it may be yours to remove."
    static func aiExplained(_ count: Int, bytes: Int64, removable: Int64, new: Bool) -> String {
        let folders = "\(count) \(new ? "new" : "big") folder\(count == 1 ? "" : "s")"
        let first = "AI explained \(folders), \(bytes.byteString)\(count == 1 ? "" : " in all")."
        return first + (removable > 0 ? " \(removable.byteString) of it may be yours to remove." : " Nothing in \(count == 1 ? "it" : "them") looks safe to remove.")
    }

    static func aiCouldNotSay(_ count: Int) -> String {
        "AI looked at \(count) big folder\(count == 1 ? "" : "s") but couldn't say what \(count == 1 ? "it is" : "they are"). Nothing changed."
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

    /// The saved analysis joins a fresh scan's results (at launch and after every rescan), in the background: Kipple
    /// first looks inside those folders again, and that never holds up the jar. Folders that are gone or were made
    /// again since are dropped by build. One older than 30 days is forgotten (its file deleted) and shows nothing.
    func bringBackAIFindings() {
        aiRestoreTask?.cancel()
        aiIsRestoring = false
        guard let record = aiStore.load() else { return }
        aiFindings = nil
        guard Date().timeIntervalSince(record.analyzedAt) <= Self.aiRecordLifetime else {
            aiStore.save(nil)
            aiItemInfo = [:]
            aiAnalyzedAt = nil
            return
        }
        // The names show right away; what can go shows once Kipple has looked.
        aiItemInfo = Self.itemInfo(from: record)
        aiAnalyzedAt = record.analyzedAt
        aiIsRestoring = true
        aiRestoreTask = Task { [weak self] in
            let findings = await Task.detached(priority: .utility) {
                AIFindings.build(candidates: record.candidates, verdicts: record.verdicts, analyzedAt: record.analyzedAt)
            }.value
            // Not while files are moving: the clean finishes its own changes to the list first.
            while let self, self.isFixing, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(300)) }
            guard let self, !Task.isCancelled else { return }
            self.aiIsRestoring = false
            // A newer analysis finished meanwhile: its answers count.
            guard self.aiAnalyzedAt == record.analyzedAt else { return }
            self.applyAIFindings(findings, record: record)
        }
    }

    /// Waits for that (flow tests).
    func waitForAIFindings() async {
        await aiRestoreTask?.value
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

    private func setAICredits(_ credits: AICredits) {
        aiCredits = credits
        guard !isPreview else { return }
        if let data = try? JSONEncoder().encode(credits) { UserDefaults.standard.set(data, forKey: DefaultsKey.aiCredits) }
    }

    private func setAILevels(_ levels: [AILevelInfo]) {
        guard !levels.isEmpty else { return }
        aiLevels = levels
        guard !isPreview else { return }
        if let data = try? JSONEncoder().encode(levels) { UserDefaults.standard.set(data, forKey: DefaultsKey.aiLevels) }
    }

    /// The credit balance and the levels, from the server: at launch and when Kipple comes back to the front (at most
    /// once a day), when AI analysis is turned on, and after a code is redeemed. Only for Pro with AI analysis on.
    /// License key and this Mac's hash only, never folders. A failure keeps what was known.
    func refreshAICredits(force: Bool = false) async {
        guard isPro, aiEnabled, !isPreview else { return }
        let defaults = UserDefaults.standard
        if !force, let checked = defaults.object(forKey: DefaultsKey.aiCreditsCheckedAt) as? Date,
           Date().timeIntervalSince(checked) < 86_400 { return }
        guard let key = await license.rememberedKey() else { return }
        if let status = try? await aiAnalyzer.status(key: key, machine: MachineID.hashed) {
            defaults.set(Date(), forKey: DefaultsKey.aiCreditsCheckedAt)
            if let credits = status.credits { setAICredits(credits) }
            setAILevels(status.levels)
        }
    }

    // MARK: AI credits: redeeming a code

    /// A credits pack's code (from its email, or a kipple://redeem link) onto this license. Returns the credits added
    /// (0 when this license already redeemed it). Throws with a plain message.
    @discardableResult
    func redeemCredits(code: String) async throws -> Int {
        let code = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { throw AIRedeemError(message: "Paste the code from the email first.") }
        guard isPro else { throw AIRedeemError(message: "AI credits are part of Kipple Pro. Turn on Pro first, then redeem the code.") }
        guard let redeemer = aiAnalyzer as? any AICreditsRedeeming else {
            throw AIRedeemError(message: Self.redeemMessage(AIAnalysisError.notConfigured))
        }
        let key: String?
        if let override = aiKeyOverride { key = override } else { key = await license.rememberedKey() }
        guard let key else { throw AIRedeemError(message: "Kipple couldn't find your license key on this Mac. Check it in Settings, then try again.") }
        do {
            let answer = try await redeemer.redeem(key: key, machine: MachineID.hashed, code: code)
            setAICredits(answer.credits)
            AccessibilityNotification.Announcement(Self.redeemedMessage(added: answer.added, credits: answer.credits)).post()
            return answer.added
        } catch let error as AIAnalysisError {
            throw AIRedeemError(message: Self.redeemMessage(error))
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw AIRedeemError(message: Self.redeemMessage(AIAnalysisError.network))
        }
    }

    /// "Added 300 credits. You have 587 now."
    static func redeemedMessage(added: Int, credits: AICredits) -> String {
        guard added > 0 else { return "This code is already on your license. You have \(CreditsText.count(credits.remaining))." }
        return "Added \(CreditsText.count(added)). You have \(credits.remaining.formatted()) now."
    }

    /// Redeeming went wrong, in plain words.
    static func redeemMessage(_ error: AIAnalysisError) -> String {
        if case .unknownCode = error { return "Kipple doesn't know this code. Check it against the email, then try again." }
        if case .codeUsed = error { return "This code was already used for another license. If that's a mistake, tell Daniel." }
        if case .network = error { return "Couldn't reach Kipple's server. Check that you're online, then try again." }
        if case .notConfigured = error { return "Credit codes can't be redeemed in this version of Kipple yet." }
        if case .tooBusy = error { return "Kipple's server is busy. Wait a minute, then try again." }
        return error.errorDescription ?? "The code couldn't be redeemed right now. Try again in a few minutes."
    }

    // MARK: AI analysis with the user's own Anthropic key

    private func loadOwnKey() -> String? {
        if let override = aiOwnKeyOverride { return override }
        guard let key = ownKeyStore.load()?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else { return nil }
        return key
    }

    /// Which key is saved, for Settings ("…a1b2"), read from the Keychain at launch and whenever it changes.
    func loadOwnKeyHint() {
        aiOwnKeyHint = loadOwnKey().map(Self.keyHint)
    }

    private static func keyHint(_ key: String) -> String { "…" + String(key.suffix(4)) }

    /// Checks a key with one tiny request to Anthropic, and saves it (and switches it on) when it works. Nil `key`:
    /// checks the saved one again.
    func checkOwnKey(_ typed: String? = nil) async {
        let trimmed = typed?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let isNew = !trimmed.isEmpty
        guard let key = isNew ? trimmed : loadOwnKey() else {
            aiOwnKeyStatus = .failed("Paste your Anthropic API key first.")
            return
        }
        aiOwnKeyStatus = .checking
        let status: OwnKeyStatus
        do {
            try await OwnKeyAnalyzer(apiKey: key).check()
            status = .ok
        } catch let error as AIAnalysisError {
            switch error {
            case .ownKeyNoBalance, .ownKeyRateLimited: status = .warning(Self.ownKeyMessage(error))
            default: status = .failed(Self.ownKeyMessage(error))
            }
        } catch {
            status = .failed(Self.ownKeyMessage(.network))
        }
        // A working key (even one that's out of balance or slowed down for now) is kept; one that doesn't work isn't.
        if case .failed = status {} else if isNew {
            guard ownKeyStore.save(key) else {
                aiOwnKeyStatus = .failed("Kipple couldn't save the key in your Keychain. Try again.")
                return
            }
            aiUseOwnKey = true
            loadOwnKeyHint()
        }
        aiOwnKeyStatus = status
    }

    /// Settings › Remove Key: out of the Keychain, and analyses use credits again.
    func removeOwnKey() {
        ownKeyStore.save(nil)
        aiOwnKeyHint = nil
        aiOwnKeyStatus = .unknown
        aiUseOwnKey = false
    }

    /// The user's own key went wrong, in plain words.
    static func ownKeyMessage(_ error: AIAnalysisError) -> String {
        if case .ownKeyInvalid = error { return "Anthropic didn't accept this key. Copy it again from your Anthropic account." }
        if case .ownKeyNoBalance = error { return "The key works, but your Anthropic account has no credit left. Add some at Anthropic, then try again." }
        if case .ownKeyRateLimited = error { return "The key works. Anthropic asked Kipple to slow down, so wait a minute before the next analysis." }
        if case .network = error { return "Couldn't reach Anthropic. Check that you're online, then try again." }
        return error.errorDescription ?? "Kipple couldn't check the key right now. Try again in a moment."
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
        // Answered, unless previewAI says otherwise.
        aiAskClosedFree = true
        aiAskClosedPro = true
        if let report {
            jar.load(report: report, disk: disk, animated: false)
        } else if phase == .scanning {
            jar.beginScan()
        }
    }

    /// AI analysis for a screenshot: on or off, a balance, a phase, and (optionally) results already merged.
    /// Call after loadPreview. Nothing is saved and nothing goes online (the Keychain isn't read either).
    func previewAI(enabled: Bool, credits: AICredits?, level: AILevel = .quick, ownKeyHint: String? = nil,
                   ownKeyStatus: OwnKeyStatus = .unknown, useOwnKey: Bool = false, lastRun: AIRunCost? = nil,
                   phase: AIPhase = .idle, note: String? = nil, freeUsed: Bool = false,
                   results: [CulpritResult] = [], info: [String: AIItemInfo] = [:], analyzedAt: Date? = nil,
                   withScan: Bool? = nil, freeAgreed: Bool = false, asks: Bool = false, kind: AIRunKind = .pressed,
                   asking: Int = 0, noteOpens: String? = nil) {
        isPreview = true
        aiWithScan = withScan ?? enabled
        aiFreeAgreed = freeAgreed
        aiRunKind = kind
        aiAskingCount = asking
        aiAskClosedFree = !asks
        aiAskClosedPro = !asks
        aiEnabled = enabled
        aiCredits = credits
        aiLevel = level
        aiOwnKeyHint = ownKeyHint
        aiOwnKeyStatus = ownKeyStatus
        aiUseOwnKey = useOwnKey
        aiLastRun = lastRun
        aiPhase = phase
        aiNote = note
        aiNoteOpens = noteOpens
        aiFreeUsed = freeUsed
        aiItemInfo = info
        aiAnalyzedAt = analyzedAt
        guard !results.isEmpty, let report else { return }
        let merged = merging(results, into: report)
        self.report = merged
        jar.load(report: merged, disk: disk, animated: false, force: true)
    }

    /// The buy window as it opens with a number of their own.
    func previewPitch(_ pitch: ProPitch?, reason: String? = nil) {
        proPitch = pitch
        proReason = reason
    }

    /// A balance the server would have given (flow tests: what the model starts from). Nothing is saved.
    func previewCredits(_ credits: AICredits?) {
        isPreview = true
        aiCredits = credits
    }

    /// "Kipple doesn't recognize these" for a screenshot: the folders a search found (or one still looking).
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

/// Redeeming a credits code went wrong: the message is ready to show.
struct AIRedeemError: LocalizedError, Equatable {
    var message: String
    var errorDescription: String? { message }
}

/// What can add a credits pack to a license: the license server's client (and the flow tests' fake).
protocol AICreditsRedeeming: Sendable {
    func redeem(key: String, machine: String, code: String) async throws -> (added: Int, credits: AICredits)
}

extension AIAnalysisClient: AICreditsRedeeming {}
