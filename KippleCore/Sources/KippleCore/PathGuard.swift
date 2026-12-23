import Foundation
import Darwin

/// The "never touch" guard. Every path the Fixer moves to the Trash must pass `check`.
///
/// Rules, in order:
/// 1. No relative components (`.`/`..`), at least 2 components deep.
/// 2. Symlinks in parent folders are resolved first, so `~/Library/Caches/link/secret`
///    pointing into ~/Documents is judged as ~/Documents/secret.
/// 3. Never the home folder, ~/Library, /Applications, etc. — or anything that *contains* them.
/// 4. Never anything in a protected area (/System, Photos library, Messages, Mail, Keychains, …),
///    whatever the culprit list says. A few explicit exceptions exist (Mail Downloads).
/// 5. Must be inside one of *this culprit's* own known paths.
/// 6. For culprits whose detector searches (project build files, app caches in Application Support, unused apps):
///    exactly as deep as one of its patterns (never something inside an item), and the item must still pass that
///    detector's own test right now (a package.json beside node_modules, a Chromium profile around a cache, an
///    app that isn't Apple's).
public struct PathGuard: Sendable {
    public enum Verdict: Sendable, Equatable {
        case allowed
        case denied(String)

        public var isAllowed: Bool { self == .allowed }
    }

    /// Areas we never touch, whatever the catalog says.
    public static let protectedPatterns: [String] = [
        "/System",
        "/usr",
        "/bin",
        "/sbin",
        "/private/etc",
        "/private/var/db",
        "/private/var/vm",
        "/Library/Keychains",
        "/Library/Apple",
        "/Library/Application Support/com.apple.TCC",
        "~/Library/Keychains",
        "~/Library/Mail",
        "~/Library/Messages",
        "~/Library/Photos",
        "~/Library/Safari",
        "~/Library/Calendars",
        "~/Library/Mobile Documents",
        "~/Library/CloudStorage",
        "~/Library/Application Support/AddressBook",
        "~/Library/Application Support/com.apple.TCC",
        "~/Library/Application Support/Kipple",
        "~/Library/Application Support/com.apple.sharedfilelist",
        "~/Library/Accounts",
        "~/Library/Cookies",
        "~/Library/IdentityServices",
        "~/Library/Sharing",
        "~/Library/Suggestions",
        "~/Library/Biome",
        "~/Library/Containers/com.apple.*",
        "~/Library/Group Containers/group.com.apple.*",
        "~/Library/Group Containers/*.com.apple.*",
        "~/Pictures/*.photoslibrary",
        // Keys and credentials: one wrong removal locks someone out of servers, clouds or signed commits.
        "~/.ssh",
        "~/.gnupg",
        "~/.aws",
        "~/.kube",
        "~/.azure",
        "~/.config/gcloud",
        "~/.docker/config.json",
        "~/.netrc",
        "~/.password-store",
    ]

    /// Narrow exceptions inside protected areas.
    public static let exceptionPatterns: [String] = [
        "~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads/*",
    ]

    /// Folders that must never be trashed, and neither may any folder that contains them.
    public static let neverTrash: [String] = [
        "/Applications", "/Library", "/Users", "/private", "/Volumes",
        "~", "~/Library", "~/Library/Caches", "~/Library/Application Support",
        "~/Library/Containers", "~/Library/Group Containers", "~/Library/Developer",
        "~/Library/Logs", "~/Library/Preferences",
        "~/Documents", "~/Desktop", "~/Downloads", "~/Pictures", "~/Movies", "~/Music", "~/.Trash",
    ]

    private let protected: [[String]]
    private let exceptions: [[String]]
    private let never: [[String]]
    private let allowedByCulprit: [String: [[String]]]
    /// Each culprit's own excludePaths, enforced here too: what the scan leaves out can never be trashed under it.
    private let excludedByCulprit: [String: [[String]]]
    /// The same paths as the catalog writes them, to look for one *inside* a folder.
    private let excludePathsByCulprit: [String: [String]]
    private let home: URL
    /// Culprits whose detector searches: their items must match a pattern exactly and pass the detector's test.
    private let searchingDetectorByCulprit: [String: DetectorKind]
    /// The home folder, canonical (project build files must be inside it).
    private let homeComponents: [String]

