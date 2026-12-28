import Foundation
import Darwin

/// A big folder Kipple doesn't recognize (or a set of look-alike folders in one place), to ask the AI about.
public struct SpaceCandidate: Codable, Sendable, Identifiable, Hashable {
    public enum Kind: String, Codable, Sendable {
        case folder, group
    }

    /// "c1"…"c20", biggest first.
    public var id: String
    public var kind: Kind
    /// The folder (folder) or the parent of the members (group).
    public var url: URL
    /// folder: [url]; group: the matching children, biggest first.
    public var members: [URL]
    /// group: "bundle-*".
    public var pattern: String?
    public var bytes: Int64
    public var newestModification: Date?
    /// The size of each member, in the order of `members` (so a group can shrink exactly as members are cleaned).
    /// Empty when unknown: records saved before this existed still decode.
    public var memberBytes: [Int64]
    /// Which folder each member was (`FolderWalk.identity`), in the order of `members`: an answer never carries over
    /// to a folder that was made again, or swapped, under the same name. Empty when unknown.
    public var memberIdentities: [String]

    public init(id: String, kind: Kind, url: URL, members: [URL], pattern: String? = nil, bytes: Int64,
                newestModification: Date? = nil, memberBytes: [Int64] = [], memberIdentities: [String] = []) {
        self.id = id
        self.kind = kind
        self.url = url
        self.members = members
        self.pattern = pattern
        self.bytes = bytes
        self.newestModification = newestModification
        self.memberBytes = memberBytes
        self.memberIdentities = memberIdentities
    }

    enum CodingKeys: String, CodingKey {
        case id, kind, url, members, pattern, bytes, newestModification, memberBytes, memberIdentities
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        kind = try c.decode(Kind.self, forKey: .kind)
        url = try c.decode(URL.self, forKey: .url)
        members = try c.decode([URL].self, forKey: .members)
        pattern = try c.decodeIfPresent(String.self, forKey: .pattern)
        bytes = try c.decode(Int64.self, forKey: .bytes)
        newestModification = try c.decodeIfPresent(Date.self, forKey: .newestModification)
        memberBytes = try c.decodeIfPresent([Int64].self, forKey: .memberBytes) ?? []
        memberIdentities = try c.decodeIfPresent([String].self, forKey: .memberIdentities) ?? []
    }

    /// The size of one member, when known.
    public func bytes(ofMember url: URL) -> Int64? {
        guard memberBytes.count == members.count, let index = members.firstIndex(of: url) else { return nil }
        return memberBytes[index]
    }

    /// Identities for `members`: "" for one that vanished meanwhile.
    static func identities(of members: [URL]) -> [String] { members.map { FolderWalk.identity($0) ?? "" } }
}

/// Finds the big folders the catalog and the current report don't explain. Local, read-only, never follows
/// symlinks, never makes macOS ask for permission (the same rules as `DiskScanner`), cancellable.
///
/// 1. Roots: the children of the home folder (except ~/Library, which is only looked at through the next ones),
///    the children of ~/Library/Application Support and, with Full Disk Access, of ~/Library/Containers and
///    ~/Library/Group Containers. Without Full Disk Access, Desktop, Documents, Downloads and media libraries are
///    never opened.
/// 2. Excluded (and subtracted from every size): what catalog culprits claim, every item of the current report,
///    protected areas, ~/.Trash and Kipple's own folder.
/// 3. Drill down from each root of at least `minimumBytes`: a folder whose biggest child holds 70% or more of it
///    (and is itself at least `minimumBytes`) is replaced by that child. Otherwise children whose names share a
///    pattern (`groupPatterns`: at least 3 together of at least `minimumBytes`) and that look alike inside
///    (`lookAlikes`) become one group candidate, other big children are looked at the same way in turn, and what
///    remains of the folder is not a candidate. A
///    folder with neither is a candidate itself. At most 8 levels below a root; app bundles and other packages
///    are never opened (they are candidates whole).
/// 4. Folders PathGuard always refuses (protected areas, Documents and the like themselves, anything containing
///    them) are never candidates, but their children can be.
/// 5. Up to 20 candidates, biggest first, each at least `minimumBytes`.
public struct UnknownSpaceFinder: Sendable {
    public static let defaultMinimumBytes: Int64 = 1_000_000_000
    public static let maxCandidates = 20
    /// Levels below a root that drilling down may go.
    public static let maxDepth = 8
    /// The biggest child replaces its folder when it holds at least this share of it.
    public static let dominantShare = 0.7
    /// Members a group needs.
    public static let minimumGroupMembers = 3

