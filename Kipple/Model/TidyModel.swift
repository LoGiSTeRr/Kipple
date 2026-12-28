import SwiftUI
import AppKit
import UserNotifications
import UniformTypeIdentifiers
import KippleCore
import os

enum SidebarItem: Hashable {
    case storage
    case tidy(String)
    case duplicates
    case history
    case support
}

/// A folder Kipple can tidy.
struct TidyFolder: Identifiable, Hashable, Codable {
    var path: String
    var id: String { path }
    var url: URL { URL(fileURLWithPath: path, isDirectory: true) }
    var name: String { FileManager.default.displayName(atPath: path) }

    var symbol: String {
        switch url.lastPathComponent {
        case "Downloads": "arrow.down.circle"
        case "Desktop": "menubar.dock.rectangle"
        case "Documents": "doc"
        default: "folder"
        }
    }

    static func home(_ name: String) -> TidyFolder {
        TidyFolder(path: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(name).path)
    }
}

enum TidyPhase: Equatable {
    case idle
    case reading
    case ready
    case applying
    case done(String)
}

enum TidyFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case renamed = "New names"
    case kept = "Names kept"
    case notSure = "Not sure"
    var id: String { rawValue }
}

@MainActor
@Observable
final class TidyModel {
    // Settings
    var settings: TidySettings? {
        didSet { save(settings, key: "tidySettings") }
    }
    var folders: [TidyFolder] {
        didSet { save(folders, key: "tidyFolders") }
    }
    var autoTidyEnabled: Bool {
        didSet {
            UserDefaults.standard.set(autoTidyEnabled, forKey: "autoTidy")
            // Auto-tidy only takes files that arrive after it's switched on: the backlog is the user's to review.
            if autoTidyEnabled && !oldValue { UserDefaults.standard.set(Date(), forKey: AutoTidyWatcher.sinceKey) }
            autoTidy.update(enabled: autoTidyEnabled, folder: TidyFolder.home("Downloads").url)
            // Its "Tidied 3 new files" notes need permission; the menu bar watcher may never have asked.
            if autoTidyEnabled {
                Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
            }
        }
    }

    // Per-folder state
    var plans: [String: TidyPlan] = [:]
    var phases: [String: TidyPhase] = [:]
    var progress = ScanProgress.Snapshot()
    var filter: TidyFilter = .all
    var folderFilter: String? = nil
    var lastBatch: ChangeBatch? = nil
    /// Which folder `lastBatch`, `lastFailures` and `sortLine` belong to, so Desktop never shows (or undoes)
    /// what happened in Downloads.
    var lastFolderPath: String? = nil
    /// Visual playback after applying: files that have "left" the list, and how many landed in each folder.
    /// Files that have left the desk (item IDs are full paths, so they never clash between folders).
    var flown: Set<String> = []
    /// Per tidied folder (its path): how many files landed in each destination folder, and which ones,
    /// so a few can peek out. Kept per folder, so tidying Desktop never resets what Downloads shows.
    var landed: [String: [String: Int]] = [:]
    var landedItems: [String: [String: [String]]] = [:]
    /// "old name → new name" while sorting.
    var sortLine: String = ""
    var lastFailures: [String] = []
    /// Files History's Undo couldn't put back, per batch, shown on that batch's card ("name: reason").
    var undoFailures: [UUID: [String]] = [:]
    /// Files Undo put back under a free name because a new file has the old one ("old.pdf → old 2.pdf").
    var undoRenamed: [UUID: [String]] = [:]
    /// The files lying on the desk while Kipple reads them (before there's a plan).
    var deskPreview: [String: [URL]] = [:]
    /// The order the files lay on the desk while reading, so they stay put when the plan arrives.
    @ObservationIgnored private var deskOrder: [String: [String]] = [:]
    @ObservationIgnored private var lastAppliedFolder: TidyFolder?

    // Duplicates
    /// Where Duplicates looks, remembered between launches.
    var duplicateRoots: Set<String> {
        didSet { UserDefaults.standard.set(Array(duplicateRoots), forKey: "duplicateRoots") }
    }
    var duplicateGroups: [DuplicateGroup] = []
    var duplicatePhase: TidyPhase = .idle
    var duplicateKeep: [String: URL] = [:]
    /// Groups the user said to leave alone: all their copies stay, this time.
    var duplicateSkipped: Set<String> = []
    /// Copies that couldn't be moved to the Trash last time (and why).
    var duplicateFailures: [String] = []
    /// Folders the last search couldn't look into (macOS kept them closed).
    var duplicateClosed: [String] = []

    // Without Pro: the first files are sorted for free
    /// How many files Free gets sorted, on this Mac, all folders together.
    nonisolated static let freeSorts = 10
    /// How many it has had. Undo gives them back.
    private(set) var freeSorted: Int {
        didSet {
            guard !isPreview else { return }
            UserDefaults.standard.set(freeSorted, forKey: "tidyFreeSorted")
        }
    }
    var freeSortsLeft: Int { max(0, Self.freeSorts - freeSorted) }
    /// Folders where the free files are sorted and others are still waiting.
    private(set) var partlySorted: Set<String> = []

    // History
    var batches: [ChangeBatch] = []

    @ObservationIgnored let history = ChangeHistory()
    @ObservationIgnored private var autoTidyStorage: AutoTidyWatcher? = nil
    var autoTidy: AutoTidyWatcher {
        if let autoTidyStorage { return autoTidyStorage }
        let watcher = AutoTidyWatcher(model: self)
        autoTidyStorage = watcher
        return watcher
    }
    @ObservationIgnored weak var app: AppModel?

