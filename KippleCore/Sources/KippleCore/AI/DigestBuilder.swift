import Foundation
import Darwin

/// One file type in a folder: its extension and its share of the size.
public struct TypeShare: Codable, Sendable, Equatable {
    /// Lowercased, without the dot; "" for files without an extension.
    public var ext: String
    /// 0…1 of the bytes looked at.
    public var share: Double
    public var count: Int

    public init(ext: String, share: Double, count: Int) {
        self.ext = ext
        self.share = share
        self.count = count
    }
}

/// What the AI gets to see about one candidate: metadata only, redacted, within the server's limits
/// (docs/ai-analysis.md › Wire contract). Never file contents.
public struct FolderDigest: Codable, Sendable, Equatable {
    public var id: String
    /// Redacted: home → "~", the user's name → "<user>". ≤ 300 characters.
    public var path: String
    public var kind: SpaceCandidate.Kind
    /// Group only.
    public var groupPattern: String?
    /// Group only.
    public var memberCount: Int?
    public var bytes: Int64
    public var fileCount: Int
    public var folderCount: Int
    /// ≤ 8, biggest share first.
    public var types: [TypeShare]
    /// YYYY-MM-DD (UTC), or nil.
    public var newest: String?
    public var oldest: String?
    /// ≤ 8 file names from inside, ≤ 80 characters each.
    public var samples: [String]
    /// Well-known project files in it or up to 3 levels above: "package.json", "../.git". ≤ 12.
    public var markers: [String]
    public var inCloud: Bool
    /// Not everything in it could be looked at: the counts are too low.
    public var partial: Bool
    /// There's a photo, music or video library somewhere inside (never opened).
    public var holdsLibrary: Bool

    public init(id: String, path: String, kind: SpaceCandidate.Kind, groupPattern: String? = nil,
                memberCount: Int? = nil, bytes: Int64, fileCount: Int, folderCount: Int, types: [TypeShare],
                newest: String?, oldest: String?, samples: [String], markers: [String], inCloud: Bool,
                partial: Bool = false, holdsLibrary: Bool = false) {
        self.id = id
        self.path = path
        self.kind = kind
        self.groupPattern = groupPattern
        self.memberCount = memberCount
        self.bytes = bytes
        self.fileCount = fileCount
        self.folderCount = folderCount
        self.types = types
        self.newest = newest
        self.oldest = oldest
        self.samples = samples
        self.markers = markers
        self.inCloud = inCloud
        self.partial = partial
        self.holdsLibrary = holdsLibrary
    }

    enum CodingKeys: String, CodingKey {
        case id, path, kind, groupPattern, memberCount, bytes, fileCount, folderCount, types, newest, oldest
        case samples, markers, inCloud, partial, holdsLibrary
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        path = try c.decode(String.self, forKey: .path)
        kind = try c.decode(SpaceCandidate.Kind.self, forKey: .kind)
        groupPattern = try c.decodeIfPresent(String.self, forKey: .groupPattern)
        memberCount = try c.decodeIfPresent(Int.self, forKey: .memberCount)
        bytes = try c.decode(Int64.self, forKey: .bytes)
        fileCount = try c.decode(Int.self, forKey: .fileCount)
        folderCount = try c.decode(Int.self, forKey: .folderCount)
        types = try c.decodeIfPresent([TypeShare].self, forKey: .types) ?? []
        newest = try c.decodeIfPresent(String.self, forKey: .newest)
        oldest = try c.decodeIfPresent(String.self, forKey: .oldest)
        samples = try c.decodeIfPresent([String].self, forKey: .samples) ?? []
        markers = try c.decodeIfPresent([String].self, forKey: .markers) ?? []
        inCloud = try c.decodeIfPresent(Bool.self, forKey: .inCloud) ?? false
        partial = try c.decodeIfPresent(Bool.self, forKey: .partial) ?? false
        holdsLibrary = try c.decodeIfPresent(Bool.self, forKey: .holdsLibrary) ?? false
    }