    public let home: URL
    public let catalog: CulpritCatalog
    public let report: ScanReport?
    public let fullDiskAccess: Bool
    public let minimumBytes: Int64

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser, catalog: CulpritCatalog,
                report: ScanReport?, fullDiskAccess: Bool, minimumBytes: Int64 = defaultMinimumBytes) {
        self.home = home
        self.catalog = catalog
        self.report = report
        self.fullDiskAccess = fullDiskAccess
        self.minimumBytes = minimumBytes
    }

    /// One measured file or folder.
    struct Node: Sendable {
        var url: URL
        var bytes: Int64 = 0
        var newest: TimeInterval = 0
        var isDirectory: Bool
        /// App bundles, libraries and other packages: measured and offered whole, never opened.
        var isPackage: Bool
        /// False for what PathGuard would always refuse: such a folder is never a candidate (its children can be).
        var eligible: Bool
    }

    struct MeasureJob: Sendable {
        var url: URL
        var excluding: Set<String>
    }

    public func find(progress: ScanProgress = ScanProgress()) async throws -> [SpaceCandidate] {
        progress.setCurrent("Looking for big folders…")
        let excluded = excludedPaths()
        let rules = GuardRules(home: home)
        try Task.checkCancellation()

        // Roots, measured in one go.
        let rootNodes = rootURLs(excluded: excluded, rules: rules).compactMap { node(for: $0, rules: rules) }
        var measuredRoots = try await measure(rootNodes, excluded: excluded, progress: progress)
        measuredRoots.removeAll { $0.bytes < minimumBytes }

        var found: [SpaceCandidate] = []
        var frontier = measuredRoots
        var depth = 0
        while !frontier.isEmpty {
            try Task.checkCancellation()
            var toOpen: [Node] = []
            for folder in frontier {
                if folder.isDirectory && !folder.isPackage && depth < Self.maxDepth {
                    toOpen.append(folder)
                } else {
                    emit(folder, into: &found)
                }
            }
            // All children of this level, measured together (bounded concurrency).
            var childLists: [[Node]] = []
            for folder in toOpen {
                childLists.append(children(of: folder.url, excluded: excluded, rules: rules).compactMap { node(for: $0, rules: rules) })
            }
            let measured = try await measure(childLists.flatMap { $0 }, excluded: excluded, progress: progress)
            var next: [Node] = []
            var offset = 0
            for (index, folder) in toOpen.enumerated() {
                let count = childLists[index].count
                let kids = Array(measured[offset..<(offset + count)])
                offset += count
                next += decide(folder, children: kids, found: &found)
            }
            frontier = next
            depth += 1
        }
        try Task.checkCancellation()
        return Self.finish(found, limit: Self.maxCandidates, minimumBytes: minimumBytes)
    }

    // MARK: - Deciding

    /// What happens to one opened folder: the dominant child replaces it, or groups and big children come out of it,
    /// or (with neither) it is a candidate itself. Returns the folders to open next.
    func decide(_ folder: Node, children kids: [Node], found: inout [SpaceCandidate]) -> [Node] {
        let sorted = kids.filter { $0.bytes > 0 }.sorted(by: Self.biggestFirst)
        if let top = sorted.first, top.bytes >= minimumBytes,
           Double(top.bytes) >= Self.dominantShare * Double(folder.bytes) {
            return [top]
        }
        let patterns = Self.groupPatterns(
            sorted.filter(\.eligible).map { (name: $0.url.lastPathComponent, bytes: $0.bytes) },
            minimumBytes: minimumBytes
        )
        var grouped = Set<String>()
        for pattern in patterns {
            let names = Set(pattern.names)
            // One answer and one tick for a whole group: only for folders that hold the same kind of thing. The
            // others of that name are looked at one by one.
            let named = sorted.filter {
                names.contains($0.url.lastPathComponent) && PrivatePlaces.name(for: $0.url, home: home) == nil
            }
            for members in Self.lookAlikes(named) {
                let bytes = members.reduce(Int64(0)) { $0 + $1.bytes }
                guard members.count >= Self.minimumGroupMembers, bytes >= minimumBytes else { continue }
                grouped.formUnion(members.map(\.url.path))
                let newest = members.map(\.newest).max() ?? 0
                let urls = members.map(\.url)
                found.append(SpaceCandidate(
                    id: "", kind: .group, url: folder.url, members: urls, pattern: pattern.pattern, bytes: bytes,
                    newestModification: newest > 0 ? Date(timeIntervalSince1970: newest) : nil,
                    memberBytes: members.map(\.bytes), memberIdentities: SpaceCandidate.identities(of: urls)
                ))
            }
        }
        let big = sorted.filter { !grouped.contains($0.url.path) && $0.bytes >= minimumBytes }
        if grouped.isEmpty && big.isEmpty { emit(folder, into: &found) }
        return big
    }

    func emit(_ node: Node, into found: inout [SpaceCandidate]) {
        guard node.eligible, node.bytes >= minimumBytes else { return }
        found.append(SpaceCandidate(
            id: "", kind: .folder, url: node.url, members: [node.url], bytes: node.bytes,
            newestModification: node.newest > 0 ? Date(timeIntervalSince1970: node.newest) : nil,
            memberBytes: [node.bytes], memberIdentities: SpaceCandidate.identities(of: [node.url])
        ))
    }

    // MARK: - Alike inside

    /// Splits same-named things into sets that look alike inside, compared by the names at their top level with the
    /// biggest one of each set. Files (a pattern already means the same type) and folders are never in one set.
    static func lookAlikes(_ nodes: [Node]) -> [[Node]] {
        let files = nodes.filter { !$0.isDirectory }
        var sets: [(look: Look, members: [Node])] = []
        for folder in nodes.filter(\.isDirectory) {
            let look = Look(folder.url)
            if let index = sets.firstIndex(where: { $0.look.isLike(look) }) {
                sets[index].members.append(folder)
            } else {
                sets.append((look, [folder]))
            }
        }
        return (files.isEmpty ? [] : [files]) + sets.map { $0.members }
    }

    /// What a folder looks like from its own list of names: numbers and hashes in them don't count.
    struct Look: Equatable {
        var names: Set<String>
        /// The file types, when it holds only files.
        var types: Set<String>?
        static let maxNames = 200

        init(names: Set<String>, types: Set<String>?) {
            self.names = names
            self.types = types
        }

        init(_ folder: URL) {
            let children = PathPattern.children(of: folder).urls.prefix(Self.maxNames)
            var types: Set<String>? = []
            for child in children {
                if child.hasDirectoryPath { types = nil; break }
                types?.insert(child.pathExtension.lowercased())
            }
            self.init(names: Set(children.map { Self.folded($0.lastPathComponent) }), types: types)
        }

        /// At least half of all names in common, or both nothing but files of the same types.
        func isLike(_ other: Look) -> Bool {
            if names.isEmpty || other.names.isEmpty { return names.isEmpty && other.names.isEmpty }
            let common = names.intersection(other.names).count
            if Double(common) >= 0.5 * Double(names.union(other.names).count) { return true }
            guard let types, let otherTypes = other.types else { return false }
            return types == otherTypes
        }

        /// "129.bundle.js" → "#.bundle.js", "main.3fa9c1d2.css" → "main.#.css".
        static func folded(_ name: String) -> String {
            var out = ""
            var word = ""
            func flush() {
                guard !word.isEmpty else { return }
                let hasDigit = word.contains { $0.isASCII && $0.isNumber }
                if hasDigit && word.count >= 6 && word.allSatisfy(\.isHexDigit) {
                    out += "#"
                } else if hasDigit {
                    var inDigits = false
                    for ch in word {
                        let digit = ch.isASCII && ch.isNumber
                        if digit { if !inDigits { out += "#" } } else { out.append(ch) }
                        inDigits = digit
                    }
                } else {
                    out += word
                }
                word = ""
            }
            for ch in name.lowercased() {
                if ch.isLetter || ch.isNumber { word.append(ch) } else { flush(); out.append(ch) }
            }
            flush()
            return out
        }
    }

    /// Biggest first, ties by path, so the same disk always gives the same list.
    static func finish(_ found: [SpaceCandidate], limit: Int, minimumBytes: Int64) -> [SpaceCandidate] {
        let sorted = found
            .filter { $0.bytes >= minimumBytes }
            .sorted { a, b in
                if a.bytes != b.bytes { return a.bytes > b.bytes }
                if a.url.path != b.url.path { return a.url.path < b.url.path }
                return (a.pattern ?? "") < (b.pattern ?? "")
            }
            .prefix(limit)
        return sorted.enumerated().map { index, candidate in
            var c = candidate
            c.id = "c\(index + 1)"
            return c
        }
    }

    static func biggestFirst(_ a: Node, _ b: Node) -> Bool {
        a.bytes != b.bytes ? a.bytes > b.bytes : a.url.lastPathComponent < b.url.lastPathComponent
    }

    // MARK: - Name patterns

    public struct NamePattern: Sendable, Equatable {
        /// What the user and the AI see: "bundle-*", "app-*", "*.mp4".
        public var pattern: String
        /// The member names, biggest first.
        public var names: [String]
        public var bytes: Int64
    }

    /// Groups of look-alike names, two passes, both deterministic:
    ///
    /// 1. Same name once every run of digits is ignored: "app-1.42.3" and "app-1.42.4" → "app-*",
    ///    "frame0001.png" → "frame*.png", "2026-11-20 21-15-36.mp4" → "YYYY-MM-DD*.mp4".
    /// 2. For the names left over, the same first word and the separator after it: "bundle-air-ep01" and
    ///    "bundle-wood" → "bundle-*".
    ///
    /// Extensions count ("clip-1.mp4" and "clip-2.mov" don't match), case doesn't. A pattern needs at least
    /// `minimumGroupMembers` names that together are at least `minimumBytes`. Biggest group first.
    public static func groupPatterns(_ entries: [(name: String, bytes: Int64)], minimumBytes: Int64) -> [NamePattern] {
        var out: [NamePattern] = []
        var used = Set<String>()
        for pass in 1...2 {
            var buckets: [String: [(name: String, bytes: Int64)]] = [:]
            var labels: [String: String] = [:]
            var order: [String] = []
            for entry in entries where !used.contains(entry.name) {
                guard let found = pass == 1 ? digitPattern(entry.name) : wordPattern(entry.name) else { continue }
                if buckets[found.key] == nil { order.append(found.key); labels[found.key] = found.label }
                buckets[found.key, default: []].append(entry)
            }
            for key in order {
                guard let members = buckets[key], members.count >= minimumGroupMembers else { continue }
                let total = members.reduce(Int64(0)) { $0 + $1.bytes }
                guard total >= minimumBytes else { continue }
                let names = members.sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.name < $1.name }.map { $0.name }
                used.formUnion(names)
                out.append(NamePattern(pattern: labels[key] ?? "*", names: names, bytes: total))
            }
        }
        return out.sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.pattern < $1.pattern }
    }

    /// "clip.mp4" → ("clip", ".mp4"). Only a short extension with a letter in it counts ("app-1.42.3" has none).
    static func splitExtension(_ name: String) -> (stem: String, ext: String) {
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return (name, "") }
        let ext = name[name.index(after: dot)...]
        guard (1...5).contains(ext.count),
              ext.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }),
              ext.contains(where: \.isLetter) else { return (name, "") }
        return (String(name[..<dot]), "." + ext)
    }

    /// Pass 1: digits ignored. Nil for names without digits.
    static func digitPattern(_ name: String) -> (key: String, label: String)? {
        let (stem, ext) = splitExtension(name)
        guard stem.contains(where: { $0.isASCII && $0.isNumber }) else { return nil }
        var key = ""
        var inDigits = false
        for ch in stem {
            if ch.isASCII && ch.isNumber {
                if !inDigits { key.append("#") }
                inDigits = true
            } else {
                key.append(ch)
                inDigits = false
            }
        }
        let label: String
        if stem.range(of: #"^[0-9]{4}-[0-9]{2}-[0-9]{2}"#, options: .regularExpression) != nil {
            label = "YYYY-MM-DD*" + ext
        } else {
            // Every digit run becomes *, and stars with only separators between them become one.
            var l = key.replacingOccurrences(of: "#", with: "*")
            l = l.replacingOccurrences(of: #"\*([-_. :]*\*)+"#, with: "*", options: .regularExpression)
            label = l + ext
        }
        return (key.lowercased() + "|" + ext.lowercased(), label)
    }

    /// Pass 2: the first word and the separator after it. Nil when nothing follows, or the name doesn't start
    /// with a letter.
    static func wordPattern(_ name: String) -> (key: String, label: String)? {
        let (stem, ext) = splitExtension(name)
        guard let first = stem.first, first.isLetter else { return nil }
        let word = stem.prefix { $0.isLetter }
        let rest = stem.dropFirst(word.count)
        guard let separator = rest.first, "-_. ".contains(separator), rest.count > 1 else { return nil }
        let prefix = String(word) + String(separator)
        return (prefix.lowercased() + "|" + ext.lowercased(), prefix + "*" + ext)
    }

    // MARK: - Where to look

    func rootURLs(excluded: Set<String>, rules: GuardRules) -> [URL] {
        var parents: [(URL, skipLibrary: Bool)] = [(home, true)]
        let library = home.appendingPathComponent("Library", isDirectory: true)
        parents.append((library.appendingPathComponent("Application Support", isDirectory: true), false))
        if fullDiskAccess {
            // Other apps' containers make macOS ask for permission without Full Disk Access.
            parents.append((library.appendingPathComponent("Containers", isDirectory: true), false))
            parents.append((library.appendingPathComponent("Group Containers", isDirectory: true), false))
        }
        var out: [URL] = []
        for (parent, skipLibrary) in parents {
            for child in children(of: parent, excluded: excluded, rules: rules)
            where !(skipLibrary && child.lastPathComponent.caseInsensitiveCompare("Library") == .orderedSame) {
                out.append(child)
            }
        }
        return out
    }

    /// Children worth measuring: no symlinks, nothing excluded, nothing that would make macOS ask, nothing
    /// protected (never opened at all).
    func children(of url: URL, excluded: Set<String>, rules: GuardRules) -> [URL] {
        let parent = PathGuard.components(PathGuard.canonicalPath(url.path))
        return PathPattern.children(of: url).urls.filter { child in
            !excluded.contains(child.path)
                && !asksForPermission(child)
                && !rules.isProtected(parent + [child.lastPathComponent])
        }
    }

    /// The same rules as `DiskScanner`: without Full Disk Access, Desktop, Documents and Downloads, and the media
    /// libraries, are never opened (macOS would show a permission prompt).
    func asksForPermission(_ url: URL) -> Bool {
        guard !fullDiskAccess else { return false }
        if MediaLibrary.isAppManaged(url) { return true }
        guard ["desktop", "documents", "downloads"].contains(url.lastPathComponent.lowercased()) else { return false }
        let parent = url.deletingLastPathComponent().standardizedFileURL.path
        let homePath = home.standardizedFileURL.path
        return parent == homePath || PathKey.variants(of: parent).contains(homePath)
    }

    /// A node for a listed child, or nil for symlinks and things that vanished.
    func node(for url: URL, rules: GuardRules) -> Node? {
        guard let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey, .isPackageKey]),
              values.isSymbolicLink != true else { return nil }
        let isDirectory = values.isDirectory == true
        let isPackage = isDirectory && (values.isPackage == true || Self.packageExtensions.contains(url.pathExtension.lowercased()))
        return Node(url: url, isDirectory: isDirectory, isPackage: isPackage,
                    eligible: !rules.alwaysDenied(url))
    }

    /// Folders that are measured and offered whole: opening them would offer parts of an app or a library.
    static let packageExtensions: Set<String> = [
        "app", "bundle", "framework", "plugin", "kext", "photoslibrary", "photolibrary", "musiclibrary", "tvlibrary",
        "imovielibrary", "fcpbundle", "logicx", "band", "pvm", "vmwarevm", "utm", "sparsebundle", "xcarchive",
        "xcodeproj", "xcworkspace", "playground", "lrlibrary", "lrdata",
    ]

    // MARK: - Exclusions

    /// Every path left out: catalog claims, report items (not earlier AI findings: those are asked about again),
    /// protected areas in the home folder, ~/.Trash and Kipple's own folder. In every spelling macOS may use.
    func excludedPaths() -> Set<String> {
        var paths = DiskScanner.claimedRoots(of: catalog, home: home, fullDiskAccess: fullDiskAccess)
        func add(_ path: String) { paths.formUnion(PathKey.variants(of: path)) }
        for result in report?.results ?? [] where result.culprit.category != .aiAnalysis {
            for item in result.items {
                if let url = item.url { add(url.path) }
            }
        }
        for pattern in PathGuard.protectedPatterns where pattern.hasPrefix("~/") {
            // Listing Containers for a glob would itself make macOS ask without Full Disk Access.
            if !fullDiskAccess && PathPattern.hasGlob(pattern) && pattern.contains("Containers") { continue }
            for path in PathPattern.claimedPaths(pattern, home: home) { add(path) }
        }
        add(home.appendingPathComponent(".Trash").path)
        add(home.appendingPathComponent("Library/Application Support/Kipple").path)
        add(AppPaths.supportDirectory.path)
        return paths
    }

    /// PathGuard's fixed rules, canonicalized once (a folder can have many thousands of children).
    struct GuardRules: Sendable {
        let protected: [[String]]
        let exceptions: [[String]]
        let never: [[String]]

        init(home: URL) {
            func canon(_ p: String) -> [String] {
                PathGuard.canonicalPatternComponents(PathPattern.expandTilde(p, home: home))
            }
            protected = PathGuard.protectedPatterns.map(canon)
            exceptions = PathGuard.exceptionPatterns.map(canon)
            never = PathGuard.neverTrash.map(canon)
        }

        /// `PathGuard.isAlwaysProtected`, for canonical components.
        func isProtected(_ comps: [String]) -> Bool {
            if comps.contains(where: { $0.lowercased().hasSuffix(".photoslibrary") }) { return true }
            if exceptions.contains(where: { PathGuard.prefixMatches(pattern: $0, path: comps) }) { return false }
            return protected.contains { PathGuard.prefixMatches(pattern: $0, path: comps) }
        }

        /// Would PathGuard refuse this path whatever the culprit? Protected areas, the never-trash folders
        /// themselves and anything containing one, paths too close to the top of the disk.
        func alwaysDenied(_ url: URL) -> Bool {
            let comps = PathGuard.canonicalComponents(ofItemAt: url.path)
            guard comps.count >= 2 else { return true }
            if isProtected(comps) { return true }
            return never.contains { $0.count >= comps.count && PathGuard.equalPrefix(comps, of: $0) }
        }
    }

    // MARK: - Measuring

    /// Measures nodes with bounded concurrency, subtracting everything excluded inside each one (and, without
    /// Full Disk Access, the media libraries right inside it). Same shape as `DiskScanner.scan`.
    func measure(_ nodes: [Node], excluded: Set<String>, progress: ScanProgress) async throws -> [Node] {
        guard !nodes.isEmpty else { return [] }
        let jobs = nodes.map { node -> MeasureJob in
            var excluding = DiskScanner.nested(in: node.url.path, from: excluded)
            if !fullDiskAccess && node.isDirectory {
                for child in PathPattern.children(of: node.url).urls where MediaLibrary.isAppManaged(child) {
                    excluding.insert(child.path)
                }
            }
            return MeasureJob(url: node.url, excluding: excluding)
        }
        progress.addJobs(jobs.count)
        let width = max(2, ProcessInfo.processInfo.activeProcessorCount - 2)
        let allJobs = jobs
        let measurements = try await withThrowingTaskGroup(
            of: (Int, SizeMeasurement).self, returning: [SizeMeasurement].self
        ) { group in
            var out = [SizeMeasurement](repeating: SizeMeasurement(), count: allJobs.count)
            var next = 0
            func enqueue(_ i: Int) {
                let job = allJobs[i]
                // No fixed priority: the tasks inherit the caller's (the app runs this in a low-priority task).
                group.addTask {
                    let m = SizeMeasurer.measure(job.url, excluding: job.excluding, progress: progress)
                    progress.completeJob(name: job.url.lastPathComponent)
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
        return zip(nodes, measurements).map { node, m in
            var n = node
            n.bytes = m.allocatedBytes
            n.newest = m.newestModification
            if !n.isDirectory, n.newest == 0,
               let date = try? n.url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate {
                n.newest = date.timeIntervalSince1970
            }
            return n
        }
    }
}
