import Foundation
import Darwin

/// A place on the disk outside apps, the user's own files and Kipple's list, with the folders measured in it.
public struct RestPlace: Sendable, Identifiable, Hashable {
    public enum Kind: String, Sendable, CaseIterable {
        /// Folders in the home folder that aren't Desktop, Documents, Downloads or media: projects, hidden tool folders.
        case home
        /// /Users/Shared, where some games and apps keep their files for every account.
        case sharedFolder
        /// Other people's accounts on this Mac. macOS keeps most of them private.
        case accounts
        /// Other volumes that share this disk's space (another macOS, a volume for code).
        case volumes
        /// What apps keep in the user's Library.
        case appData
        /// Mail, Messages and the other areas of the Library that belong to Apple's apps.
        case appleApps
        /// The Mac's main Library folder.
        case library
        /// Homebrew and other things installed from Terminal.
        case tools
        /// macOS's working files outside the locked system volume: temporary files, downloaded voices and fonts, updates.
        case system
        /// What's left after everything Kipple could measure, on a Mac without other accounts.
        case unseen
        /// On Kipple's list, but the user doesn't want to see it suggested.
        case leftOut

        /// The three rows of the legend these belong to.
        public var group: Group {
            switch self {
            case .home, .sharedFolder, .accounts, .volumes, .leftOut: .folders
            case .appData, .appleApps, .library, .tools: .appData
            case .system, .unseen: .macOS
            }
        }

        public var symbol: String {
            switch self {
            case .home: "folder.fill"
            case .sharedFolder: "person.2.fill"
            case .accounts: "person.crop.circle.fill"
            case .volumes: "internaldrive.fill"
            case .appData: "shippingbox.fill"
            case .appleApps: "envelope.fill"
            case .library: "books.vertical.fill"
            case .tools: "terminal.fill"
            case .system: "gearshape.2.fill"
            case .unseen: "clock.arrow.circlepath"
            case .leftOut: "eye.slash.fill"
            }
        }
    }

    public enum Group: String, Sendable, CaseIterable {
        case folders, appData, macOS
    }

    public var kind: Kind
    /// Biggest first, none of them empty.
    public var parts: [SpacePart]

    public init(kind: Kind, parts: [SpacePart]) {
        self.kind = kind
        self.parts = parts.filter { $0.bytes > 0 }
            .sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.url.path < $1.url.path }
    }

    public var id: String { kind.rawValue }
    public var bytes: Int64 { parts.reduce(Int64(0)) { $0 + $1.bytes } }

    public var name: String {
        switch kind {
        case .home: "Folders in your home"
        case .sharedFolder: "Shared folder"
        case .accounts: "Other accounts"
        case .volumes: "Other volumes on this disk"
        case .appData: "App data"
        case .appleApps: "Apple's apps"
        case .library: "Files apps share"
        case .tools: "Command-line tools"
        case .system: "macOS working files"
        case .unseen: "Snapshots and system files"
        case .leftOut: "Not suggested"
        }
    }

    public var symbol: String { kind.symbol }

    /// What it is, in a sentence.
    public var summary: String {
        switch kind {
        case .home: "Folders you or your tools made in your home folder, next to Desktop and Documents."
        case .sharedFolder: "Files every account on this Mac can use. Some games and apps keep their big files here."
        case .accounts: "Other people's accounts on this Mac. macOS keeps them private, so Kipple can't look inside: this is what's left after everything it measured, and snapshots can be part of it."
        case .volumes: "Other volumes share this disk's space: another macOS, for example, or a volume for code."
        case .appData: "What your apps keep in your Library: projects, downloads, settings and caches of their own."
        case .appleApps: "What Mail, Messages and other Apple apps keep. Remove things in the app itself."
        case .library: "Files for everyone on this Mac that apps put in the main Library folder: sounds, plug-ins, tools."
        case .tools: "Homebrew and other tools installed from Terminal. Remove them with the tool that installed them."
        case .system: "Files macOS works with: temporary files, updates, voices and fonts. macOS looks after them itself."
        case .unseen: "What's left after everything Kipple could measure. It's usually Time Machine snapshots and files only macOS can open."
        case .leftOut: "You asked Kipple not to suggest these again. Settings can bring them back."
        }
    }

    func subtracting(_ explained: [(path: String, bytes: Int64)]) -> RestPlace {
        explained.isEmpty ? self : RestPlace(kind: kind, parts: parts.map { $0.subtracting(explained) })
    }
}

/// What `RestFinder` found.
public struct RestFindings: Sendable, Equatable {
    /// Biggest first.
    public var places: [RestPlace]
    /// Other people's accounts on this Mac. macOS keeps most of what's in them private, whatever the user allows.
    public var otherAccounts: Int
    /// What was left at the end of the scan, after everything Kipple measured. Fixed then: what's cleaned later must
    /// not show up here.
    public var unseenBytes: Int64

    public init(places: [RestPlace], otherAccounts: Int = 0, unseenBytes: Int64 = 0) {
        self.places = Self.merged(places)
        self.otherAccounts = otherAccounts
        self.unseenBytes = unseenBytes
    }

    /// One place of each kind, biggest first, none of them empty.
    static func merged(_ places: [RestPlace]) -> [RestPlace] {
        Dictionary(grouping: places, by: \.kind)
            .map { RestPlace(kind: $0.key, parts: $0.value.flatMap(\.parts)) }
            .filter { $0.bytes > 0 }
            .sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.kind.rawValue < $1.kind.rawValue }
    }

    mutating func add(_ kind: RestPlace.Kind, _ parts: [SpacePart]) {
        places = Self.merged(places + [RestPlace(kind: kind, parts: parts)])
    }
}

