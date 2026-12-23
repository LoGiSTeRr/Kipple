import Foundation
import Darwin

/// The different spellings macOS uses for one path. `/var`, `/tmp` and `/etc` are symlinks
/// into `/private`, and APIs disagree on which form they return.
enum PathKey {
    static func variants(of path: String) -> Set<String> {
        var out: Set<String> = [path]
        if path.hasPrefix("/private/") {
            out.insert(String(path.dropFirst("/private".count)))
        } else if ["/var/", "/tmp/", "/etc/"].contains(where: path.hasPrefix) {
            out.insert("/private" + path)
        }
        if let resolved = realpath(path, nil) {
            out.insert(String(cString: resolved))
            free(resolved)
        }
        return out
    }
}

/// Expands culprit path patterns: `~` → home, `*` glob in the last component.
public enum PathPattern {
    public static func hasGlob(_ s: String) -> Bool {
        s.contains("*") || s.contains("?") || s.contains("[")
    }

    public static func expandTilde(_ pattern: String, home: URL) -> String {
        if pattern == "~" { return home.path }
        if pattern.hasPrefix("~/") {
            let homePath = home.path.hasSuffix("/") ? String(home.path.dropLast()) : home.path
            return homePath + pattern.dropFirst()
        }
        return pattern
    }

    /// Case-insensitive shell-style match of one path component (APFS is case-insensitive by default).
    public static func matches(_ pattern: String, _ name: String) -> Bool {
        fnmatch(pattern, name, FNM_CASEFOLD) == 0
    }

    public struct Expansion: Sendable {
        public var urls: [URL] = []
        /// macOS refused to let us look (usually needs Full Disk Access).
        public var permissionDenied = false
    }

    /// Existing paths matching the pattern. Never follows a symlink in the last component.
    public static func expand(_ pattern: String, home: URL) -> Expansion {
        var result = Expansion()
        let path = expandTilde(pattern, home: home)
        let name = (path as NSString).lastPathComponent
        let parent = (path as NSString).deletingLastPathComponent

        if !hasGlob(name) {
            switch probe(path) {
            case .exists: result.urls = [URL(fileURLWithPath: path)]
            case .denied: result.permissionDenied = true
            case .missing: break
            }
            return result
        }

        do {
            let names = try FileManager.default.contentsOfDirectory(atPath: parent)
            result.urls = names
                .filter { matches(name, $0) }
                .sorted()
                .map { URL(fileURLWithPath: (parent as NSString).appendingPathComponent($0)) }
        } catch {
            if isPermissionError(error) { result.permissionDenied = true }
        }
        return result
    }

    /// Is anything these patterns name really there, somewhere inside `folder`? (A pattern for the folder itself
    /// doesn't count.) When macOS won't say, the answer is yes: better to leave a folder alone than to guess.
    public static func holdsAny(of patterns: [String], in folder: URL, home: URL) -> Bool {
        let folders = PathKey.variants(of: folder.path).map { $0.lowercased() + "/" }
        return patterns.contains { pattern in
            let path = expandTilde(pattern, home: home)
            let parent = (path as NSString).deletingLastPathComponent
            let parents = PathKey.variants(of: parent).map { $0.lowercased() + "/" }
            guard parents.contains(where: { p in folders.contains { p.hasPrefix($0) } }) else { return false }
            let found = expand(pattern, home: home)
            return !found.urls.isEmpty || found.permissionDenied
        }
    }

    /// Paths to treat as "claimed" by a culprit, without touching the disk for non-glob paths.
    public static func claimedPaths(_ pattern: String, home: URL) -> [String] {
        let path = expandTilde(pattern, home: home)
        if !hasGlob((path as NSString).lastPathComponent) { return [path] }
        return expand(pattern, home: home).urls.map(\.path)
    }

    enum Probe { case exists, missing, denied }

    static func probe(_ path: String) -> Probe {
        var st = stat()
        if lstat(path, &st) == 0 { return .exists }
        return (errno == EPERM || errno == EACCES) ? .denied : .missing
    }

    /// Children of a directory. `nil` + denied flag if macOS refuses.
    public static func children(of url: URL) -> (urls: [URL], permissionDenied: Bool) {
        do {
            let urls = try FileManager.default.contentsOfDirectory(
                at: url, includingPropertiesForKeys: [.isSymbolicLinkKey, .contentModificationDateKey], options: []
            )
            return (urls.filter { $0.lastPathComponent != ".DS_Store" }
                        .sorted { $0.lastPathComponent < $1.lastPathComponent }, false)
        } catch {
            return ([], isPermissionError(error))
        }
    }

    static func isPermissionError(_ error: any Error) -> Bool {
        let ns = error as NSError
        if ns.domain == NSCocoaErrorDomain && ns.code == NSFileReadNoPermissionError { return true }
        if let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError,
           underlying.domain == NSPOSIXErrorDomain,
           underlying.code == Int(EPERM) || underlying.code == Int(EACCES) {
            return true
        }
        return false
    }
}
