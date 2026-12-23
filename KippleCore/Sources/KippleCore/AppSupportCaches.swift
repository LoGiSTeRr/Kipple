import Foundation

/// Cache folders that Electron and other Chromium-based apps (Slack, Discord, Figma, VS Code, Cursor, Notion…)
/// keep inside their own folder in ~/Library/Application Support instead of ~/Library/Caches.
///
/// Rules (the same test runs when scanning and again in `PathGuard` right before anything is moved):
/// - Only folders with an exact cache name (`caches`), and only inside a folder that is clearly a Chromium or
///   Electron profile: one with Local Storage, Code Cache, GPUCache, Cookies… beside the cache. Never anything
///   else in the app's folder (logins, settings, local data stay).
/// - Looked for in the app's folder, one level below it, and inside `Partitions`-style folders one more level down.
/// - A folder with a "Login Data" file anywhere in those places is a web browser's profile: left alone entirely.
///   So are the browsers the catalog excludes, Apple's folders, protected areas, Kipple's own folder, and
///   anything a catalog culprit claims.
public enum AppSupportCaches {
    /// Cache folders, by their path inside a profile folder, and what they are in words.
    static let caches: [(path: String, label: String)] = [
        ("Cache", "Web cache"),
        ("Code Cache", "Compiled script cache"),
        ("GPUCache", "Graphics cache"),
        ("DawnCache", "Graphics cache"),
        ("DawnGraphiteCache", "Graphics cache"),
        ("DawnWebGPUCache", "Graphics cache"),
        ("GrShaderCache", "Graphics cache"),
        ("ShaderCache", "Graphics cache"),
        ("component_crx_cache", "Downloaded components"),
        ("CachedData", "Compiled code cache"),
        ("CachedExtensionVSIXs", "Downloaded extension installers"),
        ("Service Worker/CacheStorage", "Offline copies of web pages"),
        ("Service Worker/ScriptCache", "Web app script cache"),
        ("Crashpad/completed", "Crash reports"),
        ("Crashpad/pending", "Crash reports"),
    ]

    /// What only a Chromium or Electron profile folder has. A cache counts only beside one of these (not itself).
    static let profileEvidence: Set<String> = [
        "Code Cache", "GPUCache", "DawnCache", "DawnGraphiteCache", "Local Storage", "Session Storage", "IndexedDB",
        "Cookies", "blob_storage", "Service Worker", "Local State", "Shared Dictionary", "WebStorage",
    ]

    /// Folders that hold more profile folders, looked inside one level further.
    static let profileContainers: Set<String> = ["Partitions", "DesktopProfile", "Profiles"]

    /// A web browser keeps saved passwords here.
    static let browserMarker = "Login Data"

    /// Bounded: an Application Support folder with thousands of folders is still looked through quickly.
    static let maxListings = 10_000

    /// Well-known apps whose folder name isn't their app's name, for the icon and the "quit it first" warning.
    /// Installed apps are matched by name first (`InstalledAppIndex.bundleID(forName:)`).
    static let knownApps: [String: String] = [
        "code": "com.microsoft.VSCode",
        "code - insiders": "com.microsoft.VSCodeInsiders",
        "slack": "com.tinyspeck.slackmacgap",
        "discord": "com.hnc.Discord",
        "figma": "com.figma.Desktop",
        "notion": "notion.id",
        "postman": "com.postmanlabs.mac",
        "obsidian": "md.obsidian",
        "spotify": "com.spotify.client",
    ]

    public struct Found: Sendable, Equatable {
        public var url: URL
        /// The app's own folder in Application Support.
        public var appFolder: URL
        /// Where the cache is inside the app's folder: "GPUCache", "Partitions/main/Cache".
        public var relativePath: String
        public var label: String
    }