    /// The group-only fields are left out for folders, `partial` and `holdsLibrary` when false; the dates are sent
    /// as null when unknown.
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(path, forKey: .path)
        try c.encode(kind, forKey: .kind)
        try c.encodeIfPresent(groupPattern, forKey: .groupPattern)
        try c.encodeIfPresent(memberCount, forKey: .memberCount)
        try c.encode(bytes, forKey: .bytes)
        try c.encode(fileCount, forKey: .fileCount)
        try c.encode(folderCount, forKey: .folderCount)
        try c.encode(types, forKey: .types)
        if let newest { try c.encode(newest, forKey: .newest) } else { try c.encodeNil(forKey: .newest) }
        if let oldest { try c.encode(oldest, forKey: .oldest) } else { try c.encodeNil(forKey: .oldest) }
        try c.encode(samples, forKey: .samples)
        try c.encode(markers, forKey: .markers)
        try c.encode(inCloud, forKey: .inCloud)
        if partial { try c.encode(true, forKey: .partial) }
        if holdsLibrary { try c.encode(true, forKey: .holdsLibrary) }
    }
}

/// Builds the redacted description of a candidate. Read-only: one walk that never follows symlinks, never opens
/// cloud-only folders, media libraries or protected areas, stays on the candidate's own drive, and stops after
/// `maxFiles` files or `maxSeconds` (the counts then describe what was looked at).
public enum DigestBuilder {
    public static let maxFiles = 300_000
    public static let maxSeconds: TimeInterval = 20
    public static let maxTypes = 8
    public static let maxSamples = 8
    public static let maxMarkers = 12
    static let maxMarkerLength = 80
    /// How many folders above the candidate are checked for project files.
    public static let markerLevelsUp = 3

    /// Project files worth naming (exact names).
    public static let markerNames: Set<String> = [
        // JavaScript and friends
        "package.json", "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "bun.lockb", "bun.lock",
        "remotion.config.ts", "remotion.config.js", "next.config.js", "next.config.mjs", "next.config.ts",
        "vite.config.js", "vite.config.ts", "vite.config.mjs", "vite.config.cjs", "webpack.config.js",
        "tsconfig.json", "angular.json", "nuxt.config.ts", "svelte.config.js", "astro.config.mjs", "deno.json",
        // Other languages
        "Cargo.toml", "go.mod", "pyproject.toml", "requirements.txt", "pyvenv.cfg", "Pipfile", "Gemfile",
        "Podfile", "Package.swift", "composer.json", "mix.exs", "pubspec.yaml", "CMakeLists.txt", "Makefile",
        "build.gradle", "build.gradle.kts", "settings.gradle", "pom.xml",
        // Tools
        ".git", "Dockerfile", "docker-compose.yml", "docker-compose.yaml", "compose.yaml", ".terraform",
        // Unity, Unreal, Godot
        "ProjectSettings", "project.godot",
    ]

    /// Markers matched by their ending: Xcode projects and workspaces, Unreal projects. Described by the ending alone
    /// ("*.xcodeproj"): the name in front is the user's project, and says nothing about what a folder is.
    static let markerSuffixes = [".xcodeproj", ".xcworkspace", ".uproject"]

    static func isMarker(_ name: String) -> Bool {
        markerName(name) != nil
    }

    /// How a project file is described: a well-known name as it is, "Acme Secret.xcodeproj" as "*.xcodeproj".
    static func markerName(_ name: String) -> String? {
        if markerNames.contains(name) { return name }
        return markerSuffixes.first { name.hasSuffix($0) && name.count > $0.count }.map { "*" + $0 }
    }

