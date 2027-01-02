import Foundation
import Darwin

/// One place the gray "Everything else" is in: its folders, measured one by one.
public struct RestPlace: Sendable, Identifiable, Hashable {
    public enum Kind: String, Sendable, CaseIterable {
        /// Folders in the home folder that aren't Desktop, Documents, Downloads or media: projects, hidden tool folders.
        case home
        /// What apps keep in the user's Library.
        case appData
        /// Mail, Messages and the other areas of the Library that belong to Apple's apps.
        case appleApps
        /// /Users/Shared, where some games and apps keep their files for every account.
        case sharedFolder
        /// Other people's accounts, as far as macOS lets this account look.
        case accounts
        /// The Mac's main Library folder.
        case library
        /// Homebrew and other things installed from Terminal.
        case tools
        /// macOS's working files outside the locked system volume: temporary files, downloaded voices and fonts, updates.
        case system
        /// Other volumes that share this disk's space (another macOS, a volume for code).
        case volumes
    }

    public struct Part: Sendable, Hashable {
        public var name: String
        public var url: URL
        public var bytes: Int64

        public init(name: String, url: URL, bytes: Int64) {
            self.name = name
            self.url = url
            self.bytes = bytes
        }
    }

    public var kind: Kind
    /// Biggest first, none of them empty.
    public var parts: [Part]

    public init(kind: Kind, parts: [Part]) {
        self.kind = kind
        self.parts = parts.filter { $0.bytes > 0 }
            .sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.url.path < $1.url.path }
    }

    public var id: String { kind.rawValue }
    public var bytes: Int64 { parts.reduce(Int64(0)) { $0 + $1.bytes } }

    public var name: String {
        switch kind {
        case .home: "Other folders in your home"
        case .appData: "App data"
        case .appleApps: "Apple's apps"
        case .sharedFolder: "Shared folder"
        case .accounts: "Other accounts"
        case .library: "Files shared by apps"
        case .tools: "Homebrew and other tools"
        case .system: "macOS working files"
        case .volumes: "Other volumes on this disk"
        }
    }

    public var symbol: String {
        switch kind {
        case .home: "house.fill"
        case .appData: "shippingbox.fill"
        case .appleApps: "envelope.fill"
        case .sharedFolder: "person.2.fill"
        case .accounts: "person.crop.circle.fill"
        case .library: "books.vertical.fill"
        case .tools: "terminal.fill"
        case .system: "gearshape.2.fill"
        case .volumes: "internaldrive.fill"
        }
    }

    /// What it is, in a few words.
    public var summary: String {
        switch kind {
        case .home: "projects, tools and hidden folders"
        case .appData: "what your apps keep in your Library"
        case .appleApps: "Mail, Messages and others"
        case .sharedFolder: "for every account on this Mac"
        case .accounts: "the part macOS lets you see"
        case .library: "in the Mac's main Library folder"
        case .tools: "installed from Terminal"
        case .system: "temporary files, updates, voices and fonts"
        case .volumes: "they share this disk's space"
        }
    }

    /// Parts smaller than this aren't named one by one.
    public static let namedPartBytes: Int64 = 1_000_000_000

    /// "Steam 42 GB, Epic Games 18 GB": the biggest parts by name, or what the place is when nothing in it is big.
    public var detail: String {
        let big = parts.prefix(3).filter { $0.bytes >= Self.namedPartBytes }
        guard !big.isEmpty else { return summary }
        return big.map { "\($0.name) \($0.bytes.byteString)" }.joined(separator: ", ")
    }

    /// The same place without what's explained somewhere else (AI analysis's answers), so nothing counts twice.
    public func subtracting(_ explained: [(path: String, bytes: Int64)]) -> RestPlace {
        guard !explained.isEmpty else { return self }
        var out = parts
        for (path, bytes) in explained {
            guard let i = out.firstIndex(where: { path == $0.url.path || path.hasPrefix($0.url.path + "/") }) else { continue }
            out[i].bytes = max(0, out[i].bytes - bytes)
        }
        return RestPlace(kind: kind, parts: out)
    }
}

/// What `RestFinder` found.
public struct RestFindings: Sendable, Equatable {
    /// Biggest first.
    public var places: [RestPlace]
    /// Other people's accounts on this Mac. macOS keeps most of what's in them private, whatever the user allows.
    public var otherAccounts: Int

    public init(places: [RestPlace], otherAccounts: Int = 0) {
        self.places = places.filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes }
        self.otherAccounts = otherAccounts
    }
}