    /// Caches in the app folders directly inside `root`. `skipApp` says which app folders to leave alone
    /// (excluded, claimed, protected). Cancellable.
    static func find(in root: URL, skipApp: (URL) -> Bool, claimed: Set<String>) -> [Found] {
        var out: [Found] = []
        var listings = 0
        for app in ProjectBuildFiles.entries(of: root) ?? [] {
            if Task.isCancelled || listings >= maxListings { break }
            guard app.isDirectory, !app.name.hasPrefix("."), !SizeMeasurer.isDataless(app.url.path),
                  !skipApp(app.url), let top = names(app.url) else { continue }
            listings += 1
            var profiles: [(url: URL, names: Set<String>)] = [(app.url, top)]
            for sub in top.sorted() where !sub.hasPrefix(".") && !isCacheName(sub) && listings < maxListings {
                let subURL = app.url.appendingPathComponent(sub, isDirectory: true)
                guard ProjectBuildFiles.isRealDirectory(subURL), !SizeMeasurer.isDataless(subURL.path),
                      let level2 = names(subURL) else { continue }
                listings += 1
                profiles.append((subURL, level2))
                guard profileContainers.contains(sub) else { continue }
                for inner in level2.sorted() where !inner.hasPrefix(".") && !isCacheName(inner) && listings < maxListings {
                    let innerURL = subURL.appendingPathComponent(inner, isDirectory: true)
                    guard ProjectBuildFiles.isRealDirectory(innerURL), !SizeMeasurer.isDataless(innerURL.path),
                          let level3 = names(innerURL) else { continue }
                    listings += 1
                    profiles.append((innerURL, level3))
                }
            }
            // A web browser's profile: its caches are fine, but Kipple leaves browsers to the browser.
            if profiles.contains(where: { $0.names.contains(browserMarker) }) { continue }
            for profile in profiles {
                for (path, label) in caches {
                    let parts = path.split(separator: "/").map(String.init)
                    guard profile.names.contains(parts[0]), hasEvidence(profile.names, besides: parts[0]) else { continue }
                    let url = parts.reduce(profile.url) { $0.appendingPathComponent($1, isDirectory: true) }
                    guard ProjectBuildFiles.isRealDirectory(url), !isClaimed(url.path, claimed: claimed) else { continue }
                    let relative = String(url.path.dropFirst(app.url.path.count + 1))
                    out.append(Found(url: url, appFolder: app.url, relativePath: relative, label: label))
                }
            }
        }
        return out
    }

    static func isCacheName(_ name: String) -> Bool {
        caches.contains { $0.path == name || $0.path.hasPrefix(name + "/") }
    }

    static func hasEvidence(_ names: Set<String>, besides own: String) -> Bool {
        names.contains { $0 != own && profileEvidence.contains($0) }
    }

    /// Claimed itself, or holding something another culprit claims (that one is listed there, not here).
    static func isClaimed(_ path: String, claimed: Set<String>) -> Bool {
        if claimed.contains(path) { return true }
        let prefix = path + "/"
        return claimed.contains { $0.hasPrefix(prefix) }
    }

    static func names(_ url: URL) -> Set<String>? {
        (try? FileManager.default.contentsOfDirectory(atPath: url.path)).map(Set.init)
    }

    /// The app behind a folder in Application Support, for its name, icon and the "quit it first" warning.
    static func bundleID(forFolder name: String, installed: InstalledAppIndex) -> String? {
        if InstalledAppIndex.looksLikeBundleID(name) { return name }
        return installed.bundleID(forName: name) ?? knownApps[name.lowercased()]
    }

    // MARK: - PathGuard's test

    /// Right now, is this a cache folder inside a Chromium or Electron profile (and not a browser's)?
    static func isCacheFolder(_ url: URL) -> Bool {
        guard ProjectBuildFiles.isRealDirectory(url) else { return false }
        let comps = url.pathComponents
        for (path, _) in caches {
            let parts = path.split(separator: "/").map(String.init)
            guard comps.count > parts.count + 1, Array(comps.suffix(parts.count)) == parts else { continue }
            var profile = url
            for _ in parts { profile.deleteLastPathComponent() }
            let siblings = names(profile) ?? []
            if siblings.contains(browserMarker) { return false }
            if hasEvidence(siblings, besides: parts[0]) { return true }
        }
        return false
    }

    /// PathGuard allow-list patterns for one search root: each cache name one, two or three folders below it.
    static func allowedPatterns(root: String) -> [String] {
        let base = root.hasSuffix("/") ? String(root.dropLast()) : root
        return caches.flatMap { cache in
            ["\(base)/*/\(cache.path)", "\(base)/*/*/\(cache.path)", "\(base)/*/*/*/\(cache.path)"]
        }
    }
}
