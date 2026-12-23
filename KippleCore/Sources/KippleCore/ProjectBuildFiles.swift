import Foundation
import Darwin

/// Rebuildable build output inside code projects anywhere in the home folder: node_modules, Next.js's .next,
/// Remotion render bundles, Rust's target, Python virtual environments, CocoaPods, Gradle and more.
///
/// Rules (the same test runs when scanning and again in `PathGuard` right before anything is moved):
/// - Only folders with an exact, well-known name, and only with proof next to them that a tool made them:
///   node_modules needs a package.json beside it, target needs a Cargo.toml (and Cargo's own files inside), a
///   virtual environment needs its pyvenv.cfg, Gradle's build folder needs a Gradle file. Never a generic `dist`,
///   `build` or `out`: a Remotion bundle is only `out/bundle-*` with a webpack bundle in it, in a project whose
///   package.json depends on Remotion.
/// - The search starts in the home folder, at most `maxDepth` folders deep, never in ~/Library, ~/Applications,
///   hidden folders, app bundles and other packages, media libraries, cloud-only folders, Python or conda
///   environments, or anything a catalog culprit claims. Without Full Disk Access it never opens Desktop,
///   Documents or Downloads (macOS would show a permission prompt). It never goes inside node_modules or
///   anything it reports.
/// - The home folder itself is never a project (so ~/.gradle or a ~/.venv are never touched as "build output").
/// - Bounded (`maxFolders` listings) and cancellable. Nothing is measured here; the scan measures the items.
public enum ProjectBuildFiles {
    public static let maxDepth = 6
    public static let maxFolders = 25_000
    /// Projects unchanged for this long are pre-ticked; newer ones are listed but left for the user to pick.
    public static let inactiveDays: Double = 30

    public enum Kind: String, Sendable, CaseIterable {
        case nodeModules, nextBuild, nextStale, nuxt, svelteKit, turbo, parcelCache, vite, expo, angular
        case remotionBundle, rustTarget, pythonVenv, pods, swiftBuild, xcodeDerivedData, dartTool
        case gradleCache, gradleBuild
    }

    public struct Artifact: Sendable, Equatable {
        public var url: URL
        public var kind: Kind
        /// The project folder (for a Remotion bundle, the folder that holds `out`).
        public var project: URL
        /// What brings it back, in words: "Comes back with npm install".
        public var rebuild: String
        /// The newest change to the project's own files (build output, node_modules and hidden files left out).
        public var projectChanged: Date?

        /// What the item is called after the project's name: "node_modules", ".next", "out/bundle-intro".
        public var label: String {
            kind == .remotionBundle ? "out/\(url.lastPathComponent)" : url.lastPathComponent
        }
    }

    // MARK: - Finding

    public static func find(home: URL, fullDiskAccess: Bool, claimed: Set<String>) -> [Artifact] {
        var search = Search(home: home, fullDiskAccess: fullDiskAccess, claimed: claimed)
        search.visit(home, depth: 0)
        return search.found
    }

    struct Search {
        let home: URL
        let fullDiskAccess: Bool
        let claimed: Set<String>
        var foldersListed = 0
        var stopped = false
        var found: [Artifact] = []

