import Foundation

public struct ScanEnvironment: Sendable {
    public var home: URL
    public var fullDiskAccess: Bool
    /// Run helper tools (simctl, tmutil). Off in tests.
    public var runCommands: Bool
    public var commandRunner: any CommandRunning
    /// Measure Applications and the user's own folders, to explain the rest of the disk.
    public var measureContext: Bool

    public init(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        fullDiskAccess: Bool,
        runCommands: Bool = true,
        commandRunner: any CommandRunning = ProcessRunner(timeout: 90), // looking never waits on a hung tool
        measureContext: Bool = true
    ) {
        self.home = home
        self.fullDiskAccess = fullDiskAccess
        self.runCommands = runCommands
        self.commandRunner = commandRunner
        self.measureContext = measureContext
    }
}

/// Finds and measures every culprit. Concurrent, cancellable, never follows symlinks.
public final class DiskScanner: Sendable {
    public let catalog: CulpritCatalog
    public let environment: ScanEnvironment

    public init(catalog: CulpritCatalog, environment: ScanEnvironment) {
        self.catalog = catalog
        self.environment = environment
    }

    /// Something to measure, and where to put the result.
    struct Job: Sendable {
        enum Target: Sendable {
            case item(culprit: Int, item: Int)
            case context(bucket: Int)
        }
        var target: Target
        var url: URL
        var excluding: Set<String>
        var trackPlaceholders: Bool
        var name: String
    }

    struct Resolved: Sendable {
        var result: CulpritResult
        /// Item indexes that still need measuring.
        var toMeasure: [Int] = []
        var trackPlaceholders = false
        /// Items that exist but macOS wouldn't let us read.
        var unreadableItems: Set<Int> = []
    }

