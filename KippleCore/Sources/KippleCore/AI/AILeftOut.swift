import Foundation

/// The big folders the user left out of AI analysis: never described to AI, not even by name. Kept on this Mac only.
///
/// The next scan may find the same space one level higher or lower, so a folder counts as left out when it is one of
/// these, lies inside one, or holds one: when in doubt, less is sent.
public struct AILeftOut: Codable, Equatable, Sendable {
    /// One thing the user left out: a folder, or a set of look-alike folders in one place.
    public struct Entry: Codable, Equatable, Sendable {
        /// The folder, or the parent of the look-alikes.
        public var path: String
        /// Look-alikes only: "bundle-*". New ones that match are left out too.
        public var pattern: String?
        /// Look-alikes only: the folders themselves, as they were then.
        public var members: [String]?
    }

    public private(set) var entries: [Entry]

    public init(entries: [Entry] = []) { self.entries = entries }

    public var isEmpty: Bool { entries.isEmpty }
    public var count: Int { entries.count }

    public mutating func add(_ candidate: SpaceCandidate) {
        guard !covers(candidate) else { return }
        let isGroup = candidate.kind == .group
        entries.append(Entry(path: candidate.url.path, pattern: isGroup ? candidate.pattern : nil,
                             members: isGroup ? candidate.members.map(\.path) : nil))
    }

    /// Everything that keeps this folder out goes, or it would stay left out for a reason nobody can see.
    public mutating func remove(_ candidate: SpaceCandidate) {
        entries.removeAll { Self.matches($0, candidate) }
    }

    public mutating func removeAll() { entries = [] }

    public func covers(_ candidate: SpaceCandidate) -> Bool {
        entries.contains { Self.matches($0, candidate) }
    }

    private static func matches(_ entry: Entry, _ candidate: SpaceCandidate) -> Bool {
        let paths = (candidate.kind == .group ? candidate.members : [candidate.url]).map { key($0.path) }
        guard let pattern = entry.pattern else {
            let left = key(entry.path)
            return paths.contains { overlap($0, left) }
        }
        let parent = key(entry.path)
        if candidate.kind == .group, key(candidate.url.path) == parent, candidate.pattern == pattern { return true }
        let members = Set((entry.members ?? []).map(key))
        return paths.contains { path in
            // One of the look-alikes, or something inside one: the part of the path right below their parent.
            if let below = component(of: path, below: parent) {
                return members.contains(parent + "/" + below) || PathPattern.matches(pattern, below)
            }
            // The folder that holds them all, or one further up.
            return overlap(path, parent)
        }
    }

    /// The same folder, or one inside the other.
    private static func overlap(_ a: String, _ b: String) -> Bool {
        a == b || a.hasPrefix(b + "/") || b.hasPrefix(a + "/")
    }

    /// "out" for "/work/app/out/cache" below "/work/app"; nil when the path isn't below it.
    private static func component(of path: String, below parent: String) -> String? {
        guard path.hasPrefix(parent + "/") else { return nil }
        return path.dropFirst(parent.count + 1).split(separator: "/", maxSplits: 1).first.map(String.init)
    }

    /// One spelling for a path: macOS's /private in front, accents and capitals don't make it another folder.
    private static func key(_ path: String) -> String {
        var out = path
        if out.hasPrefix("/private/") { out = String(out.dropFirst("/private".count)) }
        while out.count > 1 && out.hasSuffix("/") { out.removeLast() }
        return out.precomposedStringWithCanonicalMapping.lowercased()
    }
}