/// Says where the gray "Everything else" is. `DiskScanner` measures what's on Kipple's list, apps and the user's own
/// files; `UnknownSpaceFinder` lists big folders it could ask AI about, in the home folder only. Everything in between
/// used to be one number without a place: a Mac could show 300 GB of it and not a word about where.
///
/// Read-only and local: it looks at sizes and never opens a file. It follows the scanner's rules (no symlinks, never
/// off this disk, nothing downloaded from the cloud) and leaves out every item of the report, so nothing counts twice.
/// Only with Full Disk Access: without it that space is "Private folders", and the answer is to let Kipple look.
public struct RestFinder: Sendable {
    public let home: URL
    public let report: ScanReport
    /// The top of the disk, and whether to ask about its other volumes. Tests use a throwaway folder.
    let root: URL
    let asksVolumes: Bool

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser, report: ScanReport) {
        self.init(home: home, report: report, root: URL(fileURLWithPath: "/", isDirectory: true), asksVolumes: true)
    }

    init(home: URL, report: ScanReport, root: URL, asksVolumes: Bool) {
        self.home = home
        self.report = report
        self.root = root
        self.asksVolumes = asksVolumes
    }

    struct Job: Sendable {
        var kind: RestPlace.Kind
        var name: String
        var url: URL
        var excluding: Set<String>
    }

    public func find(progress: ScanProgress = ScanProgress()) async throws -> RestFindings {
        guard report.fullDiskAccess else { return RestFindings(places: []) }
        let counted = countedPaths()
        let list = jobs(counted: counted)
        try Task.checkCancellation()
        let sizes = try await measure(list, progress: progress)
        var parts: [RestPlace.Kind: [RestPlace.Part]] = [:]
        for (job, bytes) in zip(list, sizes) where bytes > 0 {
            parts[job.kind, default: []].append(RestPlace.Part(name: job.name, url: job.url, bytes: bytes))
        }
        if asksVolumes {
            for volume in DiskInfo.neighborVolumes() where !counted.contains(volume.path) {
                let url = URL(fileURLWithPath: volume.path, isDirectory: true)
                // macOS's own small volumes (startup files, updates) belong to its working files.
                let isApples = volume.path.hasPrefix("/System/Volumes/")
                let name = volume.path == "/System/Volumes/Preboot" ? "Startup files" : url.lastPathComponent
                parts[isApples ? .system : .volumes, default: []]
                    .append(RestPlace.Part(name: name, url: url, bytes: volume.bytes))
            }
        }
        return RestFindings(places: parts.map { RestPlace(kind: $0.key, parts: $0.value) },
                            otherAccounts: otherAccounts().count)
    }

    // MARK: - What's left out

    /// Every folder the report already counts, in every spelling. AI analysis's answers don't count here: they're
    /// taken off afterward (`RestPlace.subtracting`), because they come and go without a new scan.
    func countedPaths() -> Set<String> {
        var out = Set<String>()
        for result in report.found where result.sizeIsKnown && result.culprit.category != .aiAnalysis {
            for item in result.items {
                if let url = item.url { out.formUnion(PathKey.variants(of: url.path)) }
            }
            // Simulator runtimes have no path of their own; this is where Xcode keeps them.
            if result.culprit.detector == .simulatorRuntimes {
                out.formUnion(PathKey.variants(of: place("Library/Developer/CoreSimulator").path))
                for folder in PathPattern.children(of: place("System/Library/AssetsV2")).urls
                where folder.lastPathComponent.contains("SimulatorRuntime") {
                    out.formUnion(PathKey.variants(of: folder.path))
                }
            }
        }
        return out
    }

    private func place(_ path: String) -> URL { root.appendingPathComponent(path, isDirectory: true) }

    // MARK: - Where to look

    /// Counted by the scan as "Your files" (`DiskScanner.contextBuckets`), or as the Trash.
    static let countedHomeFolders: Set<String> = [
        "desktop", "documents", "downloads", "movies", "music", "pictures", ".trash", "library",
    ]
    /// Opened one level further: their children have the names people know.
    static let openedLibraryFolders: Set<String> = ["application support", "containers", "group containers", "developer"]
    /// The top folders of the data volume that are also at the top of the disk, so they're looked at there.
    static let mirroredFolders: Set<String> = [
        "applications", "library", "users", "opt", "private", "usr", "system", "volumes", "cores", "home", "mnt", "nix",
        "tmp", "var", "etc", "bin", "sbin", "dev",
    ]
    static let systemNames = [
        "folders": "Temporary files", "db": "System databases", "tmp": "Temporary files", "log": "System logs",
        "AssetsV2": "Voices, fonts and models",
    ]

    func jobs(counted: Set<String>) -> [Job] {
        var out: [Job] = []
        func add(_ kind: RestPlace.Kind, _ url: URL, name: String? = nil) {
            guard !counted.contains(url.path), !Self.isSymlink(url) else { return }
            out.append(Job(kind: kind, name: name ?? url.lastPathComponent, url: url,
                           excluding: DiskScanner.nested(in: url.path, from: counted)))
        }
        func children(_ url: URL, except names: Set<String> = []) -> [URL] {
            guard !Self.isSymlink(url) else { return [] }
            return PathPattern.children(of: url).urls.filter { !names.contains($0.lastPathComponent.lowercased()) }
        }

        // The home folder, and the Library inside it.
        for child in children(home, except: Self.countedHomeFolders) { add(.home, child) }
        let rules = UnknownSpaceFinder.GuardRules(home: home)
        func addLibrary(_ folder: URL) {
            let parent = PathGuard.components(PathGuard.canonicalPath(folder.path))
            for child in children(folder) {
                if folder.lastPathComponent == "Library",
                   Self.openedLibraryFolders.contains(child.lastPathComponent.lowercased()) {
                    addLibrary(child)
                } else {
                    add(rules.isProtected(parent + [child.lastPathComponent]) ? .appleApps : .appData, child)
                }
            }
        }
        addLibrary(home.appendingPathComponent("Library", isDirectory: true))

        // Everyone's: the shared folder, other accounts, the main Library.
        for child in children(place("Users/Shared")) { add(.sharedFolder, child) }
        for account in otherAccounts() { add(.accounts, account) }
        for child in children(place("Library")) {
            if Self.openedLibraryFolders.contains(child.lastPathComponent.lowercased()) {
                for inner in children(child) { add(.library, inner) }
            } else {
                add(.library, child)
            }
        }

        // Tools installed from Terminal.
        for child in children(place("opt")) { add(.tools, child) }
        add(.tools, place("usr/local"), name: "/usr/local")

        // macOS's working files. Swap has its own volume, and its own row in the list.
        for child in children(place("private/var"), except: ["vm"]) {
            add(.system, child, name: Self.systemNames[child.lastPathComponent])
        }
        add(.system, place("private/tmp"), name: Self.systemNames["tmp"])
        add(.system, place("cores"), name: "Crash dumps")
        add(.system, place("System/Library/AssetsV2"), name: Self.systemNames["AssetsV2"])
        // What else sits at the top of the data volume: a macOS update that was downloaded, folders moved by one.
        for child in children(place("System/Volumes/Data"), except: Self.mirroredFolders) { add(.system, child) }
        return out
    }

    /// The home folders of other people on this Mac.
    func otherAccounts() -> [URL] {
        let mine = PathKey.variants(of: home.path)
        return PathPattern.children(of: place("Users")).urls.filter { url in
            let name = url.lastPathComponent
            guard !name.hasPrefix("."), !["shared", "guest"].contains(name.lowercased()) else { return false }
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            return values?.isDirectory == true && values?.isSymbolicLink != true
                && PathKey.variants(of: url.path).isDisjoint(with: mine)
        }
    }

    static func isSymlink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true
    }

    // MARK: - Measuring

    /// Bounded concurrency, in the order of `jobs`. The same shape as `UnknownSpaceFinder.measure`.
    func measure(_ jobs: [Job], progress: ScanProgress) async throws -> [Int64] {
        guard !jobs.isEmpty else { return [] }
        progress.addJobs(jobs.count)
        let width = max(2, ProcessInfo.processInfo.activeProcessorCount - 2)
        let sizes = try await withThrowingTaskGroup(of: (Int, Int64).self, returning: [Int64].self) { group in
            var out = [Int64](repeating: 0, count: jobs.count)
            var next = 0
            func enqueue(_ i: Int) {
                let job = jobs[i]
                group.addTask {
                    let m = SizeMeasurer.measure(job.url, excluding: job.excluding, progress: progress)
                    progress.completeJob(name: job.name)
                    return (i, m.allocatedBytes)
                }
            }
            while next < min(width, jobs.count) { enqueue(next); next += 1 }
            while let finished = try await group.next() {
                out[finished.0] = finished.1
                try Task.checkCancellation()
                if next < jobs.count { enqueue(next); next += 1 }
            }
            return out
        }
        try Task.checkCancellation()
        return sizes
    }
}