    public func scan(progress: ScanProgress = ScanProgress()) async throws -> ScanReport {
        let started = Date()
        let env = environment
        let installed = InstalledAppIndex.build(home: env.home)
        let claimed = claimedRoots()

        // 1. Find items for every culprit (fast: listings and helper tools only).
        progress.setCurrent("Looking around…")
        var resolved = await withTaskGroup(of: (Int, Resolved).self, returning: [Resolved].self) { group in
            for (index, culprit) in catalog.culprits.enumerated() {
                group.addTask {
                    (index, await Self.resolve(culprit, env: env, installed: installed, claimed: claimed))
                }
            }
            var out = [Resolved?](repeating: nil, count: catalog.culprits.count)
            for await (i, r) in group { out[i] = r }
            return out.compactMap { $0 }
        }
        try Task.checkCancellation()

        // 2. Build measuring jobs.
        var jobs: [Job] = []
        for (ci, r) in resolved.enumerated() {
            for ii in r.toMeasure {
                guard let url = r.result.items[ii].url else { continue }
                jobs.append(Job(
                    target: .item(culprit: ci, item: ii), url: url,
                    excluding: Self.nested(in: url.path, from: claimed),
                    trackPlaceholders: r.trackPlaceholders,
                    name: r.result.culprit.name
                ))
            }
        }
        var buckets = env.measureContext ? Self.contextBuckets(env: env) : []
        if env.measureContext {
            for (bi, bucket) in buckets.enumerated() {
                for root in bucket.roots {
                    for child in PathPattern.children(of: root).urls
                    where !claimed.contains(child.path) && !Self.asksForPermission(child, env: env) {
                        jobs.append(Job(
                            target: .context(bucket: bi), url: child,
                            excluding: Self.nested(in: child.path, from: claimed),
                            trackPlaceholders: false, name: bucket.bucket.name
                        ))
                    }
                }
            }
        }
        progress.addJobs(jobs.count)
        // The context folders (apps above all: Xcode alone is hundreds of thousands of files) are the longest
        // jobs. Started last, they kept the bar near 100% for a long time with most cores idle; started first,
        // everything else fills in around them.
        jobs = jobs.filter { if case .context = $0.target { true } else { false } }
            + jobs.filter { if case .context = $0.target { false } else { true } }

        // 3. Measure with bounded concurrency.
        // Each walk blocks its thread for as long as it runs. Two cores stay free for the window, the jar and
        // everything else the app does meanwhile (Swift's shared pool has one thread per core), at utility priority.
        let width = max(2, ProcessInfo.processInfo.activeProcessorCount - 2)
        let allJobs = jobs
        let measurements = try await withThrowingTaskGroup(
            of: (Int, SizeMeasurement).self, returning: [SizeMeasurement].self
        ) { group in
            var out = [SizeMeasurement](repeating: SizeMeasurement(), count: allJobs.count)
            var next = 0
            func enqueue(_ i: Int) {
                let job = allJobs[i]
                group.addTask(priority: .utility) {
                    let m = SizeMeasurer.measure(job.url, excluding: job.excluding,
                                                 trackPlaceholders: job.trackPlaceholders, progress: progress)
                    progress.completeJob(name: job.name)
                    return (i, m)
                }
            }
            while next < min(width, allJobs.count) { enqueue(next); next += 1 }
            while let finished = try await group.next() {
                out[finished.0] = finished.1
                try Task.checkCancellation()
                if next < allJobs.count { enqueue(next); next += 1 }
            }
            return out
        }
        try Task.checkCancellation()

        // 4. Put the numbers back.
        for (job, m) in zip(jobs, measurements) {
            switch job.target {
            case .item(let ci, let ii):
                resolved[ci].result.items[ii].bytes = m.allocatedBytes
                resolved[ci].result.items[ii].placeholderBytes = m.placeholderBytes
                if m.couldNotRead { resolved[ci].unreadableItems.insert(ii) }
            case .context(let bi):
                buckets[bi].bucket.bytes += m.allocatedBytes
            }
        }

        let results = resolved.map { Self.finish($0) }
            .sorted { $0.totalBytes > $1.totalBytes }

        return ScanReport(
            results: results,
            context: buckets.map(\.bucket),
            disk: DiskInfo.current(for: env.home),
            fullDiskAccess: env.fullDiskAccess,
            duration: Date().timeIntervalSince(started),
            systemBytes: DiskInfo.systemVolumeUsedBytes()
        )
    }

    /// Light rescan for the menu bar watcher: total size of each path-based culprit, no helper tools.
    public func quickSizes() async -> [String: Int64] {
        let env = environment
        let claimed = claimedRoots()
        let culprits = catalog.culprits.filter {
            ($0.detector == .paths || $0.detector == .appCaches)
                && (env.fullDiskAccess || !$0.needsFullDiskAccess)
        }
        return await withTaskGroup(of: (String, Int64).self, returning: [String: Int64].self) { group in
            for culprit in culprits {
                group.addTask {
                    var total: Int64 = 0
                    for pattern in culprit.paths {
                        for url in PathPattern.expand(pattern, home: env.home).urls {
                            var excluding = Self.nested(in: url.path, from: claimed)
                            if culprit.detector == .appCaches {
                                excluding.formUnion(claimed.filter { (($0 as NSString).deletingLastPathComponent) == url.path })
                            }
                            total += SizeMeasurer.measure(url, excluding: excluding).allocatedBytes
                        }
                    }
                    return (culprit.id, total)
                }
            }
            var out: [String: Int64] = [:]
            for await (id, bytes) in group { out[id] = bytes }
            return out
        }
    }

    // MARK: - Resolution

    /// Every path any culprit points at, in every spelling macOS may report it
    /// (`/var/…` and `/private/var/…`, symlinks resolved). Used to avoid counting things twice.
    func claimedRoots() -> Set<String> {
        Self.claimedRoots(of: catalog, home: environment.home)
    }