    /// The user's short name and the parts of their full name of at least 3 characters.
    public static func defaultRedactions() -> [String] {
        var names = [NSUserName()]
        names += NSFullUserName().components(separatedBy: CharacterSet.alphanumerics.inverted)
        var seen = Set<String>()
        return names
            .filter { $0.count >= 3 && seen.insert($0.lowercased()).inserted }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }
    }

    /// An address like anna@example.com. Not "icon@2x.png" or "lodash@4.17.21": what follows the @ starts with a letter
    /// (or is one of the all-number mail services).
    static let emailPattern = #"[\p{L}\p{N}._%+-]+@(?:(?=\p{L})[\p{L}\p{N}-]+(?:\.[\p{L}\p{N}-]+)*|\p{N}+)\.\p{L}{2,}"#
    /// A phone number with its country code: +994 50 123 45 67.
    static let phonePattern = #"\+\d[\d ().-]{7,}\d"#

    /// Home → "~", then every occurrence of a name (≥ 3 characters, any case, with or without its accents, inside words
    /// too) → "<user>", email addresses → "<email>", phone numbers → "<number>".
    public static func redact(_ path: String, home: URL, names: [String]) -> String {
        var out = path
        let homePaths = PathKey.variants(of: home.standardizedFileURL.path)
            .map { $0.hasSuffix("/") && $0.count > 1 ? String($0.dropLast()) : $0 }
            .filter { $0.count > 1 }
            .sorted { $0.count > $1.count }
        for h in homePaths {
            if out == h { out = "~"; break }
            if out.hasPrefix(h + "/") { out = "~" + out.dropFirst(h.count); break }
        }
        // "é" can be one character or an "e" with an accent after it; both look the same, so both have to match.
        out = out.precomposedStringWithCanonicalMapping
        var spellings: Set<String> = []
        for name in names {
            spellings.insert(name.precomposedStringWithCanonicalMapping)
            spellings.insert(name.folding(options: .diacriticInsensitive, locale: nil))
        }
        // One pass over everything, longest name first, so what was put in is never matched again.
        let usable: [String] = spellings.filter { $0.count >= 3 }.sorted { (a: String, b: String) -> Bool in
            a.count == b.count ? a < b : a.count > b.count
        }
        let escaped: [String] = usable.map { NSRegularExpression.escapedPattern(for: $0) }
        let anyName: String = escaped.isEmpty ? #"[^\s\S]"# : escaped.joined(separator: "|")
        guard let regex = try? NSRegularExpression(pattern: "(\(emailPattern))|(\(anyName))|(\(phonePattern))",
                                                   options: [.caseInsensitive]) else { return out }
        let text = out as NSString
        var clean = ""
        var end = 0
        for match in regex.matches(in: out, options: [], range: NSRange(location: 0, length: text.length)) {
            clean += text.substring(with: NSRange(location: end, length: match.range.location - end))
            clean += match.range(at: 1).location != NSNotFound ? "<email>"
                : match.range(at: 2).location != NSNotFound ? "<user>" : "<number>"
            end = match.range.location + match.range.length
        }
        return clean + text.substring(from: end)
    }

    public static func digest(for candidate: SpaceCandidate,
                              home: URL = FileManager.default.homeDirectoryForCurrentUser,
                              names: [String] = defaultRedactions()) -> FolderDigest {
        digest(for: candidate, home: home, names: names, maxFiles: maxFiles, seconds: maxSeconds)
    }

    /// The same, with the walk's limits as parameters (tests use small ones).
    static func digest(for candidate: SpaceCandidate, home: URL, names: [String], maxFiles: Int,
                       seconds: TimeInterval) -> FolderDigest {
        let roots = candidate.kind == .group ? candidate.members : [candidate.url]
        var walk = Walk(deadline: Date().addingTimeInterval(seconds), maxFiles: maxFiles)
        for root in roots {
            if walk.stopped { break }
            walk.run(root.path, countRoot: candidate.kind == .group)
        }

        // Types: top 8 by bytes, shares of the bytes looked at.
        let total = walk.types.values.reduce(Int64(0)) { $0 + $1.bytes }
        let types = walk.types
            .sorted { $0.value.bytes != $1.value.bytes ? $0.value.bytes > $1.value.bytes : $0.key < $1.key }
            .prefix(maxTypes)
            .map { TypeShare(ext: $0.key, share: total > 0 ? min(1, max(0, Double($0.value.bytes) / Double(total))) : 0,
                             count: $0.value.count) }

        // Markers: in the candidate (for a group: in its members), then 1…3 folders up, never above home.
        let markerBase = candidate.kind == .group ? candidate.members : [candidate.url]
        // One with a very long name says nothing (and the server takes at most 80 characters).
        let markers = Array(Self.markers(for: markerBase, home: home).filter { $0.utf16.count <= maxMarkerLength }
            .prefix(maxMarkers))

        let samples = walk.samples(maxSamples).map { AIWire.clamp(redact($0, home: home, names: names), 80) }
        let path = AIWire.clampKeepingEnd(redact(candidate.url.path, home: home, names: names), 300)
        let pattern = candidate.pattern.map { AIWire.clamp(redact($0, home: home, names: names), 100) }

        return FolderDigest(
            id: candidate.id,
            path: path,
            kind: candidate.kind,
            groupPattern: candidate.kind == .group ? (pattern ?? "*") : nil,
            memberCount: candidate.kind == .group ? candidate.members.count : nil,
            bytes: max(0, candidate.bytes),
            fileCount: walk.fileCount,
            folderCount: walk.folderCount,
            types: Array(types),
            newest: walk.newest > 0 ? day(walk.newest) : nil,
            oldest: walk.oldest < .greatestFiniteMagnitude ? day(walk.oldest) : nil,
            samples: samples,
            markers: markers,
            inCloud: SyncedFolder.service(of: candidate.members.first ?? candidate.url, home: home) != nil,
            partial: walk.stopped || walk.hadErrors,
            holdsLibrary: walk.holdsLibrary
        )
    }

    /// "2026-11-20": the UTC day, the same whatever the Mac's language, calendar or time zone.
    static func day(_ seconds: TimeInterval) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let c = calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: seconds))
        func pad(_ n: Int, _ width: Int) -> String {
            let s = String(n)
            return String(repeating: "0", count: max(0, width - s.count)) + s
        }
        return "\(pad(c.year ?? 1970, 4))-\(pad(c.month ?? 1, 2))-\(pad(c.day ?? 1, 2))"
    }

    /// Marker names with "../" per level up. Level 0 is the folder itself (for a group: any of its first members).
    static func markers(for base: [URL], home: URL) -> [String] {
        let homePath = home.standardizedFileURL.path
        var out: [String] = []
        var seen = Set<String>()
        func look(in dir: URL, prefix: String) {
            for name in listNames(dir) {
                let marker = prefix + name
                if seen.insert(marker).inserted { out.append(marker) }
            }
        }
        // Level 0: the folder itself, or up to 20 members of a group.
        for member in base.prefix(20) { look(in: member, prefix: "") }
        guard let first = base.first else { return out }
        var dir = first
        for level in 1...markerLevelsUp {
            dir = dir.deletingLastPathComponent()
            let path = dir.standardizedFileURL.path
            // Never home itself or above it: a dotfiles .git in home says nothing about one folder.
            guard path.hasPrefix(homePath + "/") else { break }
            look(in: dir, prefix: String(repeating: "../", count: level))
        }
        return out
    }

    /// Marker names directly in a folder, sorted. Info.plist only for app bundles (Contents/Info.plist).
    static func listNames(_ dir: URL) -> [String] {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return [] }
        var found = Array(Set(names.compactMap(markerName))).sorted()
        if dir.pathExtension.lowercased() == "app",
           PathPattern.probe(dir.appendingPathComponent("Contents/Info.plist").path) == .exists {
            found.append("Info.plist")
        }
        return found
    }

    // MARK: - The walk

    struct Walk {
        let deadline: Date
        var fileCount = 0
        var folderCount = 0
        var newest: TimeInterval = 0
        var oldest: TimeInterval = .greatestFiniteMagnitude
        var types: [String: (bytes: Int64, count: Int)] = [:]
        /// The biggest files seen (name, extension, bytes), at most `keepLargest`.
        var largest: [(name: String, ext: String, bytes: Int64)] = []
        /// The biggest file of each extension.
        var largestByExt: [String: (name: String, bytes: Int64)] = [:]
        var stopped = false
        /// Entries seen in all folders together: a group of many small ones must notice Cancel and the time limit too.
        private var visited = 0
        /// Something couldn't be opened.
        var hadErrors = false
        var holdsLibrary = false
        static let keepLargest = 64

        let maxFiles: Int

        init(deadline: Date, maxFiles: Int) {
            self.deadline = deadline
            self.maxFiles = maxFiles
        }

        mutating func run(_ path: String, countRoot: Bool) {
            let opened: UnsafeMutablePointer<FTS>? = path.withCString { cPath in
                let copy = strdup(cPath)
                defer { free(copy) }
                var argv: [UnsafeMutablePointer<CChar>?] = [copy, nil]
                return fts_open(&argv, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil)
            }
            guard let fts = opened else {
                hadErrors = true
                return
            }
            defer { fts_close(fts) }

            while let entry = fts_read(fts) {
                visited += 1
                if visited & 0x3FF == 0 && (Task.isCancelled || Date() >= deadline) {
                    stopped = true
                    break
                }
                let e = entry.pointee
                switch Int32(e.fts_info) {
                case FTS_D:
                    let full = String(cString: e.fts_path)
                    let url = URL(fileURLWithPath: full)
                    if let st = e.fts_statp, st.pointee.st_flags & SizeMeasurer.datalessFlag != 0, e.fts_level > 0 {
                        // Never list a cloud-only folder: macOS would fetch it from the network.
                        _ = fts_set(fts, entry, FTS_SKIP)
                        continue
                    }
                    if FolderCheck.libraryExtensions.contains(url.pathExtension.lowercased()) { holdsLibrary = true }
                    if e.fts_level > 0 && MediaLibrary.isAppManaged(url) {
                        holdsLibrary = true
                        _ = fts_set(fts, entry, FTS_SKIP)
                        continue
                    }
                    if e.fts_level > 0 || countRoot { folderCount += 1 }
                case FTS_F, FTS_DEFAULT:
                    guard let st = e.fts_statp else { continue }
                    let full = String(cString: e.fts_path)
                    let name = (full as NSString).lastPathComponent
                    add(name: name, bytes: Int64(st.pointee.st_blocks) * 512,
                        modified: TimeInterval(st.pointee.st_mtimespec.tv_sec))
                    if fileCount >= maxFiles {
                        stopped = true
                        return
                    }
                case FTS_DNR, FTS_ERR, FTS_NS:
                    hadErrors = true
                default:
                    break   // leaving a folder, symlinks (never followed)
                }
            }
        }

        mutating func add(name: String, bytes: Int64, modified: TimeInterval) {
            fileCount += 1
            if modified > 0 {
                newest = max(newest, modified)
                oldest = min(oldest, modified)
            }
            let ext = Self.typeName(name)
            var t = types[ext] ?? (bytes: 0, count: 0)
            t.bytes += bytes
            t.count += 1
            types[ext] = t
            if bytes > (largestByExt[ext]?.bytes ?? -1) { largestByExt[ext] = (name, bytes) }
            if largest.count < Self.keepLargest {
                largest.append((name, ext, bytes))
            } else if let smallest = largest.indices.min(by: { largest[$0].bytes < largest[$1].bytes }),
                      bytes > largest[smallest].bytes {
                largest[smallest] = (name, ext, bytes)
            }
        }

        /// The extension as the wire wants it: lowercased, ≤ 16 letters and digits, "" otherwise.
        static func typeName(_ name: String) -> String {
            let ext = (name as NSString).pathExtension.lowercased()
            guard !ext.isEmpty, ext.count <= 16, ext.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else {
                return ""
            }
            return ext
        }

        /// Up to `n` names: the biggest file of each type first (biggest first), then the biggest files left.
        func samples(_ n: Int) -> [String] {
            var out: [String] = []
            var taken = Set<String>()
            let perType = largestByExt.values.sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.name < $1.name }
            let rest = largest.sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.name < $1.name }
            let names: [String] = perType.map { $0.name } + rest.map { $0.name }
            for name in names {
                guard out.count < n else { break }
                if taken.insert(name).inserted { out.append(name) }
            }
            return out
        }
    }
}
