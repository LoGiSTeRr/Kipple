import XCTest
@testable import KippleCore

/// A developer's Mac in miniature: Remotion, Next.js, Rust and Python projects, an Electron app's caches, a uv cache,
/// an old installer, and plenty of the user's own things that must never be listed.
final class PowerUserTests: XCTestCase {
    private let kb = 200_000   // over DiskScanner.minimumDiscoveredItemBytes

    private func env(_ home: TempHome, fda: Bool = true) -> ScanEnvironment {
        ScanEnvironment(home: home.url, fullDiskAccess: fda, runCommands: false, commandRunner: NoCommands(), measureContext: false)
    }

    /// The bundled catalog, with everything outside the fake home left out (and unused apps, which reads
    /// Spotlight), and no minimum sizes, so small fixtures show.
    private func fixtureCatalog() throws -> CulpritCatalog {
        var catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        catalog.culprits = catalog.culprits
            .filter { $0.detector != .unusedApps && $0.paths.allSatisfy { $0.hasPrefix("~/") } }
            .map { var c = $0; c.minimumBytes = 0; return c }
        return catalog
    }

    private func write(_ home: TempHome, _ relative: String, _ text: String) throws {
        let file = home.path(relative)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }

    /// Everything inside `relative` (and itself) last changed `days` ago.
    private func age(_ home: TempHome, _ relative: String, days: Double) throws {
        let date = Date().addingTimeInterval(-days * 86_400)
        let root = home.path(relative)
        var paths = [root]
        if let e = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) {
            while let url = e.nextObject() as? URL { paths.append(url) }
        }
        for url in paths.reversed() {
            try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        }
    }

    /// The path below the fake home, whichever spelling (/var or /private/var) macOS used.
    private func rel(_ url: URL?, _ home: TempHome) -> String {
        guard let url else { return "" }
        let base = home.url.standardizedFileURL.resolvingSymlinksInPath().path
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        return path.hasPrefix(base + "/") ? String(path.dropFirst(base.count + 1)) : path
    }

    private let slack = "Library/Application Support/Slack"

    private func buildHome() throws -> TempHome {
        let home = try TempHome()
        // Remotion: render bundles in out/, next to the user's own render.
        try write(home, "code/promo/package.json", #"{"name":"promo","dependencies":{"remotion":"4.0.0","@remotion/cli":"4.0.0","react":"18.3.0"}}"#)
        try write(home, "code/promo/remotion.config.ts", "export {}")
        try home.makeFile("code/promo/out/bundle-intro/bundle.js", bytes: kb)
        try home.makeFile("code/promo/out/bundle-intro/bundle.js.map", bytes: kb)
        try home.makeFile("code/promo/out/bundle-intro/public/clip.mp4", bytes: kb)
        try home.makeFile("code/promo/out/bundle-outro/123.bundle.js", bytes: kb)
        try home.makeFile("code/promo/out/bundle-notes/notes.txt", bytes: kb)      // no webpack bundle inside
        try home.makeFile("code/promo/out/final.mp4", bytes: kb)                   // the user's render
        try home.makeFile("code/promo/src/Video.tsx", bytes: 2_000)
        try home.makeFile("code/promo/node_modules/remotion/index.js", bytes: kb)
        // out/bundle-* without Remotion in package.json: not proof enough.
        try write(home, "code/other/package.json", #"{"name":"other","dependencies":{"left-pad":"1.3.0"}}"#)
        try home.makeFile("code/other/out/bundle-x/bundle.js", bytes: kb)
        // Next.js, worked on today.
        try write(home, "code/site/package.json", #"{"name":"site","dependencies":{"next":"15.0.0"}}"#)
        try write(home, "code/site/next.config.js", "module.exports = {}")
        try write(home, "code/site/pnpm-lock.yaml", "lockfileVersion: '9.0'")
        try home.makeFile("code/site/.next/cache/webpack/client.pack", bytes: kb)
        try home.makeFile("code/site/.next-stale-1700000000/server/app.js", bytes: kb)
        try home.makeFile("code/site/node_modules/next/dist/index.js", bytes: kb)
        try home.makeFile("code/site/app/page.tsx", bytes: 2_000)
        try home.makeFile("code/site/dist/index.html", bytes: kb)                  // a generic dist: never
        // Rust, untouched for two months.
        try write(home, "code/rusty/Cargo.toml", "[package]\nname = \"rusty\"\n")
        try write(home, "code/rusty/target/CACHEDIR.TAG", "Signature: 8a477f597d28d172789f06886806bc55")
        try home.makeFile("code/rusty/target/debug/rusty", bytes: kb)
        try home.makeFile("code/rusty/src/main.rs", bytes: 2_000)
        try age(home, "code/rusty", days: 60)
        // Python with a virtual environment, and the user's data beside it.
        try write(home, "code/ml/pyproject.toml", "[project]\nname = \"ml\"\n")
        try write(home, "code/ml/uv.lock", "version = 1")
        try write(home, "code/ml/.venv/pyvenv.cfg", "home = /usr/bin")
        try home.makeFile("code/ml/.venv/lib/python3.12/site-packages/numpy/core.so", bytes: kb)
        try home.makeFile("code/ml/data/train.csv", bytes: kb)
        // A "venv" folder without pyvenv.cfg isn't proven.
        try write(home, "code/ml2/requirements.txt", "numpy")
        try home.makeFile("code/ml2/venv/lib/helper.py", bytes: kb)
        // A git repository with only source, and a build folder that isn't Gradle's.
        try home.makeFile("code/gitrepo/.git/objects/pack/pack-1.pack", bytes: kb)
        try home.makeFile("code/gitrepo/src/main.c", bytes: kb)
        try home.makeFile("code/gitrepo/build/main.o", bytes: kb)
        // A project in Documents: found only with Full Disk Access.
        try write(home, "Documents/work/app/package.json", "{}")
        try home.makeFile("Documents/work/app/node_modules/a/index.js", bytes: kb)
        try home.makeFile("Documents/report.docx", bytes: kb)
        // Project-looking folders in places that are never searched, and the home folder itself.
        try write(home, "Library/Application Support/SomeTool/package.json", "{}")
        try home.makeFile("Library/Application Support/SomeTool/node_modules/x.js", bytes: kb)
        try write(home, ".config/tool/package.json", "{}")
        try home.makeFile(".config/tool/node_modules/x.js", bytes: kb)
        try write(home, ".ssh/package.json", "{}")
        try home.makeFile(".ssh/node_modules/x.js", bytes: kb)
        try write(home, "package.json", "{}")
        try home.makeFile("node_modules/x/index.js", bytes: kb)
        // Videos and photos.
        try home.makeFile("Movies/Vacation/clip.mp4", bytes: kb)
        try home.makeFile("Videos/render.mp4", bytes: kb)
        // A uv cache, a pnpm store with a tool installed for the whole Mac, and an old installer.
        try home.makeFile(".cache/uv/archive-v0/abc/numpy.so", bytes: kb)
        try home.makeFile("Library/pnpm/store/v11/links/@/tool/1.0.0/abc/node_modules/tool/cli.js", bytes: kb)
        try home.makeFile("Downloads/OldApp-1.2.dmg", bytes: kb)
        try home.makeFile("Downloads/notes.txt", bytes: kb)
        // An Electron app: caches, and its data beside them.
        try home.makeFile("\(slack)/Cache/Cache_Data/data_0", bytes: kb)
        try home.makeFile("\(slack)/Code Cache/js/abc", bytes: kb)
        try home.makeFile("\(slack)/GPUCache/data_1", bytes: kb)
        try home.makeFile("\(slack)/Service Worker/CacheStorage/abc/blob", bytes: kb)
        try home.makeFile("\(slack)/Service Worker/Database/LOG", bytes: kb)
        try home.makeFile("\(slack)/Local Storage/leveldb/000003.log", bytes: kb)
        try home.makeFile("\(slack)/Cookies", bytes: 20_000)
        try home.makeFile("\(slack)/Crashpad/completed/dump.dmp", bytes: kb)
        try home.makeFile("\(slack)/Partitions/workspace/Cache/data", bytes: kb)
        try home.makeFile("\(slack)/Partitions/workspace/Local Storage/leveldb/1.log", bytes: 20_000)
        // A "Cache" folder outside a Chromium profile, a browser, an unknown browser, Kipple, a protected folder.
        try home.makeFile("Library/Application Support/Notes Plus/Cache/important.db", bytes: kb)
        for folder in ["Google/Chrome/Default", "NewBrowser/Default", "Kipple", "AddressBook"] {
            try home.makeFile("Library/Application Support/\(folder)/Cache/x", bytes: kb)
            try home.makeFile("Library/Application Support/\(folder)/Local Storage/x", bytes: 20_000)
        }
        try home.makeFile("Library/Application Support/NewBrowser/Default/Login Data", bytes: 20_000)
        return home
    }

    /// The user's own things: never an item, never allowed by the guard.
    private let userContent = [
        "code/promo/out/final.mp4", "code/promo/out", "code/promo/src", "code/promo", "code/promo/out/bundle-notes",
        "code/promo/out/bundle-intro/bundle.js", "code/other/out/bundle-x", "code/site", "code/site/app",
        "code/site/dist", "code/ml/data", "code/ml2/venv", "code/gitrepo", "code/gitrepo/build", "code/gitrepo/src",
        "Documents/report.docx", "Movies/Vacation", "Videos/render.mp4", "Downloads/notes.txt", "node_modules",
        ".ssh/node_modules", ".config/tool/node_modules", "Library/Application Support/SomeTool/node_modules",
        "Library/Application Support/Slack", "Library/Application Support/Slack/Local Storage",
        "Library/Application Support/Slack/Cookies", "Library/Application Support/Slack/Service Worker/Database",
        "Library/Application Support/Slack/Cache/Cache_Data", "Library/Application Support/Notes Plus/Cache",
        "Library/Application Support/Google/Chrome/Default/Cache", "Library/Application Support/NewBrowser/Default/Cache",
        "Library/Application Support/Kipple/Cache", "Library/Application Support/AddressBook/Cache",
    ]

    func testAPowerUsersMacIsExplainedAndNothingOfTheirsIsListed() async throws {
        let home = try buildHome()
        let catalog = try fixtureCatalog()
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        func items(_ id: String) -> [ScanItem] { report.results.first { $0.culprit.id == id }?.items ?? [] }

        // Build output, one item per folder, under its project's name.
        let projects = Dictionary(uniqueKeysWithValues: items("project-build-files").map { ($0.title, $0) })
        XCTAssertEqual(Set(projects.keys), [
            "promo: out/bundle-intro", "promo: out/bundle-outro", "promo: node_modules",
            "site: .next", "site: .next-stale-1700000000", "site: node_modules",
            "rusty: target", "ml: .venv", "app: node_modules",
        ])
        XCTAssertEqual(rel(projects["promo: out/bundle-intro"]?.url, home), "code/promo/out/bundle-intro")
        XCTAssertEqual(rel(projects["app: node_modules"]?.url, home), "Documents/work/app/node_modules")
        // Untouched for 60 days: ticked. Worked on today: listed, not ticked.
        XCTAssertEqual(projects["rusty: target"]?.isSuggested, true)
        for title in ["site: .next", "site: node_modules", "promo: node_modules", "ml: .venv"] {
            XCTAssertEqual(projects[title]?.isSuggested, false, title)
        }
        XCTAssertEqual(projects["site: node_modules"]?.subtitle?.hasPrefix("Comes back with pnpm install"), true)
        XCTAssertEqual(projects["ml: .venv"]?.subtitle?.hasPrefix("Comes back with uv sync"), true)
        XCTAssertEqual(projects["rusty: target"]?.subtitle?.contains("project last changed"), true)
        XCTAssertNil(projects["rusty: target"]?.modified, "the project's date is in the subtitle, not the folder's")

        // Electron caches, only the cache folders, with Slack's bundle ID for its name, icon and "quit it first".
        let caches = items("app-support-caches")
        XCTAssertEqual(Set(caches.map { rel($0.url, home) }), Set([
            "Cache", "Code Cache", "GPUCache", "Service Worker/CacheStorage", "Crashpad/completed",
            "Partitions/workspace/Cache",
        ].map { "\(slack)/\($0)" }))
        XCTAssertTrue(caches.allSatisfy { $0.bundleID == "com.tinyspeck.slackmacgap" })
        XCTAssertTrue(caches.allSatisfy(\.isSuggested))

        XCTAssertEqual(Set(items("uv-cache").map(\.title)), ["uv", "pnpm"], "explained, never moved: each has its own command")
        XCTAssertFalse(items("package-caches").contains { rel($0.url, home).contains("pnpm/store") }, "global pnpm tools live in it")
        XCTAssertEqual(items("downloads-installers").map(\.title), ["OldApp-1.2"])
        XCTAssertFalse(items("downloads-installers").contains { $0.isSuggested }, "never pre-ticked")

        // Nothing of the user's is listed anywhere.
        let listed = report.results.flatMap(\.items).map { rel($0.url, home) }
        for path in userContent {
            XCTAssertFalse(listed.contains(path), "\(path) must not be listed")
        }
        for path in listed {
            for protected in [".ssh", "Library/Application Support/Kipple", "Library/Application Support/AddressBook",
                              "Library/Application Support/Google", "Library/Application Support/NewBrowser"] {
                XCTAssertFalse(path.hasPrefix(protected), "\(path) is in \(protected)")
            }
        }

        // The guard allows exactly what was listed: every item under its own culprit, nothing of the user's.
        let pathGuard = PathGuard(culprits: catalog.culprits, home: home.url)
        for result in report.found where result.culprit.fix == .trash {
            for item in result.items {
                guard let url = item.url else { continue }
                XCTAssertEqual(pathGuard.check(url, culprit: result.culprit), .allowed, "\(result.culprit.id): \(rel(url, home))")
            }
        }
        // (Leftovers is left out here: its allow-list is all of Application Support on purpose, and its own scan
        // rules decide which folders it lists; it listed none of these.)
        for path in userContent {
            for culprit in catalog.culprits where culprit.id != "leftovers" {
                XCTAssertFalse(pathGuard.check(home.path(path), culprit: culprit).isAllowed, "\(culprit.id) must refuse \(path)")
            }
        }
        // A project item isn't allowed under another culprit.
        let target = try XCTUnwrap(projects["rusty: target"]?.url)
        XCTAssertFalse(pathGuard.check(target, culpritID: "app-support-caches").isAllowed)
        XCTAssertEqual(pathGuard.check(target, culpritID: "project-build-files"), .allowed)
    }

    func testWithoutFullDiskAccessDocumentsAndDownloadsAreNeverOpened() async throws {
        let home = try buildHome()
        let report = try await DiskScanner(catalog: try fixtureCatalog(), environment: env(home, fda: false)).scan()
        let projects = report.results.first { $0.culprit.id == "project-build-files" }?.items ?? []
        XCTAssertFalse(projects.contains { $0.title == "app: node_modules" })
        XCTAssertTrue(projects.contains { $0.title == "rusty: target" })
        XCTAssertEqual(report.results.first { $0.culprit.id == "downloads-installers" }?.status, .needsFullDiskAccess)
    }

    func testACacheInsideALeftoverIsCountedOnce() async throws {
        let home = try TempHome()
        let app = "Library/Application Support/com.gone.electronapp"
        try home.makeFile("\(app)/Cache/data", bytes: kb)
        try home.makeFile("\(app)/Local Storage/leveldb/1.log", bytes: 20_000)
        try home.makeFile("\(app)/settings.bin", bytes: 150_000)
        try age(home, app, days: 200)
        let catalog = try fixtureCatalog()
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        let cache = try XCTUnwrap(report.results.first { $0.culprit.id == "app-support-caches" }?.items.first)
        XCTAssertEqual(rel(cache.url, home), "\(app)/Cache")
        let leftover = try XCTUnwrap(report.results.first { $0.culprit.id == "leftovers" }?.items.first)
        XCTAssertEqual(rel(leftover.url, home), app)
        XCTAssertLessThan(leftover.bytes, Int64(kb), "the cache is counted under app caches, not again in the leftover")
        XCTAssertGreaterThan(leftover.bytes, 150_000)
    }

    /// Cursor keeps its chats in the same folder as its caches: the caches may go, the chats are only explained. And when
    /// the apps are long gone, their folders still aren't leftovers: a chat can't be downloaded again.
    func testChatsOfCodingToolsStayWhenTheCachesBesideThemGo() async throws {
        let home = try TempHome()
        let cursor = "Library/Application Support/Cursor"
        let chats = [
            "\(cursor)/User/globalStorage/state.vscdb", "\(cursor)/User/workspaceStorage/ab12/state.vscdb",
            ".grok/agent-host-daemon/chats.db", ".codex/sessions/2026/12/rollout.jsonl",
            ".codex/archived_sessions/old.jsonl", ".claude/projects/-code-site/1.jsonl",
        ]
        for chat in chats { try home.makeFile(chat, bytes: kb) }
        for cache in ["Cache", "Code Cache", "CachedData"] { try home.makeFile("\(cursor)/\(cache)/data", bytes: kb) }
        try home.makeFile("\(cursor)/Local Storage/leveldb/1.log", bytes: 20_000)
        for folder in [cursor, ".grok", ".codex", ".claude"] { try age(home, folder, days: 200) }

        let catalog = try fixtureCatalog()
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        func items(_ id: String) -> [ScanItem] { report.results.first { $0.culprit.id == id }?.items ?? [] }

        XCTAssertEqual(Set(items("app-support-caches").map { rel($0.url, home) }),
                       ["\(cursor)/Cache", "\(cursor)/Code Cache", "\(cursor)/CachedData"])
        XCTAssertEqual(items("ai-coding-chats").count, 6, "every place with chats is shown, with its size")
        for result in report.results where result.culprit.risk != .guideOnly {
            for path in result.items.map({ rel($0.url, home) }) {
                XCTAssertFalse(chats.contains { $0 == path || $0.hasPrefix(path + "/") }, "\(result.culprit.id) lists \(path)")
            }
        }
        // And if a list were ever wrong, the guard still refuses to move one. (Leftovers: see above.)
        let pathGuard = PathGuard(culprits: catalog.culprits, home: home.url)
        for chat in chats {
            for culprit in catalog.culprits where culprit.id != "leftovers" {
                XCTAssertFalse(pathGuard.check(home.path(chat), culprit: culprit).isAllowed, "\(culprit.id) must refuse \(chat)")
            }
        }
    }

    // MARK: Project build files

    func testGradleCocoaPodsSwiftAndDartProjects() throws {
        let home = try TempHome()
        try write(home, "dev/android/settings.gradle.kts", "")
        try home.makeFile("dev/android/build/tmp/x", bytes: 10)
        try home.makeFile("dev/android/.gradle/8.5/x", bytes: 10)
        try write(home, "dev/ios/Podfile", "")
        try home.makeFile("dev/ios/Pods/Manifest.lock", bytes: 10)
        try write(home, "dev/pkg/Package.swift", "")
        try home.makeFile("dev/pkg/.build/debug/x", bytes: 10)
        try write(home, "dev/flutterapp/pubspec.yaml", "")
        try home.makeFile("dev/flutterapp/.dart_tool/x", bytes: 10)
        try home.makeFile("dev/flutterapp/build/app.apk", bytes: 10)     // Flutter's build: not proven by Gradle
        try home.makeFile("dev/xc/My.xcodeproj/project.pbxproj", bytes: 10)
        try home.makeFile("dev/xc/DerivedData/Build/Products/x", bytes: 10)
        // The home folder is never a project: ~/.gradle stays even with a Gradle file beside it.
        try write(home, "build.gradle", "")
        try home.makeFile(".gradle/caches/x", bytes: 10)

        let found = ProjectBuildFiles.find(home: home.url, fullDiskAccess: true, claimed: [])
        XCTAssertEqual(Set(found.map { rel($0.url, home) }), [
            "dev/android/build", "dev/android/.gradle", "dev/ios/Pods", "dev/pkg/.build", "dev/flutterapp/.dart_tool",
            "dev/xc/DerivedData",
        ])
        let homeComps = PathGuard.components(PathGuard.canonicalPath(home.url.path))
        XCTAssertFalse(ProjectBuildFiles.isArtifact(homeComps + [".gradle"], home: homeComps))
        XCTAssertFalse(ProjectBuildFiles.isArtifact(homeComps + ["dev", "flutterapp", "build"], home: homeComps))
        XCTAssertTrue(ProjectBuildFiles.isArtifact(homeComps + ["dev", "android", "build"], home: homeComps))
    }

    func testClaimedFoldersAndDeepFoldersAreNotSearched() throws {
        let home = try TempHome()
        try write(home, "go/pkg/mod/github.com/x/y/package.json", "{}")
        try home.makeFile("go/pkg/mod/github.com/x/y/node_modules/z.js", bytes: 10)
        try write(home, "a/b/c/d/e/f/g/package.json", "{}")                 // the project is 7 folders down
        try home.makeFile("a/b/c/d/e/f/g/node_modules/z.js", bytes: 10)
        let claimed = PathKey.variants(of: home.path("go/pkg/mod").path)
        XCTAssertTrue(ProjectBuildFiles.find(home: home.url, fullDiskAccess: true, claimed: claimed).isEmpty)
    }

    func testTheGuardRechecksTheProofBeforeMoving() throws {
        let home = try TempHome()
        try write(home, "code/app/package.json", "{}")
        try home.makeFile("code/app/node_modules/x.js", bytes: 10)
        let culprit = Culprit(id: "p", name: "P", summary: "s", risk: .review, detector: .projectBuildFiles)
        let pathGuard = PathGuard(culprits: [culprit], home: home.url)
        XCTAssertEqual(pathGuard.check(home.path("code/app/node_modules"), culprit: culprit), .allowed)
        // The package.json went away since the scan: no longer proven.
        try FileManager.default.removeItem(at: home.path("code/app/package.json"))
        XCTAssertFalse(pathGuard.check(home.path("code/app/node_modules"), culprit: culprit).isAllowed)
        XCTAssertFalse(pathGuard.check(home.path("Library/x/node_modules"), culprit: culprit).isAllowed)
    }

    // MARK: Unused apps

    private func makeApp(_ home: TempHome, _ relative: String, id: String?) throws {
        let app = try home.makeDir(relative)
        try home.makeFile("\(relative)/Contents/MacOS/binary", bytes: 1_000)
        guard let id else { return }
        let plist: [String: Any] = ["CFBundleIdentifier": id, "CFBundleName": app.deletingPathExtension().lastPathComponent]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: app.appendingPathComponent("Contents/Info.plist"))
    }

    func testUnusedAppsAreOldUnusedAndNotApplesNotRunningNotUnknown() throws {
        let home = try TempHome()
        let apps: [(String, String?, Double?)] = [
            ("Applications/Old.app", "com.vendor.old", 400),
            ("Applications/Recent.app", "com.vendor.recent", 10),
            ("Applications/Pages.app", "com.apple.iWork.Pages", 400),
            ("Applications/Running.app", "com.vendor.running", 400),
            ("Applications/Unknown.app", "com.vendor.unknown", nil),
            ("Applications/Kipple.app", "app.kipple.Kipple", 400),
            ("Applications/NoID.app", nil, 400),
            ("Applications/Vendor Suite/Suite.app", "com.vendor.suite", 300),
        ]
        var lastUsed: [String: Date] = [:]
        for (path, id, days) in apps {
            try makeApp(home, path, id: id)
            if let days { lastUsed[(path as NSString).lastPathComponent] = Date().addingTimeInterval(-days * 86_400) }
        }
        let culprit = Culprit(id: "unused", name: "U", category: .leftovers, summary: "s", risk: .review,
                              detector: .unusedApps, paths: ["~/Applications"],
                              needsAdmin: true, adminReason: "Finder may ask for your password.")
        let running = [home.path("Applications/Running.app").path + "/Contents/MacOS/binary"]
        let resolved = DiskScanner.resolveUnusedApps(culprit, env: env(home), claimed: [],
                                                     lastUsed: { lastUsed[$0.lastPathComponent] }, running: running)
        let items = resolved.result.items
        XCTAssertEqual(Set(items.map(\.title)), ["Old", "Suite"])
        XCTAssertTrue(items.allSatisfy { !$0.isSuggested }, "never pre-ticked")
        XCTAssertTrue(items.allSatisfy { $0.subtitle?.hasPrefix("Last opened ") == true })
        XCTAssertEqual(Set(items.compactMap(\.bundleID)), ["com.vendor.old", "com.vendor.suite"])

        let pathGuard = PathGuard(culprits: [culprit], home: home.url)
        XCTAssertEqual(pathGuard.check(home.path("Applications/Old.app"), culprit: culprit), .allowed)
        XCTAssertEqual(pathGuard.check(home.path("Applications/Vendor Suite/Suite.app"), culprit: culprit), .allowed)
        for refused in ["Applications/Pages.app", "Applications/Kipple.app", "Applications/NoID.app",
                        "Applications/Old.app/Contents", "Applications/Vendor Suite", "Applications"] {
            XCTAssertFalse(pathGuard.check(home.path(refused), culprit: culprit).isAllowed, refused)
        }
    }

    // MARK: Electron caches

    func testOnlyCachesInAChromiumProfileCount() throws {
        let home = try TempHome()
        let profile = "Library/Application Support/Discordish"
        try home.makeFile("\(profile)/GPUCache/x", bytes: 10)
        try home.makeFile("\(profile)/Local Storage/x", bytes: 10)
        try home.makeFile("Library/Application Support/Plain/GPUCache/x", bytes: 10)
        XCTAssertTrue(AppSupportCaches.isCacheFolder(home.path("\(profile)/GPUCache")))
        XCTAssertFalse(AppSupportCaches.isCacheFolder(home.path("Library/Application Support/Plain/GPUCache")),
                       "no other Chromium files beside it")
        XCTAssertFalse(AppSupportCaches.isCacheFolder(home.path("\(profile)/Local Storage")))
        let index = InstalledAppIndex(bundleIDs: ["com.hnc.discordish"], bundleIDsByName: ["Discordish": "com.hnc.discordish"])
        XCTAssertEqual(AppSupportCaches.bundleID(forFolder: "discordish", installed: index), "com.hnc.discordish")
        XCTAssertEqual(AppSupportCaches.bundleID(forFolder: "Code", installed: InstalledAppIndex(bundleIDs: [])), "com.microsoft.VSCode")
        XCTAssertEqual(AppSupportCaches.bundleID(forFolder: "com.figma.Desktop", installed: InstalledAppIndex(bundleIDs: [])), "com.figma.Desktop")
    }

    // MARK: Explained space

    func testExplainedSpaceIsCulpritsContextAndMacOSOverUsed() {
        let culprit = Culprit(id: "c", name: "C", summary: "s")
        let report = ScanReport(
            results: [CulpritResult(culprit: culprit, status: .found, items: [ScanItem(id: "a", title: "a", bytes: 300)])],
            context: [ContextBucket(id: "apps", name: "Apps", symbol: "x", bytes: 200)],
            disk: DiskInfo(totalBytes: 2_000, availableBytes: 1_000), fullDiskAccess: true, duration: 0, systemBytes: 100
        )
        // Used 1,000: 300 found + 200 apps + 100 macOS = 600 explained, 400 nothing names.
        XCTAssertEqual(report.explainedBytes, 600)
        XCTAssertEqual(report.explainedBytes + report.privateBytes, 1_000)
        XCTAssertEqual(report.explainedFraction ?? -1, 0.6, accuracy: 0.0001)

        let over = ScanReport(results: [], context: [ContextBucket(id: "a", name: "A", symbol: "x", bytes: 5_000)],
                              disk: DiskInfo(totalBytes: 2_000, availableBytes: 1_000), fullDiskAccess: true, duration: 0)
        XCTAssertEqual(over.explainedFraction, 1, "never more than all of it")
        let noDisk = ScanReport(results: [], context: [], disk: nil, fullDiskAccess: true, duration: 0)
        XCTAssertNil(noDisk.explainedFraction)
        XCTAssertEqual(noDisk.explainedBytes, 0)
    }

    func testGroupCandidatesKnowEachMembersSize() throws {
        let a = URL(fileURLWithPath: "/x/bundle-a"), b = URL(fileURLWithPath: "/x/bundle-b")
        let c = SpaceCandidate(id: "c1", kind: .group, url: URL(fileURLWithPath: "/x"), members: [a, b], bytes: 30,
                               memberBytes: [20, 10])
        XCTAssertEqual(c.bytes(ofMember: b), 10)
        let decoded = try JSONDecoder().decode(SpaceCandidate.self, from: JSONEncoder().encode(c))
        XCTAssertEqual(decoded.memberBytes, [20, 10])
        // Saved before memberBytes existed: still decodes, sizes unknown.
        let old = #"{"id":"c1","kind":"group","url":"file:///x","members":["file:///x/bundle-a"],"bytes":5}"#
        let legacy = try JSONDecoder().decode(SpaceCandidate.self, from: Data(old.utf8))
        XCTAssertEqual(legacy.memberBytes, [])
        XCTAssertNil(legacy.bytes(ofMember: a))
    }
}
