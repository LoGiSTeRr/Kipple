import Foundation
import Darwin
import CoreServices

/// Apps nobody has opened for half a year, by Spotlight's "last opened" date.
///
/// Rules (the same test runs when scanning and again in `PathGuard` right before anything is moved):
/// - Only `.app` bundles directly in an Applications folder, or one folder down (vendor folders such as
///   "Adobe Photoshop 2025"); never an app inside another app, never anything in /System.
/// - Never Apple's apps (bundle IDs starting with com.apple.), never Kipple itself.
/// - When scanning, also never an app that is running, and never one Spotlight has no "last opened" date for
///   (unknown isn't old).
public enum UnusedApps {
    public static let unusedDays: Double = 180

    /// The apps in one Applications folder.
    static func candidates(in root: URL) -> [URL] {
        var out: [URL] = []
        for entry in ProjectBuildFiles.entries(of: root) ?? [] where entry.isDirectory && !entry.name.hasPrefix(".") {
            if isAppName(entry.name) {
                out.append(entry.url)
            } else if !entry.isPackage {
                for inner in ProjectBuildFiles.entries(of: entry.url) ?? []
                where inner.isDirectory && !inner.name.hasPrefix(".") && isAppName(inner.name) {
                    out.append(inner.url)
                }
            }
        }
        return out
    }

    static func isAppName(_ name: String) -> Bool { name.lowercased().hasSuffix(".app") }

    static func bundleID(of app: URL) -> String? {
        let plist = app.appendingPathComponent("Contents/Info.plist")
        guard let data = FileManager.default.contents(atPath: plist.path),
              let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let id = dict["CFBundleIdentifier"] as? String, !id.isEmpty else { return nil }
        return id
    }

    /// Never Apple's apps, never Kipple.
    static func mayBeListed(bundleID: String) -> Bool {
        let id = bundleID.lowercased()
        if id.hasPrefix("com.apple.") || id.hasPrefix("app.kipple.") { return false }
        if let own = Bundle.main.bundleIdentifier, own.lowercased() == id { return false }
        return true
    }

    /// When the app was last opened, as Spotlight recorded it. Nil when Spotlight doesn't know.
    static func spotlightLastUsed(_ app: URL) -> Date? {
        guard let item = MDItemCreateWithURL(nil, app as CFURL),
              let value = MDItemCopyAttribute(item, "kMDItemLastUsedDate" as CFString) else { return nil }
        return value as? Date
    }

    /// The executable of every process this user can see. An app counts as running when one of them is inside it.
    static func runningExecutablePaths() -> [String] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 64)
        let filled = pids.withUnsafeMutableBytes { raw in
            proc_listallpids(raw.baseAddress, Int32(raw.count))
        }
        guard filled > 0 else { return [] }
        var paths: [String] = []
        let size = 4096   // PROC_PIDPATHINFO_MAXSIZE
        var buffer = [CChar](repeating: 0, count: size)
        for pid in pids.prefix(Int(filled)) where pid > 0 {
            let length = proc_pidpath(pid, &buffer, UInt32(size))
            guard length > 0 else { continue }
            paths.append(String(decoding: buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self))
        }
        return paths
    }

    static func isRunning(_ app: URL, executables: [String]) -> Bool {
        // The same folder can be spelled two ways (/var/… and /private/var/…, or through a symlink), and processes
        // report the resolved one: compare every spelling, or a running app could be offered for the Trash.
        let prefixes = PathKey.variants(of: app.path).map { $0.hasSuffix("/") ? $0 : $0 + "/" }
        return executables.contains { executable in
            PathKey.variants(of: executable).contains { path in prefixes.contains { path.hasPrefix($0) } }
        }
    }

    // MARK: - PathGuard's test

    /// Right now, is this an app Kipple may list? Takes canonical components, as PathGuard has them.
    static func isListableApp(_ path: [String]) -> Bool {
        guard let last = path.last, isAppName(last), path.first?.lowercased() != "system" else { return false }
        if path.dropLast().contains(where: isAppName) { return false }
        let url = URL(fileURLWithPath: "/" + path.joined(separator: "/"))
        guard ProjectBuildFiles.isRealDirectory(url), let id = bundleID(of: url) else { return false }
        return mayBeListed(bundleID: id)
    }

    /// PathGuard allow-list patterns for one Applications folder: apps in it, and one folder down.
    static func allowedPatterns(root: String) -> [String] {
        let base = root.hasSuffix("/") ? String(root.dropLast()) : root
        return ["\(base)/*.app", "\(base)/*/*.app"]
    }
}