    init() {
        settings = Self.load(TidySettings.self, key: "tidySettings")
        folders = Self.load([TidyFolder].self, key: "tidyFolders") ?? [.home("Downloads"), .home("Desktop")]
        autoTidyEnabled = UserDefaults.standard.bool(forKey: "autoTidy")
        freeSorted = max(0, UserDefaults.standard.integer(forKey: "tidyFreeSorted"))
        duplicateRoots = Set(UserDefaults.standard.stringArray(forKey: "duplicateRoots")
            ?? ["Downloads", "Desktop", "Documents"].map { TidyFolder.home($0).path })
        Task { await loadHistory() }
        // didSet doesn't run in init: start watching Downloads again if Auto-tidy was on when Kipple last quit.
        if autoTidyEnabled { autoTidy.update(enabled: true, folder: TidyFolder.home("Downloads").url) }
    }

    var isPro: Bool { app?.isPro ?? false }

    /// Screenshots and filmstrips show a pretend folder that doesn't exist on the machine drawing them.
    @ObservationIgnored var isPreview = false

    /// The sidebar switch: Pro only, and only once the user chose where sorted files go.
    var autoTidySwitch: Bool {
        get { autoTidyEnabled }
        set {
            guard newValue else { autoTidyEnabled = false; return }   // off always works, Pro or not
            guard isPro else {
                app?.needPro("Auto-tidy is part of Kipple Pro.") { [weak self] in self?.autoTidySwitch = newValue }
                return
            }
            guard let settings else { app?.sidebarSelection = .tidy(TidyFolder.home("Downloads").path); return }
            // The first time, say what's about to happen: it works on its own, so it should never surprise.
            if !UserDefaults.standard.bool(forKey: "autoTidyExplained") {
                let alert = NSAlert()
                alert.messageText = "Turn on Auto-tidy for Downloads?"
                let place = settings.destination == .sameFolder ? "folders inside Downloads" : settings.destination.title
                alert.informativeText = "New files in Downloads get a clear name and go to \(place), ten minutes after "
                    + "they arrive. Files already there stay as they are, and anything Kipple isn't sure about stays put. "
                    + "Every move can be undone in History."
                alert.addButton(withTitle: "Turn On")
                alert.addButton(withTitle: "Cancel")
                guard alert.runModal() == .alertFirstButtonReturn else { return }
                UserDefaults.standard.set(true, forKey: "autoTidyExplained")
            }
            autoTidyEnabled = true
            autoTidyNote = nil
        }
    }

    /// What went wrong on Auto-tidy's last run, shown on its card (it works alone: errors must not vanish).
    var autoTidyNote: String? = nil

    func phase(_ folder: TidyFolder) -> TidyPhase { phases[folder.path] ?? .idle }
    func lastBatch(for folder: TidyFolder) -> ChangeBatch? { lastFolderPath == folder.path ? lastBatch : nil }
    func lastFailures(for folder: TidyFolder) -> [String] { lastFolderPath == folder.path ? lastFailures : [] }
    func sortLine(for folder: TidyFolder) -> String { lastFolderPath == folder.path ? sortLine : "" }
    func plan(_ folder: TidyFolder) -> TidyPlan? { plans[folder.path] }

    /// Files waiting to be tidied (for the sidebar badge).
    func pendingCount(_ folder: TidyFolder) -> Int {
        guard phase(folder) == .ready else { return waiting(folder).count }
        return plans[folder.path]?.changes.count ?? 0
    }

    /// After Free's first files: the changes that are still to be made here. Empty otherwise.
    func waiting(_ folder: TidyFolder) -> [TidyItem] {
        guard phase(folder).isDone, partlySorted.contains(folder.path) else { return [] }
        return unsorted(folder)
    }

    private func unsorted(_ folder: TidyFolder) -> [TidyItem] {
        (plans[folder.path]?.changes ?? []).filter { !flown.contains($0.id) }
    }