    /// The same set for any catalog and home (AI analysis leaves these to the catalog).
    public static func claimedRoots(of catalog: CulpritCatalog, home: URL) -> Set<String> {
        var set = Set<String>()
        for c in catalog.culprits {
            for p in c.paths {
                for path in PathPattern.claimedPaths(p, home: home) {
                    set.formUnion(PathKey.variants(of: path))
                }
            }
        }
        return set
    }

    static func nested(in path: String, from claimed: Set<String>) -> Set<String> {
        var out = Set<String>()
        for variant in PathKey.variants(of: path) {
            let prefix = variant.hasSuffix("/") ? variant : variant + "/"
            out.formUnion(claimed.filter { $0.hasPrefix(prefix) })
        }
        return out
    }

    static func resolve(
        _ culprit: Culprit, env: ScanEnvironment, installed: InstalledAppIndex, claimed: Set<String>
    ) async -> Resolved {
        if culprit.needsFullDiskAccess && !env.fullDiskAccess {
            // Don't even look: some of these locations make macOS show a permission prompt.
            return Resolved(result: CulpritResult(culprit: culprit, status: .needsFullDiskAccess))
        }
        switch culprit.detector {
        case .paths:
            return resolvePaths(culprit, env: env)
        case .appCaches:
            return resolveChildren(culprit, env: env, claimed: claimed) { url in
                let name = url.lastPathComponent
                let id = InstalledAppIndex.looksLikeBundleID(name) ? name : nil
                return ScanItem(id: url.path, title: name, url: url, bundleID: id)
            }
        case .iosBackups:
            return resolveChildren(culprit, env: env, claimed: claimed, makeItem: backupItem)
        case .leftovers:
            return resolveLeftovers(culprit, env: env, installed: installed, claimed: claimed)
        case .cloudStorage:
            var r = resolveChildren(culprit, env: env, claimed: claimed) { url in
                ScanItem(id: url.path, title: cloudName(url), url: url)
            }
            r.trackPlaceholders = true
            return r
        case .unavailableSimulators, .simulatorRuntimes, .timeMachineSnapshots:
            guard env.runCommands else {
                return Resolved(result: CulpritResult(culprit: culprit, status: .unavailable("Not checked.")))
            }
            return await CommandDetectors.resolve(culprit, env: env)
        }
    }

    static func resolvePaths(_ culprit: Culprit, env: ScanEnvironment) -> Resolved {
        var items: [ScanItem] = []
        var denied = false
        for pattern in culprit.paths {
            let expansion = PathPattern.expand(pattern, home: env.home)
            denied = denied || expansion.permissionDenied
            for url in expansion.urls where !isExcluded(url, culprit: culprit, home: env.home) {
                if culprit.itemize == .children {
                    let kids = PathPattern.children(of: url)
                    denied = denied || kids.permissionDenied
                    for kid in kids.urls where !isExcluded(kid, culprit: culprit, home: env.home) {
                        items.append(ScanItem(id: kid.path, title: kid.lastPathComponent,
                                              subtitle: culprit.pathLabels[pattern], url: kid,
                                              bundleID: bundleIDGuess(kid.lastPathComponent),
                                              modified: modificationDate(kid),
                                              isSuggested: culprit.risk == .safe))
                    }
                } else {
                    let label = culprit.pathLabels[pattern] ?? url.deletingPathExtension().lastPathComponent
                    items.append(ScanItem(id: url.path, title: label, url: url,
                                          modified: modificationDate(url), isSuggested: culprit.risk == .safe))
                }
            }
        }
        return measured(culprit, items: items, denied: denied)
    }