    public init(culprits: [Culprit], home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        func canon(_ p: String) -> [String] { Self.canonicalPatternComponents(PathPattern.expandTilde(p, home: home)) }
        protected = Self.protectedPatterns.map(canon)
        exceptions = Self.exceptionPatterns.map(canon)
        never = Self.neverTrash.map(canon)
        var allowed: [String: [[String]]] = [:]
        var excluded: [String: [[String]]] = [:]
        var searching: [String: DetectorKind] = [:]
        for c in culprits where c.fix == .trash {
            allowed[c.id] = Self.allowedPatterns(for: c).map(canon)
            excluded[c.id] = c.excludePaths.map(canon)
            if c.detector.discoversItems { searching[c.id] = c.detector }
        }
        allowedByCulprit = allowed
        excludedByCulprit = excluded
        excludePathsByCulprit = Dictionary(culprits.filter { $0.fix == .trash }.map { ($0.id, $0.excludePaths) },
                                           uniquingKeysWith: { first, _ in first })
        self.home = home
        searchingDetectorByCulprit = searching
        homeComponents = Self.components(Self.canonicalPath(home.path))
    }

    /// The raw allow-list patterns of one culprit: each path itself, or its children. Searching detectors have
    /// their own: project build files anywhere in the home folder (narrowed by the detector's test), cache folders
    /// by name inside app folders, apps inside the Applications folders.
    public static func allowedPatterns(for culprit: Culprit) -> [String] {
        switch culprit.detector {
        case .projectBuildFiles:
            return ["~/*"]
        case .appSupportCaches:
            return culprit.paths.flatMap { AppSupportCaches.allowedPatterns(root: $0) }
        case .unusedApps:
            return culprit.paths.flatMap { UnusedApps.allowedPatterns(root: $0) }
        default:
            return culprit.paths.map { culprit.itemsAreChildren ? ($0.hasSuffix("/") ? $0 + "*" : $0 + "/*") : $0 }
        }
    }

    public func check(_ url: URL, culprit: Culprit) -> Verdict {
        check(url, culpritID: culprit.id)
    }

    public func check(_ url: URL, culpritID: String) -> Verdict {
        guard url.isFileURL else { return .denied("Not a file.") }
        let raw = url.path
        guard raw.hasPrefix("/") else { return .denied("Not an absolute path.") }
        let rawComps = raw.split(separator: "/").map(String.init)
        if rawComps.contains("..") || rawComps.contains(".") {
            return .denied("Path contains relative parts.")
        }
        guard rawComps.count >= 2 else { return .denied("Too close to the top of the disk.") }

        let comps = Self.canonicalComponents(ofItemAt: raw)
        guard comps.count >= 2 else { return .denied("Too close to the top of the disk.") }

        for n in never where n.count >= comps.count && Self.equalPrefix(comps, of: n) {
            return .denied("This folder is (or contains) an important folder.")
        }
        if comps.last.map({ $0.lowercased().hasSuffix(".photoslibrary") }) == true
            || comps.contains(where: { $0.lowercased().hasSuffix(".photoslibrary") }) {
            return .denied("Kipple never touches the Photos library.")
        }
        let isException = exceptions.contains { Self.prefixMatches(pattern: $0, path: comps) }
        if !isException, protected.contains(where: { Self.prefixMatches(pattern: $0, path: comps) }) {
            return .denied("This is a protected location.")
        }
        guard let allowed = allowedByCulprit[culpritID], !allowed.isEmpty else {
            return .denied("This kind of item can't be moved to the Trash.")
        }
        guard allowed.contains(where: { Self.prefixMatches(pattern: $0, path: comps) }) else {
            return .denied("This is outside the folders Kipple knows about.")
        }
        if let excluded = excludedByCulprit[culpritID], excluded.contains(where: { Self.prefixMatches(pattern: $0, path: comps) }) {
            return .denied("Kipple leaves this one alone on purpose.")
        }
        if let excluded = excludePathsByCulprit[culpritID], PathPattern.holdsAny(of: excluded, in: url, home: home) {
            return .denied("Something inside this folder isn't a cache, so Kipple leaves it alone.")
        }
        if let detector = searchingDetectorByCulprit[culpritID] {
            // Never something inside an item: exactly as deep as a pattern (project build files are judged by their
            // own test, which knows how deep a project can be).
            if detector != .projectBuildFiles,
               !allowed.contains(where: { $0.count == comps.count && Self.prefixMatches(pattern: $0, path: comps) }) {
                return .denied("Kipple only moves the exact folders it listed.")
            }
            let stillMatches: Bool
            switch detector {
            case .projectBuildFiles:
                stillMatches = ProjectBuildFiles.isArtifact(comps, home: homeComponents)
            case .appSupportCaches:
                stillMatches = AppSupportCaches.isCacheFolder(URL(fileURLWithPath: "/" + comps.joined(separator: "/")))
            case .unusedApps:
                stillMatches = UnusedApps.isListableApp(comps)
            default:
                stillMatches = false
            }
            guard stillMatches else {
                return .denied("This no longer looks like something Kipple can safely remove.")
            }
        }
        return .allowed
    }