    /// What Sort puts away now: everything with Pro. Without it, as many as are still free: the ones on the desk
    /// first (you see them fly), and of those the ones that get a new name.
    func nextToSort(_ folder: TidyFolder) -> [TidyItem] {
        let all = unsorted(folder)
        guard !isPro, freeSortsLeft > 0, all.count > freeSortsLeft else { return all }
        let desk = Dictionary(deskItems(folder).enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        func place(_ item: TidyItem) -> Int { (desk[item.id] == nil ? 2 : 0) + (item.isRenamed ? 0 : 1) }
        let ranked = all.enumerated().sorted { a, b in
            (place(a.element), desk[a.element.id] ?? a.offset) < (place(b.element), desk[b.element.id] ?? b.offset)
        }
        return ranked.prefix(freeSortsLeft).map(\.element)
    }

    // Settings bindings
    var renameSetting: Bool {
        get { settings?.renameFiles ?? true }
        set { settings = settings.map { var s = $0; s.renameFiles = newValue; return s }; plansAreStale() }
    }
    var sortSetting: Bool {
        get { settings?.sortFiles ?? true }
        set { settings = settings.map { var s = $0; s.sortFiles = newValue; return s }; plansAreStale() }
    }

    /// Something else (Auto-tidy) moved files in a folder: a plan made before is out of date.
    func folderChanged(_ url: URL) {
        let path = url.standardizedFileURL.path
        for f in folders where f.url.standardizedFileURL.path == path && phases[f.path] == .ready {
            plans[f.path] = nil
            phases[f.path] = .idle
        }
    }

    /// Full Disk Access was just turned on: folders macOS had kept closed are read again.
    func accessChanged() {
        for f in folders where plans[f.path]?.isUnreadable == true {
            plans[f.path] = nil
            phases[f.path] = .idle
        }
    }

    /// Both off: Tidy has nothing to suggest.
    var tidyIsOff: Bool { settings.map { !$0.renameFiles && !$0.sortFiles } ?? false }

    /// The settings changed: plans made with the old ones would show renames or folders that no longer apply.
    /// Folders read again when they're next opened.
    private func plansAreStale() {
        for f in folders where phases[f.path] == .ready || !waiting(f).isEmpty {
            plans[f.path] = nil
            phases[f.path] = .idle
        }
    }

    func setDestination(_ destination: TidyDestination) {
        var s = settings ?? TidySettings()
        s.destination = destination
        settings = s
        plans = [:]
        for f in folders where phases[f.path] != .reading { phases[f.path] = .idle }
    }

    /// Icons are drawn in list rows on every update: look each one up once.
    private static let icons = NSCache<NSString, NSImage>()

    static func icon(for url: URL) -> NSImage {
        let key = url.path as NSString
        if let hit = icons.object(forKey: key) { return hit }
        let image = FileManager.default.fileExists(atPath: url.path)
            ? NSWorkspace.shared.icon(forFile: url.path)
            : icon(forExtension: url.pathExtension)
        icons.setObject(image, forKey: key)
        return image
    }

    static func icon(forExtension ext: String) -> NSImage {
        let key = "ext:\(ext.lowercased())" as NSString
        if let hit = icons.object(forKey: key) { return hit }
        let image = NSWorkspace.shared.icon(for: UTType(filenameExtension: ext) ?? .data)
        icons.setObject(image, forKey: key)
        return image
    }

    // MARK: Reading

    func read(_ folder: TidyFolder) {
        guard let settings, phase(folder) != .reading else { return }
        stopped.remove(folder.path)
        phases[folder.path] = .reading
        editedFolders.remove(folder.path)
        partlySorted.remove(folder.path)
        folderFilter = nil
        let prefix = folder.path.hasSuffix("/") ? folder.path : folder.path + "/"
        flown = flown.filter { !$0.hasPrefix(prefix) }
        landed[folder.path] = nil
        landedItems[folder.path] = nil
        if lastFolderPath == folder.path {
            lastFailures = []
            sortLine = ""
        }
        let tracker = ScanProgress()
        progress = .init()
        let planner = TidyPlanner(settings: settings)
        let url = folder.url
        readTasks[folder.path]?.cancel()
        readTasks[folder.path] = Task {
            // Put the files on the desk right away; reading them takes longer.
            deskPreview[folder.path] = await Task.detached(priority: .userInitiated) { Self.listFiles(in: url) }.value
            let poller = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    let now = tracker.snapshot
                    if self?.progress != now { self?.progress = now }
                    try? await Task.sleep(for: .milliseconds(120))
                }
            }
            let plan = await planner.plan(folder: folder.url, progress: tracker)
            poller.cancel()
            // Stopped meanwhile: the result is thrown away (stopReading already put the folder back to idle).
            guard !Task.isCancelled else { return }
            readTasks[folder.path] = nil
            // The destination or the rename/sort switches changed while it read: this plan is for old settings,
            // and Sort would refuse it. Read again with the new ones.
            if self.settings != settings {
                phases[folder.path] = .idle
                read(folder)
                return
            }
            deskOrder[folder.path] = (deskPreview[folder.path] ?? []).map(\.path)
            plans[folder.path] = plan
            phases[folder.path] = .ready
            deskPreview[folder.path] = nil
        }
    }

    /// Stop reading a folder (a big Downloads can take a while): back to where it was before.
    func stopReading(_ folder: TidyFolder) {
        guard phase(folder) == .reading else { return }
        readTasks[folder.path]?.cancel()
        readTasks[folder.path] = nil
        deskPreview[folder.path] = nil
        stopped.insert(folder.path)
        phases[folder.path] = .idle
    }

    /// Folders whose reading the person stopped: they wait for "Read the files" instead of reading themselves again.
    @ObservationIgnored private(set) var stopped: Set<String> = []

    @ObservationIgnored private var readTasks: [String: Task<Void, Never>] = [:]

    /// The files on the desk, in the order they lay there while Kipple read them (then the rest of the plan).
    func deskItems(_ folder: TidyFolder) -> [TidyItem] {
        guard let plan = plans[folder.path] else { return [] }
        let order = deskOrder[folder.path] ?? []
        let rank = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        let sorted = plan.items.enumerated().sorted { a, b in
            (rank[a.element.id] ?? order.count + a.offset) < (rank[b.element.id] ?? order.count + b.offset)
        }
        return sorted.prefix(DeskLayout.maxCards).map(\.element)
    }

    /// The newest files in a folder (no subfolders, no hidden files), for the desk while reading.
    nonisolated static func listFiles(in folder: URL) -> [URL] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .contentModificationDateKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys,
                                                                       options: [.skipsHiddenFiles]) else { return [] }
        let files = urls.compactMap { url -> (URL, Date)? in
            guard let v = try? url.resourceValues(forKeys: Set(keys)), v.isRegularFile == true else { return nil }
            return (url, v.contentModificationDate ?? .distantPast)
        }
        return files.sorted { $0.1 > $1.1 }.prefix(DeskLayout.maxCards).map(\.0)
    }

    func items(_ folder: TidyFolder) -> [TidyItem] {
        guard let plan = plans[folder.path] else { return [] }
        return plan.items.filter { item in
            let byFilter: Bool = switch filter {
            case .all: true
            case .renamed: item.status == .ready && item.isRenamed
            case .kept: item.status == .nameKept
            case .notSure: item.status == .notSure
            }
            let byFolder = folderFilter.map { item.destinationFolder.lastPathComponent == $0 } ?? true
            return byFilter && byFolder
        }
    }

    /// Tick or untick every file shown (the current filter), in one go.
    func setIncluded(_ included: Bool, items: [TidyItem], in folder: TidyFolder) {
        guard var plan = plans[folder.path] else { return }
        let ids = Set(items.map(\.id))
        for i in plan.items.indices where ids.contains(plan.items[i].id) { plan.items[i].isIncluded = included }
        plans[folder.path] = plan
        editedFolders.insert(folder.path)
    }

    /// Something is moving files right now (Quit asks first).
    var isBusy: Bool { phases.values.contains(.applying) || duplicatePhase == .applying }

    /// Settings › Tidy › Start Over: the destination is asked again, folders go back to Downloads and Desktop.
    func resetSettings() {
        autoTidyEnabled = false
        settings = nil
        folders = [.home("Downloads"), .home("Desktop")]
        plans = [:]
        phases = [:]
        app?.sidebarSelection = .storage
    }

    /// The folders this folder's plan sorts into (for "Put in Folder").
    func destinations(_ folder: TidyFolder) -> [URL] {
        guard let plan = plans[folder.path] else { return [] }
        let source = folder.url.standardizedFileURL.path
        var seen = Set<String>()
        return plan.items.map(\.destinationFolder).filter { url in
            let p = url.standardizedFileURL.path
            return p != source && seen.insert(p).inserted
        }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// The user picked another folder for a file (or chose to leave it where it is).
    func move(_ item: TidyItem, to destination: URL, in folder: TidyFolder) {
        update(item, in: folder) {
            $0.destinationFolder = destination
            $0.isIncluded = true
            if $0.status == .notSure { $0.status = .ready }
        }
    }

    func toggle(_ item: TidyItem, in folder: TidyFolder) {
        update(item, in: folder) { $0.isIncluded.toggle() }
    }

    func rename(_ item: TidyItem, to newBase: String, in folder: TidyFolder) {
        let clean = Namer.sanitize(newBase)
        guard !clean.isEmpty else { return }
        let ext = (item.newName as NSString).pathExtension
        update(item, in: folder) {
            $0.newName = ext.isEmpty ? clean : "\(clean).\(ext)"
            $0.isIncluded = true
            if $0.status == .notSure { $0.status = .ready }
        }
    }

    /// Folders whose plan the user changed by hand (a rename, a tick): reading again would throw that away.
    private(set) var editedFolders: Set<String> = []

    private func update(_ item: TidyItem, in folder: TidyFolder, _ change: (inout TidyItem) -> Void) {
        guard var plan = plans[folder.path], let i = plan.items.firstIndex(where: { $0.id == item.id }) else { return }
        change(&plan.items[i])
        editedFolders.insert(folder.path)
        // A rename or a new folder can clash with another file headed to the same place: number it now, so the
        // list shows the name it will really get ("Invoice 2.pdf"), like Finder would.
        let me = plan.items[i]
        let taken = Set(plan.items.indices.filter { $0 != i && plan.items[$0].isIncluded
            && plan.items[$0].destinationFolder.standardizedFileURL == me.destinationFolder.standardizedFileURL }
            .map { plan.items[$0].newName.lowercased() })
        if taken.contains(me.newName.lowercased()) {
            let base = (me.newName as NSString).deletingPathExtension, ext = (me.newName as NSString).pathExtension
            var n = 2
            var candidate = me.newName
            repeat {
                candidate = ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"
                n += 1
            } while taken.contains(candidate.lowercased())
            plan.items[i].newName = candidate
        }
        plans[folder.path] = plan
    }

    // MARK: Applying

    func apply(_ folder: TidyFolder) {
        let free = !isPro
        guard isPro || freeSortsLeft > 0 else {
            let n = unsorted(folder).count
            app?.needPro("Your \(Self.freeSorts) free files are sorted. The other \(n == 1 ? "one is" : "\(n) are") part of Kipple Pro.") { [weak self] in self?.apply(folder) }
            return
        }
        guard plans[folder.path] != nil, let settings else { return }
        let before = phase(folder)
        phases[folder.path] = .applying
        let root = settings.destination.root(for: folder.url, home: FileManager.default.homeDirectoryForCurrentUser)
        if let problem = Self.missingDrive(for: root) {
            phases[folder.path] = before
            lastFolderPath = folder.path
            lastFailures = [problem]
            return
        }
        let applier = TidyApplier(history: history, allowedSources: [folder.url], allowedDestinations: [root, folder.url])
        let items = nextToSort(folder)
        // Free: more files are waiting than were still free.
        let partly = items.count < unsorted(folder).count
        if free { freeSorted += items.count }   // the ones that stay put come back below
        lastAppliedFolder = folder
        lastFolderPath = folder.path
        lastFailures = []
        Task {
            let report = await applier.apply(items, title: "Tidied \(folder.name)")
            lastBatch = report.batch
            Log.tidy.info("sort: \(report.batch.changes.count, privacy: .public) moved, \(report.failed.count, privacy: .public) stayed")
            lastFailures = report.failed.map { "\($0.item.oldName): \($0.reason)" } + [report.historyError].compactMap { $0 }
            let moved = report.batch.changes.count
            if free { freeSorted = max(0, freeSorted - (items.count - moved)) }
            if partly { partlySorted.insert(folder.path) } else { partlySorted.remove(folder.path) }
            // The files are already moved. Now show it: off the top of the piles, each file gets its new name
            // as it lifts, flies to its folder, and lands (the folder counts it when it arrives).
            let done = Set(report.batch.changes.map(\.from))
            let onDesk = deskItems(folder)
            let pileOrder = DeskLayout.flightOrder(count: onDesk.count).map { onDesk[$0].id }
            let rank = Dictionary(uniqueKeysWithValues: pileOrder.enumerated().map { ($1, $0) })
            let order = items.filter { done.contains($0.source.path) }
                .sorted { (rank[$0.id] ?? Int.max) < (rank[$1.id] ?? Int.max) }
            let instant = Motion.reduced
            let step = instant ? 0 : min(0.07, 2.2 / Double(max(order.count, 1)))
            for item in order {
                let name = item.destinationFolder.lastPathComponent
                sortLine = item.isRenamed ? "\(item.oldName)  →  \(item.newName)" : "\(item.oldName)  →  \(name)"
                flown.insert(item.id)
                // Renamed in place: no folder to land in.
                guard item.isMoved else {
                    if !instant { try? await Task.sleep(for: .seconds(step)) }
                    continue
                }
                let id = item.id
                if instant {
                    land(id, in: name, from: folder)
                } else {
                    Task {
                        try? await Task.sleep(for: .seconds(DeskLayout.liftAndFlight))
                        self.land(id, in: name, from: folder)
                    }
                    try? await Task.sleep(for: .seconds(step))
                }
            }
            if !instant && !order.isEmpty { try? await Task.sleep(for: .seconds(DeskLayout.liftAndFlight + 0.2)) }
            sortLine = ""
            withAnimation(.spring(duration: 0.5)) {
                // Nothing moved (every file failed): stay ready, with the reasons, so it can be tried again.
                phases[folder.path] = moved == 0 ? before : .done("Tidied \(moved) file\(moved == 1 ? "" : "s").")
            }
            AccessibilityNotification.Announcement(moved == 0
                ? "Nothing was moved."
                : "Tidied \(moved) file\(moved == 1 ? "" : "s") in \(folder.name).").post()
            await loadHistory()
        }
    }

    /// A file arrived in its folder: the folder counts it and a copy peeks out.
    private func land(_ id: String, in destination: String, from folder: TidyFolder) {
        withAnimation(.spring(duration: 0.4, bounce: 0.35)) {
            landed[folder.path, default: [:]][destination, default: 0] += 1
            landedItems[folder.path, default: [:]][destination, default: []].append(id)
        }
    }

    // MARK: History

    func loadHistory() async {
        batches = await history.batches()
    }

    func undo(_ batch: ChangeBatch) {
        Task {
            let report = await history.undo(batch: batch.id)
            if !isPro { freeSorted = max(0, freeSorted - report.restored.count) }
            AutoTidyWatcher.leaveAlone(batch.changes.map(\.from) + report.newPaths)
            lastFailures = report.failed.map { "\($0.change.newName): \($0.reason)" } + [report.saveError].compactMap { $0 }
            undoFailures[batch.id] = lastFailures.isEmpty ? nil : lastFailures
            let renamed = report.renamed.map { "\(($0.change.from as NSString).lastPathComponent) came back as \($0.newName)" }
            undoRenamed[batch.id] = renamed.isEmpty ? nil : renamed
            if let folder = lastAppliedFolder, lastBatch?.id == batch.id { lastFolderPath = folder.path }
            let wasLast = lastBatch?.id == batch.id
            if wasLast { lastBatch = nil }
            // Only the folders this batch took files from: the others keep their plans, ticks and renames.
            let touched = Set(batch.changes.map { ($0.from as NSString).deletingLastPathComponent })
            for f in folders where phases[f.path] != .reading && touched.contains(f.path) {
                phases[f.path] = .idle
                plans[f.path] = nil
                partlySorted.remove(f.path)
                let prefix = f.path.hasSuffix("/") ? f.path : f.path + "/"
                flown = flown.filter { !$0.hasPrefix(prefix) }
                landed[f.path] = nil
                landedItems[f.path] = nil
            }
            await loadHistory()
            // The files are back where they were: read the folder again, so the desk shows them.
            if wasLast, let folder = lastAppliedFolder { read(folder) }
        }
    }

    /// The Undo button on an Auto-tidy notification.
    func undoBatch(id: String) {
        Task {
            await loadHistory()
            if let batch = batches.first(where: { $0.id.uuidString == id }) { undo(batch) }
        }
    }

    func undo(_ change: FileChange) {
        Task {
            let report = await history.undo(change: change.id)
            if !isPro { freeSorted = max(0, freeSorted - report.restored.count) }
            AutoTidyWatcher.leaveAlone([change.from] + report.newPaths)
            let folder = URL(fileURLWithPath: (change.from as NSString).deletingLastPathComponent)
            lastFolderPath = folder.path
            lastFailures = report.failed.map { "\($0.change.newName): \($0.reason)" } + [report.saveError].compactMap { $0 }
            if let batch = batches.first(where: { $0.changes.contains { $0.id == change.id } }) {
                undoFailures[batch.id] = lastFailures.isEmpty ? nil : lastFailures
            }
            // The file is back in its folder: a plan shown there is out of date.
            folderChanged(folder)
            await loadHistory()
        }
    }

    // MARK: Duplicates

    @ObservationIgnored private var duplicateTask: Task<Void, Never>?
    /// "Compared 120 of 400 sizes", while looking.
    var duplicateProgress = ScanProgress.Snapshot()

    func findDuplicates() {
        duplicatePhase = .reading
        duplicateFailures = []
        duplicateProgress = .init()
        let roots = duplicateRoots.map { URL(fileURLWithPath: $0) }
        let tracker = ScanProgress()
        duplicateTask = Task {
            let poller = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    let now = tracker.snapshot
                    if self?.duplicateProgress != now { self?.duplicateProgress = now }
                    try? await Task.sleep(for: .milliseconds(200))
                }
            }
            defer { poller.cancel() }
            let groups = await DuplicateFinder.find(in: roots, progress: tracker)
            guard !Task.isCancelled else { return }
            duplicateClosed = roots.filter { FileManager.default.fileExists(atPath: $0.path) && !TidyPlanner.canList($0) }
                .map(\.lastPathComponent).sorted()
            duplicateGroups = groups
            duplicateKeep = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0.keep) })
            duplicateSkipped = Self.notWorthRemoving(groups)
            duplicatePhase = .ready
        }
    }

    /// Copies that share all their data with the one that stays free nothing: left alone unless the user wants them gone.
    static func notWorthRemoving(_ groups: [DuplicateGroup]) -> Set<String> {
        Set(groups.filter { $0.wastedBytes == 0 }.map(\.id))
    }

    func stopFindingDuplicates() {
        duplicateTask?.cancel()
        duplicateTask = nil
        duplicatePhase = .idle
    }

    var duplicateWaste: Int64 { duplicateGroups.reduce(0) { $0 + $1.wastedBytes } }

    /// How many groups the Duplicates screen shows (and acts on) at a time.
    static let shownDuplicateGroups = 200

    /// The groups on screen: removal acts on these only, never on copies the user hasn't seen.
    var shownDuplicates: [DuplicateGroup] { Array(duplicateGroups.prefix(Self.shownDuplicateGroups)) }

    /// The groups on screen that will be acted on: not the ones the user is leaving alone.
    /// Each with the copy the user picked to keep.
    var chosenDuplicates: [DuplicateGroup] {
        shownDuplicates.filter { !duplicateSkipped.contains($0.id) }.map { g in
            var g = g
            g.keep = duplicateKeep[g.id] ?? g.keep
            return g
        }
    }

    func removeDuplicates() {
        guard isPro else {
            app?.needPro("Removing duplicates is part of Kipple Pro.") { [weak self] in self?.removeDuplicates() }
            return
        }
        // Never twice at once, and never while a search is replacing the groups.
        guard duplicatePhase != .applying, duplicatePhase != .reading else { return }
        let hidden = Array(duplicateGroups.dropFirst(Self.shownDuplicateGroups))
        let skipped = shownDuplicates.filter { duplicateSkipped.contains($0.id) }
        let groups = chosenDuplicates
        guard !groups.isEmpty else { return }
        duplicatePhase = .applying
        Task {
            let result = await DuplicateRemover(history: history).trashExtras(of: groups)
            let n = result.batch.changes.count
            // Groups whose copies all went to the Trash disappear; any with a copy that stayed remain, to try again.
            let stayed = Set(result.failed.map { $0.0.url.path })
            withAnimation(.spring(duration: 0.5)) {
                duplicateGroups = groups.filter { g in g.extras.contains { stayed.contains($0.url.path) } } + skipped + hidden
                duplicatePhase = .done("Moved \(n) extra cop\(n == 1 ? "y" : "ies") to the Trash.")
            }
            duplicateFailures = result.failed.map { "\($0.0.url.lastPathComponent): \($0.1)" } + [result.historyError].compactMap { $0 }
            await loadHistory()
        }
    }

    // MARK: Folders

    func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Tidy This Folder"
        panel.message = "Kipple will read the files in this folder (not its subfolders) and suggest names and folders."
        if panel.runModal() == .OK, let url = panel.url {
            if let reason = Self.refusal(forTidying: url) {
                let alert = NSAlert()
                alert.messageText = "Kipple won't tidy this folder"
                alert.informativeText = reason
                alert.runModal()
                return
            }
            let folder = TidyFolder(path: url.path)
            if !folders.contains(folder) { folders.append(folder) }
            app?.sidebarSelection = .tidy(folder.path)
        }
    }

    /// Folders whose top-level files belong to macOS or to apps, not to the user: renaming them breaks things.
    static func refusal(forTidying url: URL) -> String? {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.resolvingSymlinksInPath().path
        let system = ["/", "/System", "/Library", "/Applications", "/Users", "/usr", "/bin", "/sbin", "/private", "/Volumes"]
        if system.contains(path) || path.hasPrefix("/System/") || path.hasPrefix("/Library/") || path.hasPrefix("/usr/") {
            return "It belongs to macOS. Pick a folder of your own files, like Downloads, Desktop or a project folder."
        }
        if path == home {
            return "Files at the top of your home folder are often used by apps and tools by their exact names. Pick a folder inside it instead."
        }
        if path == home + "/Library" || path.hasPrefix(home + "/Library/") {
            return "Your Library folder holds app data. Kipple's Storage screen explains what's in it instead."
        }
        if path.hasPrefix("/Applications/") || path.hasPrefix(home + "/Applications") {
            return "Apps need their own files where they are."
        }
        if PathGuard.isAlwaysProtected(path) {
            return "Kipple never touches this location (Photos, Mail, Messages and similar)."
        }
        return nil
    }

    /// Folders dropped on the sidebar. Returns whether any were added.
    @discardableResult
    func addFolders(_ urls: [URL]) -> Bool {
        var added = false
        for url in urls {
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue,
                  Self.refusal(forTidying: url) == nil else { continue }
            let folder = TidyFolder(path: url.path)
            if !folders.contains(folder) { folders.append(folder) }
            app?.sidebarSelection = .tidy(folder.path)
            added = true
        }
        return added
    }

    /// Takes a folder off the sidebar (its files stay as they are). If it was open, Storage shows instead.
    func removeFolder(_ folder: TidyFolder) {
        // Not while its files are being moved: the History needs that sort to finish.
        guard folders.count > 1, phases[folder.path] != .applying else { return }
        stopReading(folder)
        folders.removeAll { $0 == folder }
        if app?.sidebarSelection == .tidy(folder.path) { app?.sidebarSelection = .storage }
    }

    func chooseCustomDestination() -> TidyDestination? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Put Sorted Files Here"
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        // The same rules as a folder to tidy: never inside the Photos library, the system, an app…
        if let reason = Self.refusal(forTidying: url) {
            let alert = NSAlert()
            alert.messageText = "Kipple won't put files there"
            alert.informativeText = reason
            alert.runModal()
            return nil
        }
        return .custom(path: url.path)
    }

    /// The destination is on a drive that isn't connected: one plain sentence instead of a failure per file.
    nonisolated static func missingDrive(for root: URL) -> String? {
        let parts = root.standardizedFileURL.pathComponents
        guard parts.count >= 3, parts[1] == "Volumes" else { return nil }
        return FileManager.default.fileExists(atPath: "/Volumes/" + parts[2]) ? nil
            : "The drive “\(parts[2])” isn't connected. Connect it, or choose another place for sorted files in Settings."
    }

    // MARK: Persistence

    private func save<T: Encodable>(_ value: T?, key: String) {
        if let value, let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    private static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    #if DEBUG
    func loadPreview(settings: TidySettings?, folder: TidyFolder, plan: TidyPlan?, phase: TidyPhase,
                     duplicates: [DuplicateGroup] = [], batches: [ChangeBatch] = []) {
        isPreview = true
        self.settings = settings
        // The pretend folder stands in for the real one of the same name (no second "Downloads" in the sidebar).
        folders.removeAll { $0 != folder && $0.name == folder.name }
        if !folders.contains(folder) { folders.insert(folder, at: 0) }
        plans[folder.path] = plan
        phases[folder.path] = phase
        duplicateGroups = duplicates
        duplicateKeep = Dictionary(uniqueKeysWithValues: duplicates.map { ($0.id, $0.keep) })
        duplicateSkipped = Self.notWorthRemoving(duplicates)
        duplicatePhase = duplicates.isEmpty ? .idle : .ready
        self.batches = batches
    }

    /// The desk after sorting: every change landed in its folder. `only`: as Free, with that many free files left.
    func previewSorted(_ folder: TidyFolder, only free: Int? = nil) {
        guard let plan = plans[folder.path] else { return }
        if let free { previewFreeSorted(Self.freeSorts - free) }
        let items = free == nil ? plan.changes : nextToSort(folder)
        for item in items {
            flown.insert(item.id)
            if item.isMoved { land(item.id, in: item.destinationFolder.lastPathComponent, from: folder) }
        }
        if free != nil {
            previewFreeSorted(Self.freeSorts)
            partlySorted.insert(folder.path)
        }
        phases[folder.path] = .done("Tidied \(items.count) files.")
    }

    /// Screenshots and flow tests: how many free files this Mac has had. Nothing is saved.
    func previewFreeSorted(_ count: Int) {
        isPreview = true
        freeSorted = count
    }

    /// Filmstrips: the sort at a point (0…1), with the same order and timing formula the desk cards use.
    func previewSortFilm(_ folder: TidyFolder, progress p: Double) {
        guard let plan = plans[folder.path] else { return }
        flown = []
        landed[folder.path] = nil
        landedItems[folder.path] = nil
        let onDesk = deskItems(folder)
        let order = DeskLayout.flightOrder(count: onDesk.count)
        let changing = Set(plan.changes.map(\.id))
        for (rank, i) in order.enumerated() {
            let item = onDesk[i]
            guard changing.contains(item.id) else { continue }
            let stage = DeskLayout.filmStage(progress: p, rank: rank, count: onDesk.count)
            if stage > 0 {
                flown.insert(item.id)
                if stage < 1 { sortLine = "\(item.oldName)  →  \(item.newName)" }
            }
            if stage >= 1, item.isMoved {
                let name = item.destinationFolder.lastPathComponent
                landed[folder.path, default: [:]][name, default: 0] += 1
                landedItems[folder.path, default: [:]][name, default: []].append(item.id)
            }
        }
        phases[folder.path] = p >= 1 ? .done("Tidied \(plan.changes.count) files.") : .applying
    }

    /// The desk while reading: the files are out, some already read.
    func previewReading(_ folder: TidyFolder, files: [URL]) {
        deskPreview[folder.path] = files
        var p = ScanProgress.Snapshot()
        p.totalJobs = files.count; p.completedJobs = files.count / 2
        p.currentName = files.dropFirst(files.count / 2).first?.lastPathComponent ?? ""
        progress = p
        phases[folder.path] = .reading
    }
    #endif
}