    static func resolveChildren(
        _ culprit: Culprit, env: ScanEnvironment, claimed: Set<String>, makeItem: (URL) -> ScanItem
    ) -> Resolved {
        var items: [ScanItem] = []
        var denied = false
        for pattern in culprit.paths {
            let expansion = PathPattern.expand(pattern, home: env.home)
            denied = denied || expansion.permissionDenied
            for url in expansion.urls {
                let kids = PathPattern.children(of: url)
                denied = denied || kids.permissionDenied
                for kid in kids.urls
                where !claimed.contains(kid.path) && !isExcluded(kid, culprit: culprit, home: env.home) {
                    var item = makeItem(kid)
                    item.isSuggested = item.isSuggested && culprit.risk == .safe
                    if item.modified == nil { item.modified = modificationDate(kid) }
                    items.append(item)
                }
            }
        }
        return measured(culprit, items: items, denied: denied)
    }

    static func resolveLeftovers(
        _ culprit: Culprit, env: ScanEnvironment, installed: InstalledAppIndex, claimed: Set<String>
    ) -> Resolved {
        // Three months untouched: an app used now and then (a tax app, a camera tool) still looks alive.
        let cutoff = Date().addingTimeInterval(-90 * 24 * 3600)
        var items: [ScanItem] = []
        for pattern in culprit.paths {
            // Other apps' containers can trigger a macOS prompt without Full Disk Access.
            if pattern.contains("/Containers") && !env.fullDiskAccess { continue }
            for url in PathPattern.expand(pattern, home: env.home).urls {
                for kid in PathPattern.children(of: url).urls {
                    let name = kid.lastPathComponent
                    guard InstalledAppIndex.looksLikeBundleID(name),
                          !name.lowercased().hasPrefix("com.apple."),
                          !claimed.contains(kid.path),
                          !isExcluded(kid, culprit: culprit, home: env.home),
                          !installed.isInstalled(name) else { continue }
                    var modified = modificationDate(kid)
                    // Recently used folders are probably still used by something (a helper, a CLI).
                    if let modified, modified > cutoff { continue }
                    // A folder's own date only changes when its direct contents do: an app writing to a database
                    // deeper inside every day would still look abandoned. The newest file anywhere inside decides.
                    let newest = SizeMeasurer.measure(kid).newestModification
                    if newest > 0 {
                        let deep = Date(timeIntervalSince1970: newest)
                        if deep > cutoff { continue }
                        modified = max(modified ?? deep, deep)
                    }
                    // Second opinion: macOS knows the app somewhere Kipple didn't look (another drive, a custom folder).
                    if installed.asksSystem && InstalledAppIndex.knownToSystem(name) { continue }
                    // The row shows the date once, from `modified` ("changed 29 Jul 2022").
                    // Which part of the Library it's in, so "com.vendor.app" has some context.
                    let place = url.lastPathComponent == "Containers" ? "App container" : url.lastPathComponent
                    items.append(ScanItem(id: kid.path, title: name, subtitle: place, url: kid,
                                          bundleID: name, modified: modified, isSuggested: false))
                }
            }
        }
        return measured(culprit, items: items, denied: false)
    }

    static func measured(_ culprit: Culprit, items: [ScanItem], denied: Bool) -> Resolved {
        if items.isEmpty {
            return Resolved(result: CulpritResult(culprit: culprit, status: denied ? .unreadable : .empty))
        }
        return Resolved(result: CulpritResult(culprit: culprit, status: .found, items: items),
                        toMeasure: Array(items.indices))
    }

    static func finish(_ r: Resolved) -> CulpritResult {
        var result = r.result
        guard result.status == .found else { return result }
        if result.sizeIsKnown {
            result.items = result.items
                .filter { $0.bytes > 0 || $0.placeholderBytes > 0 }
                .sorted { $0.bytes > $1.bytes }
        }
        if result.items.isEmpty {
            // Exists, but macOS kept it private: say so honestly instead of "nothing here".
            result.status = r.unreadableItems.isEmpty ? .empty : .unreadable
        } else if result.sizeIsKnown && result.totalBytes < result.culprit.minimumBytes
                    && result.placeholderBytes == 0 {
            result.status = .empty
        }
        if result.culprit.detector == .cloudStorage {
            for i in result.items.indices {
                let item = result.items[i]
                result.items[i].subtitle = "\(item.bytes.byteString) stored on this Mac · \(item.placeholderBytes.byteString) only in the cloud"
            }
        }
        return result
    }