/// Measures the rest of the Mac. Kipple's list, apps and the user's own files cover part of a disk; everything else used
/// to be one gray number, "Everything else": a developer's Mac showed 309 GB of it and not a word about where. Now the
/// scan measures these folders too, with what's big inside each, and the jar shows them as what they are.
///
/// Read-only and local: it looks at sizes and never opens a file. It follows the scanner's rules (no symlinks, never
/// off this disk, nothing downloaded from the cloud) and leaves out every item of the report, so nothing counts twice.
/// Without Full Disk Access it opens only what never makes macOS ask; the rest stays "Private folders".
/// `DiskScanner` measures the `jobs` together with its own.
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
        /// Nil: the folder's own name.
        var name: String?
        var url: URL
        var excluding: Set<String>
    }

    /// Looks by itself (tests). The app measures `jobs` as part of the scan.
    func find() async throws -> RestFindings {
        let list = jobs()
        var sizes: [SizeMeasurement] = []
        for job in list {
            try Task.checkCancellation()
            sizes.append(SizeMeasurer.measure(job.url, excluding: job.excluding, breakdown: SpacePart.breakdown))
        }
        return findings(list, sizes)
    }

    /// The measured jobs, sorted into places. With `installed`, an app's folder ("Application Support/Slack") knows
    /// its app, for the icon.
    func findings(_ jobs: [Job], _ sizes: [SizeMeasurement], installed: InstalledAppIndex? = nil) -> RestFindings {
        var parts: [RestPlace.Kind: [SpacePart]] = [:]
        for (job, size) in zip(jobs, sizes) where size.allocatedBytes > 0 {
            var part = SpacePart(url: job.url, name: job.name, measured: size)
            if part.bundleID == nil, job.kind == .appData, let installed {
                part.bundleID = AppSupportCaches.bundleID(forFolder: job.url.lastPathComponent, installed: installed)
            }
            parts[job.kind, default: []].append(part)
        }
        if asksVolumes {
            let counted = countedPaths()
            for volume in DiskInfo.neighborVolumes() where !counted.contains(volume.path) {
                let url = URL(fileURLWithPath: volume.path, isDirectory: true)
                // macOS's own small volumes (startup files, updates) belong to its working files.
                let isApples = volume.path.hasPrefix("/System/Volumes/")
                let name = volume.path == "/System/Volumes/Preboot" ? "Startup files" : url.lastPathComponent
                parts[isApples ? .system : .volumes, default: []].append(SpacePart(name: name, url: url, bytes: volume.bytes))
            }
        }
        return RestFindings(places: parts.map { RestPlace(kind: $0.key, parts: $0.value) },
                            otherAccounts: otherAccounts().count)
    }

    // MARK: - What's left out

    /// Every folder the report already counts, in every spelling. AI analysis's answers don't count here: they're
    /// taken off afterward (`ScanReport.places`), because they come and go without a new scan.
    func countedPaths() -> Set<String> {
        var out = Set<String>()
        for result in report.found where result.sizeIsKnown && result.culprit.category != .aiAnalysis {
            for item in result.items {
                if let url = item.url { out.formUnion(PathKey.variants(of: url.path)) }
            }
            // Simulator runtimes have no path of their own; this is where Xcode keeps them. Only these: the caches
            // macOS makes for them lie beside them, can be half as big again, and are in nobody's list.
            if result.culprit.detector == .simulatorRuntimes {
                for folder in Self.runtimeFolders {
                    out.formUnion(PathKey.variants(of: place("Library/Developer/CoreSimulator/" + folder).path))
                }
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
    /// Where simulator runtimes are, in /Library/Developer/CoreSimulator: disk images, newer ones, where those are
    /// opened, and the ones from before Xcode 14.
    static let runtimeFolders = ["Images", "Cryptex", "Volumes", "Profiles/Runtimes"]
    static let simulatorNames = [
        "Images": "Simulator system versions", "Cryptex": "Simulator system versions",
        "Caches": "iPhone simulator caches",
    ]
    static let systemNames = [
        "folders": "Temporary files", "db": "System databases", "tmp": "Temporary files", "log": "System logs",
    ]

    func jobs() -> [Job] {
        let counted = countedPaths()
        let all = report.fullDiskAccess
        var out: [Job] = []
        func add(_ kind: RestPlace.Kind, _ url: URL, name: String? = nil) {
            guard !counted.contains(url.path), !Self.isSymlink(url) else { return }
            out.append(Job(kind: kind, name: name, url: url,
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
        let library = home.appendingPathComponent("Library", isDirectory: true)
        if all {
            addLibrary(library)
        } else {
            // Other apps' containers, Mail and the like would make macOS ask, or stay shut.
            for folder in ["Application Support", "Developer"] {
                let url = library.appendingPathComponent(folder, isDirectory: true)
                let parent = PathGuard.components(PathGuard.canonicalPath(url.path))
                for child in children(url) where !rules.isProtected(parent + [child.lastPathComponent]) { add(.appData, child) }
            }
        }

        // Everyone's: the shared folder, other accounts, the main Library.
        for child in children(place("Users/Shared")) { add(.sharedFolder, child) }
        if all { for account in otherAccounts() { add(.accounts, account) } }
        for child in children(place("Library")) {
            if Self.openedLibraryFolders.contains(child.lastPathComponent.lowercased()) {
                for inner in children(child) {
                    if inner.lastPathComponent == "CoreSimulator" {
                        for part in children(inner) { add(.library, part, name: Self.simulatorNames[part.lastPathComponent]) }
                    } else {
                        add(.library, inner)
                    }
                }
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
        add(.system, place("System/Library/AssetsV2"))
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