/// Pro: watches Downloads and tidies new files about ten minutes after they arrive. Only files that arrived after
/// it was switched on, never a file the user put back with Undo, never one still downloading.
@MainActor
final class AutoTidyWatcher {
    private weak var model: TidyModel?
    private var source: DispatchSourceFileSystemObject?
    private var debounce: Task<Void, Never>?
    private var sweep: Task<Void, Never>?
    private var running = false
    /// True while a run is moving files (Quit waits for it).
    static var isBusy = false

    static let sinceKey = "autoTidySince"
    private static let leaveAloneKey = "autoTidyLeaveAlone"

    /// Paths Undo put back: Auto-tidy never moves them again (the user just said no).
    static func leaveAlone(_ paths: [String]) {
        let old = UserDefaults.standard.stringArray(forKey: leaveAloneKey) ?? []
        UserDefaults.standard.set(Array((old + paths).suffix(1000)), forKey: leaveAloneKey)
    }

    /// When a file landed in the folder: the later of "added to folder" and "created". The modified date can be
    /// years old for files unzipped, copied or moved in, which must still wait their ten minutes.
    nonisolated private static func arrival(of url: URL) -> Date? {
        let v = try? url.resourceValues(forKeys: [.addedToDirectoryDateKey, .creationDateKey])
        return [v?.addedToDirectoryDate, v?.creationDate].compactMap { $0 }.max()
    }