    /// For Tidy and Duplicates: is this concrete path in an area Kipple never touches,
    /// whatever the user picks? (Photos library, Mail, Messages, Keychains, /System…)
    public static func isAlwaysProtected(_ path: String, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        let comps = canonicalComponents(ofItemAt: path)
        if comps.contains(where: { $0.lowercased().hasSuffix(".photoslibrary") }) { return true }
        func canon(_ p: String) -> [String] { canonicalPatternComponents(PathPattern.expandTilde(p, home: home)) }
        if exceptionPatterns.map(canon).contains(where: { prefixMatches(pattern: $0, path: comps) }) { return false }
        return protectedPatterns.map(canon).contains { prefixMatches(pattern: $0, path: comps) }
    }

    /// Used by catalog validation: does a trash pattern point into a protected area?
    public static func isPatternProtected(_ pattern: String) -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let comps = canonicalPatternComponents(PathPattern.expandTilde(pattern, home: home))
        // Only the fixed (non-glob) prefix can be compared literally.
        let fixed = Array(comps.prefix { !PathPattern.hasGlob($0) })
        if fixed.contains(where: { $0.lowercased().hasSuffix(".photoslibrary") }) { return true }
        let exceptions = exceptionPatterns.map { canonicalPatternComponents(PathPattern.expandTilde($0, home: home)) }
        let probe = fixed == comps ? comps : fixed + ["__kipple_probe__"]
        if exceptions.contains(where: { prefixMatches(pattern: $0, path: probe) }) { return false }
        return protectedPatterns
            .map { canonicalPatternComponents(PathPattern.expandTilde($0, home: home)) }
            .contains { prefixMatches(pattern: $0, path: fixed) }
    }

    // MARK: - Path helpers

    /// Canonical components of an item: symlinks in the *parent* are resolved; the item itself is not
    /// (trashing a symlink moves the link, never its target).
    static func canonicalComponents(ofItemAt path: String) -> [String] {
        let parent = (path as NSString).deletingLastPathComponent
        let name = (path as NSString).lastPathComponent
        return components(canonicalPath(parent)) + [name]
    }

    /// Canonicalize the non-glob prefix of a pattern, keep the rest.
    static func canonicalPatternComponents(_ pattern: String) -> [String] {
        let comps = components(pattern)
        guard let firstGlob = comps.firstIndex(where: PathPattern.hasGlob) else {
            return components(canonicalPath(pattern))
        }
        let prefix = "/" + comps[..<firstGlob].joined(separator: "/")
        return components(canonicalPath(prefix)) + comps[firstGlob...]
    }

    /// realpath() of the longest existing prefix, with the missing remainder appended.
    static func canonicalPath(_ path: String) -> String {
        var existing = path
        var missing: [String] = []
        while existing.count > 1 {
            if let resolved = realpath(existing, nil) {
                defer { free(resolved) }
                let base = String(cString: resolved)
                return missing.isEmpty ? base : (base == "/" ? "" : base) + "/" + missing.reversed().joined(separator: "/")
            }
            missing.append((existing as NSString).lastPathComponent)
            existing = (existing as NSString).deletingLastPathComponent
        }
        return "/" + missing.reversed().joined(separator: "/")
    }

    static func components(_ path: String) -> [String] {
        path.split(separator: "/").map(String.init)
    }

    /// `path` is equal to or inside `pattern` (glob per component, case-insensitive).
    static func prefixMatches(pattern: [String], path: [String]) -> Bool {
        guard path.count >= pattern.count else { return false }
        for (p, c) in zip(pattern, path) where !PathPattern.matches(p, c) {
            return false
        }
        return true
    }

    /// `short` equals the first `short.count` components of `long` (case-insensitive).
    static func equalPrefix(_ short: [String], of long: [String]) -> Bool {
        guard long.count >= short.count else { return false }
        return zip(short, long).allSatisfy { $0.caseInsensitiveCompare($1) == .orderedSame }
    }
}