extension DiskInfo {
    /// The other mounted volumes in the startup disk's APFS container, with what each one uses. Volumes of a container
    /// share its space, so they're part of what's used although none of their files are on this one.
    static func neighborVolumes() -> [(path: String, bytes: Int64)] {
        let count = getfsstat(nil, 0, MNT_NOWAIT)
        guard count > 0 else { return [] }
        var list: [statfs] = Array(repeating: statfs(), count: Int(count))
        let got = getfsstat(&list, Int32(MemoryLayout<statfs>.stride * list.count), MNT_NOWAIT)
        guard got > 0 else { return [] }
        let mounts = list.prefix(Int(got)).map { volume in
            (path: text(volume.f_mntonname), container: container(ofDevice: text(volume.f_mntfromname)))
        }
        guard let mine = mounts.first(where: { $0.path == "/" })?.container else { return [] }
        return mounts.compactMap { mount in
            guard mount.container == mine, mount.path != "/", mount.path != "/System/Volumes/Data",
                  let used = volumeSpaceUsed(mount.path) else { return nil }
            return (path: mount.path, bytes: used)
        }
    }

    /// "/dev/disk3s1s1" → "3". Nil for anything that isn't a disk (network shares, snapshots).
    static func container(ofDevice device: String) -> String? {
        let prefix = "/dev/disk"
        guard device.hasPrefix(prefix) else { return nil }
        let digits = device.dropFirst(prefix.count).prefix(while: { $0.isNumber })
        return digits.isEmpty ? nil : String(digits)
    }

    private static func text<T>(_ buffer: T) -> String {
        withUnsafeBytes(of: buffer) { String(decoding: $0.prefix(while: { $0 != 0 }), as: UTF8.self) }
    }
}