    /// A browser still downloading under this name (Chrome, Safari, Firefox, Edge leave a partner file).
    nonisolated private static func stillDownloading(_ url: URL) -> Bool {
        let fm = FileManager.default
        return ["crdownload", "download", "part", "partial"].contains { fm.fileExists(atPath: url.path + "." + $0) }
    }

    init(model: TidyModel) {
        self.model = model
    }

    func update(enabled: Bool, folder: URL) {
        stop()
        guard enabled else { return }
        let fd = open(folder.path, O_EVTONLY)
        guard fd >= 0 else {
            // Not there right now (a drive not mounted yet): try again in a minute instead of giving up for good.
            sweep = Task { [weak self] in
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled else { return }
                self?.update(enabled: true, folder: folder)
            }
            return
        }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .delete, .rename, .revoke],
                                                               queue: .main)
        // The handler holds the source; cancelling it (stop) releases both.
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                // The folder itself was replaced, moved or unmounted: the watch on it is dead. Watch the new one.
                if !source.data.isDisjoint(with: [.delete, .rename, .revoke]) {
                    self?.update(enabled: true, folder: folder)
                    return
                }
                self?.schedule(folder: folder, after: 70)
            }
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        self.source = source
        // Also look every 10 minutes, for files that were too new at the last look.
        sweep = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(600))
                guard !Task.isCancelled else { return }   // switched off: the sleep ends early
                await self?.run(folder: folder)
            }
        }
    }

    func stop() {
        source?.cancel()
        source = nil
        debounce?.cancel()
        sweep?.cancel()
    }

    private func schedule(folder: URL, after seconds: Double) {
        debounce?.cancel()
        debounce = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            await self?.run(folder: folder)
        }
    }

    private func run(folder: URL) async {
        guard !running, let model, model.autoTidyEnabled, model.isPro, var settings = model.settings else { return }
        // A sort or a Duplicates clean is moving files right now: never at the same time (the next look catches up).
        guard !model.isBusy else { return }
        // Reading and OCR are the heavy part: not on a Mac saving battery or running hot. The next look catches up.
        let info = ProcessInfo.processInfo
        guard !info.isLowPowerModeEnabled, info.thermalState != .serious, info.thermalState != .critical else { return }
        running = true
        defer { running = false; Self.isBusy = false }
        // Leave new downloads alone for ten minutes: the browser's "show in folder" and the Downloads stack still
        // point at them, and the user may be about to open one. The ten-minute sweep picks them up after that.
        settings.minimumAge = max(settings.minimumAge, 600)
        let since = UserDefaults.standard.object(forKey: Self.sinceKey) as? Date ?? Date()
        if UserDefaults.standard.object(forKey: Self.sinceKey) == nil { UserDefaults.standard.set(since, forKey: Self.sinceKey) }
        let leftAlone = Set(UserDefaults.standard.stringArray(forKey: Self.leaveAloneKey) ?? [])
        let now = Date()
        // Only files that are new since Auto-tidy was turned on, settled, and not left alone are even read:
        // a Downloads folder with 5,000 old files must not be OCR'd every ten minutes to find none to move.
        let plan = await TidyPlanner(settings: settings).plan(folder: folder) { url in
            guard !leftAlone.contains(url.path), !Self.stillDownloading(url), let arrived = Self.arrival(of: url) else { return false }
            return arrived > since && now.timeIntervalSince(arrived) >= 600
        }
        let confident = plan.items.filter { item in
            guard item.status != .notSure, item.changesSomething, !leftAlone.contains(item.source.path),
                  !Self.stillDownloading(item.source), let arrived = Self.arrival(of: item.source) else { return false }
            return arrived > since && now.timeIntervalSince(arrived) >= 600
        }
        // Reading takes a while: Auto-tidy may be off by now, or a sort by hand may have started.
        guard !confident.isEmpty, model.autoTidyEnabled, !model.isBusy else { return }
        Self.isBusy = true
        let root = settings.destination.root(for: folder, home: FileManager.default.homeDirectoryForCurrentUser)
        // Drive not connected: try again at the next look, and say so once on the card.
        if let problem = TidyModel.missingDrive(for: root) {
            model.autoTidyNote = problem
            return
        }
        let report = await TidyApplier(history: model.history, allowedSources: [folder], allowedDestinations: [root, folder])
            .apply(confident, title: "Auto-tidied \(folder.lastPathComponent)", automatic: true)
        await model.loadHistory()
        let n = report.batch.changes.count
        if let problem = report.historyError {
            model.autoTidyNote = problem
        } else if !report.failed.isEmpty {
            let first = report.failed[0]
            model.autoTidyNote = "\(report.failed.count) file\(report.failed.count == 1 ? "" : "s") couldn't move: \(first.item.oldName): \(first.reason)"
        } else if n > 0 {
            model.autoTidyNote = nil
        }
        guard n > 0 else { return }
        model.folderChanged(folder)
        let content = UNMutableNotificationContent()
        content.title = "Tidied \(n) file\(n == 1 ? "" : "s") in \(folder.lastPathComponent)"
        content.body = report.batch.changes.prefix(2).map(\.newName).joined(separator: ", ")
            + (n > 2 ? " and \(n - 2) more. Undo anytime in History." : ". Undo anytime in History.")
        content.categoryIdentifier = KippleNotifications.autoTidyCategory
        content.userInfo = ["batchID": report.batch.id.uuidString]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "autotidy-\(UUID())", content: content, trigger: nil),
                                               withCompletionHandler: nil)
    }
}