    // MARK: - Helpers

    static func isExcluded(_ url: URL, culprit: Culprit, home: URL) -> Bool {
        guard !culprit.excludePaths.isEmpty else { return false }
        let parents = Set(PathKey.variants(of: url.deletingLastPathComponent().path).map { $0.lowercased() })
        let name = url.lastPathComponent
        for pattern in culprit.excludePaths {
            let expanded = PathPattern.expandTilde(pattern, home: home)
            let pName = (expanded as NSString).lastPathComponent
            guard PathPattern.matches(pName, name) else { continue }
            let pParents = PathKey.variants(of: (expanded as NSString).deletingLastPathComponent).map { $0.lowercased() }
            if !parents.isDisjoint(with: pParents) { return true }
        }
        return false
    }

    static func modificationDate(_ url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    static func bundleIDGuess(_ name: String) -> String? {
        InstalledAppIndex.looksLikeBundleID(name) ? name : nil
    }

    static func backupItem(_ url: URL) -> ScanItem {
        var title = "Unnamed backup"
        var subtitle: String?
        var date: Date?
        let plist = url.appendingPathComponent("Info.plist")
        if let data = try? Data(contentsOf: plist),
           let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
            title = (dict["Device Name"] as? String) ?? (dict["Display Name"] as? String) ?? title
            date = dict["Last Backup Date"] as? Date
            let product = (dict["Product Name"] as? String) ?? (dict["Product Type"] as? String)
            let when = date.map { "Backed up \($0.formatted(date: .long, time: .omitted))" }
            subtitle = [product, when].compactMap { $0 }.joined(separator: " · ")
        }
        return ScanItem(id: url.path, title: title, subtitle: subtitle, url: url, modified: date, isSuggested: false)
    }

    static func cloudName(_ url: URL) -> String {
        let name = url.lastPathComponent
        if name == "Mobile Documents" { return "iCloud Drive" }
        let known = [("OneDrive", "OneDrive"), ("GoogleDrive", "Google Drive"), ("Dropbox", "Dropbox"),
                     ("Box", "Box"), ("pCloud", "pCloud")]
        for (prefix, label) in known where name.hasPrefix(prefix) {
            let rest = name.dropFirst(prefix.count).trimmingCharacters(in: CharacterSet(charactersIn: "-_ "))
            return rest.isEmpty ? label : "\(label) (\(rest))"
        }
        return name
    }

    // MARK: - Context

    struct BucketJob: Sendable {
        var bucket: ContextBucket
        var roots: [URL]
    }

    /// Media libraries that make macOS ask "Kipple would like to access your Photos / Apple Music library" the moment
    /// they're read. Without Full Disk Access they're left alone: a cleaner shouldn't ask for your photos.
    static func asksForPermission(_ url: URL, env: ScanEnvironment) -> Bool {
        !env.fullDiskAccess && MediaLibrary.isAppManaged(url)
    }

    static func contextBuckets(env: ScanEnvironment) -> [BucketJob] {
        let home = env.home
        var personal = ["Movies", "Music", "Pictures"]
        if env.fullDiskAccess {
            // Without Full Disk Access these three make macOS show a permission prompt each.
            personal = ["Desktop", "Documents", "Downloads"] + personal
        }
        return [
            BucketJob(bucket: ContextBucket(id: "apps", name: "Apps", symbol: "app.badge", bytes: 0),
                      roots: [URL(fileURLWithPath: "/Applications")]),
            BucketJob(bucket: ContextBucket(id: "personal", name: "Your files", symbol: "person.crop.square", bytes: 0,
                                            note: env.fullDiskAccess ? nil : "Desktop, Documents and Downloads are counted once Full Disk Access is on."),
                      roots: personal.map { home.appendingPathComponent($0) }),
        ]
    }
}