        mutating func visit(_ dir: URL, depth: Int) {
            guard !stopped else { return }
            if foldersListed >= ProjectBuildFiles.maxFolders || Task.isCancelled {
                stopped = true
                return
            }
            guard let kids = ProjectBuildFiles.entries(of: dir) else { return }
            foldersListed += 1
            let names = Set(kids.map(\.name))
            // A Python or conda environment isn't a project, and everything inside it belongs to it.
            if names.contains("pyvenv.cfg") || names.contains("conda-meta") { return }

            var skip = Set<String>()
            if depth >= 1 {
                var artifacts: [(URL, Kind)] = []
                for kid in kids where kid.isDirectory && !claimed.contains(kid.url.path) {
                    if let kind = ProjectBuildFiles.classify(name: kid.name, at: kid.url, siblings: names) {
                        artifacts.append((kid.url, kind))
                        skip.insert(kid.name)
                    }
                }
                let bundles = ProjectBuildFiles.remotionBundles(in: dir, siblings: names).filter { !claimed.contains($0.path) }
                if !bundles.isEmpty {
                    // A Remotion project's out folder holds its renders: never searched, and not counted as a change.
                    skip.insert("out")
                    artifacts += bundles.map { ($0, Kind.remotionBundle) }
                }
                if !artifacts.isEmpty {
                    let changed = ProjectBuildFiles.lastChange(of: dir, kids: kids, skipping: skip)
                    for (url, kind) in artifacts {
                        found.append(Artifact(url: url, kind: kind, project: dir,
                                              rebuild: ProjectBuildFiles.rebuildHint(kind, siblings: names),
                                              projectChanged: changed))
                    }
                }
            }
            guard depth < ProjectBuildFiles.maxDepth else { return }
            for kid in kids where kid.isDirectory && !skip.contains(kid.name) {
                guard ProjectBuildFiles.shouldSearch(kid, depth: depth + 1, fullDiskAccess: fullDiskAccess,
                                                     claimed: claimed) else { continue }
                visit(kid.url, depth: depth + 1)
                if stopped { return }
            }
        }
    }

    /// Folders never searched: the build output and package folders of every ecosystem (they're full of other
    /// projects' files), plus folders that only hold tools.
    static let neverSearched: Set<String> = [
        "node_modules", "bower_components", "site-packages", "dist-packages", "__pycache__", "Pods", "DerivedData",
        "target", "vendor",
    ]

    /// Should the search open this folder? `depth` is the folder's own depth (1 = a child of the home folder).
    static func shouldSearch(_ entry: Entry, depth: Int, fullDiskAccess: Bool, claimed: Set<String>) -> Bool {
        let name = entry.name
        if name.hasPrefix(".") || neverSearched.contains(name) { return false }
        if entry.isPackage || UnknownSpaceFinder.packageExtensions.contains(entry.url.pathExtension.lowercased()) {
            return false
        }
        if claimed.contains(entry.url.path) || MediaLibrary.isAppManaged(entry.url) { return false }
        if depth == 1 {
            let lower = name.lowercased()
            if lower == "library" || lower == "applications" { return false }
            // Without Full Disk Access these three make macOS show a permission prompt.
            if !fullDiskAccess && ["desktop", "documents", "downloads"].contains(lower) { return false }
        }
        // Never list a cloud-only folder: that would make macOS fetch it from the network.
        return !SizeMeasurer.isDataless(entry.url.path)
    }

    // MARK: - What counts as build output

    static let gradleMarkers: Set<String> = ["build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts"]

    static let javaScriptCaches: [String: Kind] = [
        ".next": .nextBuild, ".nuxt": .nuxt, ".svelte-kit": .svelteKit, ".turbo": .turbo,
        ".parcel-cache": .parcelCache, ".vite": .vite, ".expo": .expo, ".angular": .angular,
    ]

    /// The kind of build output a folder is, from its name and the files beside it. Nil for anything else.
    static func classify(name: String, at url: URL, siblings: Set<String>) -> Kind? {
        let hasPackage = siblings.contains("package.json")
        switch name {
        case "node_modules":
            return hasPackage ? .nodeModules : nil
        case "target":
            guard siblings.contains("Cargo.toml") else { return nil }
            return containsAny(url, ["CACHEDIR.TAG", ".rustc_info.json", "debug", "release"]) ? .rustTarget : nil
        case ".venv", "venv":
            return isRegularFile(url.appendingPathComponent("pyvenv.cfg")) ? .pythonVenv : nil
        case "Pods":
            return siblings.contains("Podfile") ? .pods : nil
        case ".build":
            return siblings.contains("Package.swift") ? .swiftBuild : nil
        case "DerivedData":
            let xcode = siblings.contains { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") }
            return xcode && containsAny(url, ["Build", "Index.noindex", "ModuleCache.noindex"]) ? .xcodeDerivedData : nil
        case ".dart_tool":
            return siblings.contains("pubspec.yaml") ? .dartTool : nil
        case ".gradle":
            return siblings.isDisjoint(with: gradleMarkers) ? nil : .gradleCache
        case "build":
            return siblings.isDisjoint(with: gradleMarkers) ? nil : .gradleBuild
        default:
            break
        }
        if let kind = javaScriptCaches[name] { return hasPackage ? kind : nil }
        if name.hasPrefix(".next-stale") { return hasPackage ? .nextStale : nil }
        return nil
    }

    /// Remotion render bundles in a project: `out/bundle-*` folders holding a webpack bundle, in a project whose
    /// package.json depends on Remotion.
    static func remotionBundles(in project: URL, siblings: Set<String>) -> [URL] {
        guard siblings.contains("package.json"), siblings.contains("out") else { return [] }
        let out = project.appendingPathComponent("out", isDirectory: true)
        guard isRealDirectory(out) else { return [] }
        let bundles = listNames(out)
            .filter { $0.hasPrefix("bundle-") }
            .sorted()
            .map { out.appendingPathComponent($0, isDirectory: true) }
            .filter { isRealDirectory($0) && isRemotionBundle($0) }
        guard !bundles.isEmpty, dependsOnRemotion(project) else { return [] }
        return bundles
    }

    static func isRemotionBundle(_ url: URL) -> Bool {
        listNames(url).contains { $0 == "bundle.js" || $0.hasSuffix(".bundle.js") }
    }

    static func dependsOnRemotion(_ project: URL) -> Bool {
        let deps = packageDependencies(project.appendingPathComponent("package.json")) ?? []
        return deps.contains { $0 == "remotion" || $0.hasPrefix("@remotion/") }
    }

    /// The dependency names in a package.json. Nil when it can't be read, or when reading it would download it
    /// (a cloud-only file) or it's unreasonably big.
    static func packageDependencies(_ file: URL) -> [String]? {
        var st = stat()
        guard lstat(file.path, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG,
              st.st_flags & SizeMeasurer.datalessFlag == 0, st.st_size < 5_000_000,
              let data = try? Data(contentsOf: file),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        var names: [String] = []
        for key in ["dependencies", "devDependencies", "peerDependencies", "optionalDependencies"] {
            if let deps = json[key] as? [String: Any] { names += deps.keys }
        }
        return names
    }

    /// What brings it back, in words.
    static func rebuildHint(_ kind: Kind, siblings: Set<String>) -> String {
        switch kind {
        case .nodeModules:
            let tool = siblings.contains("pnpm-lock.yaml") ? "pnpm install"
                : siblings.contains("yarn.lock") ? "yarn install"
                : (siblings.contains("bun.lockb") || siblings.contains("bun.lock")) ? "bun install"
                : "npm install"
            return "Comes back with \(tool)"
        case .nextBuild: return "Next.js makes it again on the next build"
        case .nextStale: return "An old Next.js build folder nothing uses"
        case .nuxt: return "Nuxt makes it again on the next build"
        case .svelteKit: return "SvelteKit makes it again on the next build"
        case .turbo: return "Turborepo's cache, made again on the next build"
        case .parcelCache: return "Parcel's cache, made again on the next build"
        case .vite: return "Vite's cache, made again on the next run"
        case .expo: return "Expo makes it again on the next start"
        case .angular: return "Angular's cache, made again on the next build"
        case .remotionBundle: return "A Remotion render bundle, made again on the next render"
        case .rustTarget: return "Comes back with cargo build"
        case .pythonVenv:
            if siblings.contains("uv.lock") { return "Comes back with uv sync" }
            if siblings.contains("poetry.lock") { return "Comes back with poetry install" }
            if siblings.contains("Pipfile") { return "Comes back with pipenv install" }
            if siblings.contains("requirements.txt") { return "Make it again, then pip install -r requirements.txt" }
            return "Make it again with python -m venv, then reinstall its packages"
        case .pods: return "Comes back with pod install"
        case .swiftBuild: return "Comes back with swift build"
        case .xcodeDerivedData: return "Xcode makes it again on the next build"
        case .dartTool: return "Comes back with flutter pub get or dart pub get"
        case .gradleCache, .gradleBuild: return "Gradle makes it again on the next build"
        }
    }

    // MARK: - When the project last changed

    /// The newest change among the project folder, its own files and folders, and what's directly inside those
    /// folders (bounded), plus git's index and log. Build output, node_modules and hidden files are left out:
    /// a dev server rewriting .next isn't you working on the project.
    static func lastChange(of project: URL, kids: [Entry], skipping: Set<String>) -> Date? {
        var newest = modificationDate(project)
        func consider(_ date: Date?) {
            guard let date else { return }
            if newest.map({ date > $0 }) ?? true { newest = date }
        }
        var budget = 2_000
        for kid in kids where !skipping.contains(kid.name) && !kid.name.hasPrefix(".") && kid.name != "node_modules" {
            consider(kid.modified)
            guard kid.isDirectory, !kid.isPackage, budget > 0, let inner = entries(of: kid.url) else { continue }
            for grandchild in inner.prefix(budget) where !grandchild.name.hasPrefix(".") && grandchild.name != "node_modules" {
                consider(grandchild.modified)
            }
            budget -= inner.count
        }
        for gitFile in [".git/index", ".git/logs/HEAD"] {
            consider(modificationDate(project.appendingPathComponent(gitFile)))
        }
        return newest
    }

    // MARK: - PathGuard's test

    /// Right now, is this path rebuildable build output of a project inside the home folder? Takes canonical
    /// components (symlinks in parent folders resolved), as PathGuard has them.
    static func isArtifact(_ path: [String], home: [String]) -> Bool {
        guard path.count > home.count, PathGuard.equalPrefix(home, of: path) else { return false }
        let relative = Array(path.dropFirst(home.count))
        let first = relative[0].lowercased()
        if first == "library" || first == "applications" { return false }
        for component in relative.dropLast() where component.hasPrefix(".") || component.lowercased() == "node_modules" {
            return false
        }
        let url = URL(fileURLWithPath: "/" + path.joined(separator: "/"))
        let isBundle = url.lastPathComponent.hasPrefix("bundle-") && url.deletingLastPathComponent().lastPathComponent == "out"
        // The project folder is at least one level below the home folder, and within the search's reach.
        let projectDepth = relative.count - (isBundle ? 2 : 1)
        guard projectDepth >= 1, projectDepth <= maxDepth else { return false }
        return artifactKind(at: url) != nil
    }

    static func artifactKind(at url: URL) -> Kind? {
        guard isRealDirectory(url) else { return nil }
        let name = url.lastPathComponent
        let parent = url.deletingLastPathComponent()
        if name.hasPrefix("bundle-") && parent.lastPathComponent == "out" {
            let project = parent.deletingLastPathComponent()
            let bundles = remotionBundles(in: project, siblings: Set(listNames(project)))
            return bundles.contains { $0.lastPathComponent == name } ? .remotionBundle : nil
        }
        return classify(name: name, at: url, siblings: Set(listNames(parent)))
    }

    // MARK: - Files

    struct Entry: Sendable {
        var name: String
        var url: URL
        /// A real folder (never a symlink).
        var isDirectory: Bool
        var isPackage: Bool
        var modified: Date?
    }

    static let entryKeys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey, .contentModificationDateKey]

    static func entries(of url: URL) -> [Entry]? {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: entryKeys, options: []
        ) else { return nil }
        let keys = Set(entryKeys)
        return urls.map { child in
            let values = try? child.resourceValues(forKeys: keys)
            let isDirectory = values?.isSymbolicLink != true && values?.isDirectory == true
            return Entry(name: child.lastPathComponent, url: child, isDirectory: isDirectory,
                         isPackage: isDirectory && values?.isPackage == true,
                         modified: values?.contentModificationDate)
        }
    }

    static func listNames(_ url: URL) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
    }

    static func containsAny(_ url: URL, _ names: [String]) -> Bool {
        names.contains { PathPattern.probe(url.appendingPathComponent($0).path) == .exists }
    }

    static func isRealDirectory(_ url: URL) -> Bool {
        var st = stat()
        return lstat(url.path, &st) == 0 && (st.st_mode & S_IFMT) == S_IFDIR
    }

    static func isRegularFile(_ url: URL) -> Bool {
        var st = stat()
        return lstat(url.path, &st) == 0 && (st.st_mode & S_IFMT) == S_IFREG
    }

    static func modificationDate(_ url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }
}
