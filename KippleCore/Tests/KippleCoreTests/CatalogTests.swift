import XCTest
@testable import KippleCore

final class CatalogTests: XCTestCase {
    func testBundledCatalogLoadsAndValidates() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        XCTAssertEqual(catalog.schemaVersion, CatalogLoader.supportedSchemaVersion)
        XCTAssertGreaterThan(catalog.culprits.count, 20)

        // Spot-check the spec's must-haves.
        for id in ["xcode-derived-data", "app-caches", "ios-backups", "tm-snapshots", "photos-library",
                   "messages-attachments", "aerial-videos", "aerial-videos-home", "uv-cache", "macos-installers", "trash", "leftovers",
                   "project-build-files", "app-support-caches", "unused-apps", "test-browsers", "jetbrains-caches",
                   "xcode-extras", "android-system-images", "go-module-cache", "spotify-storage",
                   "downloads-installers"] {
            XCTAssertNotNil(catalog.culprit(id: id), "missing \(id)")
        }
    }

    /// "Use Apple's tools" is the label for things Kipple only explains, unless the tool isn't Apple's.
    func testOwnToolItemsAreGuidesInTheCatalog() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        for id in Culprit.ownToolIDs {
            let c = try XCTUnwrap(catalog.culprit(id: id), "missing \(id)")
            XCTAssertEqual(c.risk, .guideOnly, id)
            XCTAssertTrue(c.hasOwnTool)
        }
        XCTAssertFalse(try XCTUnwrap(catalog.culprit(id: "photos-library")).hasOwnTool)
    }

    /// "Safe" means one click and the emergency fix take it without asking item by item. Changing this list must be
    /// a decision, made here on purpose, never a side effect of editing Culprits.json.
    func testTheSafeListChangesOnlyOnPurpose() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        let safe = Set(catalog.culprits.filter { $0.risk == .safe }.map(\.id))
        // 2026-12: app-support-caches (Chromium/Electron cache folders only, proven by the profile around them) and
        // xcode-extras (previews, test simulator copies, documentation cache: all recreated by Xcode).
        // aerial-videos-home: the same downloads as aerial-videos, where macOS 26 and later keep them.
        XCTAssertEqual(safe, ["adobe-media-cache", "aerial-videos", "aerial-videos-home", "app-caches", "app-support-caches", "logs",
                              "package-caches", "simulator-caches", "simulators-unavailable", "trash",
                              "xcode-derived-data", "xcode-device-support", "xcode-extras"])
    }

    /// Tools installed with `pnpm add -g` are links into pnpm's store, and uv asks not to touch its cache: Kipple shows
    /// both with the makers' own commands and never offers to move them.
    func testStoresThatInstalledToolsLiveInAreNeverMoved() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        for path in ["~/Library/pnpm/store", "~/.cache/uv"] {
            let owners = catalog.culprits.filter { $0.paths.contains(path) }
            XCTAssertEqual(owners.map(\.id), ["uv-cache"], path)
            XCTAssertEqual(owners.first?.risk, .guideOnly, path)
        }
    }

    /// What people said to Cursor, Codex and Claude Code can't be downloaded again: Kipple shows the size and each tool's own
    /// way to shrink it, and no cleanup may ever hold one of these folders.
    func testChatsOfCodingToolsAreOnlyExplained() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        let chats = try XCTUnwrap(catalog.culprit(id: "ai-coding-chats"))
        XCTAssertEqual(chats.risk, .guideOnly)
        XCTAssertEqual(chats.fix, .guide)
        XCTAssertTrue(chats.hasOwnTool)
        XCTAssertFalse(chats.guideSteps.isEmpty)
        for path in chats.paths {
            XCTAssertTrue(path.hasPrefix("~/"), path)
            XCTAssertNotNil(chats.pathLabels[path], "no plain name for \(path)")
            // Two detectors only look around in Application Support and list what fits their own rules, never the folder
            // itself: PowerUserTests scans a Mac with these chats to prove that they leave them alone.
            let others = catalog.culprits.filter {
                $0.id != chats.id && $0.risk != .guideOnly && ![.appSupportCaches, .leftovers].contains($0.detector)
            }.flatMap(\.paths)
            XCTAssertFalse(others.contains { path == $0 || path.hasPrefix($0 + "/") }, "\(path) is inside something Kipple cleans")
        }
    }

    func testNewDetectorsAreConfiguredCarefully() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        let projects = try XCTUnwrap(catalog.culprit(id: "project-build-files"))
        XCTAssertEqual(projects.detector, .projectBuildFiles)
        XCTAssertEqual(projects.risk, .review)
        XCTAssertTrue(projects.paths.isEmpty, "it searches the home folder; a path would claim it")
        let apps = try XCTUnwrap(catalog.culprit(id: "unused-apps"))
        XCTAssertEqual(apps.detector, .unusedApps)
        XCTAssertEqual(apps.risk, .review)
        XCTAssertEqual(Set(apps.paths), ["/Applications", "~/Applications"])
        let caches = try XCTUnwrap(catalog.culprit(id: "app-support-caches"))
        XCTAssertEqual(caches.detector, .appSupportCaches)
        for browser in ["Google", "BraveSoftware", "Microsoft Edge*", "Arc", "Firefox", "Kipple"] {
            XCTAssertTrue(caches.excludePaths.contains("~/Library/Application Support/\(browser)"), browser)
        }
        let installers = try XCTUnwrap(catalog.culprit(id: "downloads-installers"))
        XCTAssertTrue(installers.needsFullDiskAccess, "listing Downloads would make macOS ask")
        XCTAssertEqual(installers.risk, .review)
        // Playwright and Cypress are their own culprit now; app caches still leaves them out.
        let appCaches = try XCTUnwrap(catalog.culprit(id: "app-caches"))
        XCTAssertTrue(appCaches.excludePaths.contains("~/Library/Caches/ms-playwright"))
        XCTAssertTrue(try XCTUnwrap(catalog.culprit(id: "test-browsers")).paths.contains("~/Library/Caches/ms-playwright"))
    }

    func testSearchingDetectorsDontClaimTheirRoots() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        let home = try TempHome()
        let claimed = DiskScanner.claimedRoots(of: catalog, home: home.url)
        XCTAssertFalse(claimed.contains("/Applications"), "unused apps looks there; it doesn't claim the folder")
        XCTAssertFalse(claimed.contains(home.url.path))
        XCTAssertTrue(claimed.contains(home.path(".cache/uv").path))
        XCTAssertTrue(claimed.contains(home.path(".npm/_npx").path))
    }

    func testDownloadsGlobIsNotListedWithoutFullDiskAccess() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        let home = try TempHome()
        try home.makeFile("Downloads/Old.dmg", bytes: 10)
        let without = DiskScanner.claimedRoots(of: catalog, home: home.url, fullDiskAccess: false)
        XCTAssertFalse(without.contains { $0.hasSuffix("/Downloads/Old.dmg") }, "listing Downloads would make macOS ask")
        let with = DiskScanner.claimedRoots(of: catalog, home: home.url, fullDiskAccess: true)
        XCTAssertTrue(with.contains { $0.hasSuffix("/Downloads/Old.dmg") })
    }

    func testSearchingDetectorsCantBeMadeOneClickOrPointedElsewhere() {
        func validate(_ c: Culprit) throws {
            try CatalogLoader.validate(CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [c]))
        }
        XCTAssertNoThrow(try validate(Culprit(id: "p", name: "P", summary: "s", risk: .review, detector: .projectBuildFiles)))
        XCTAssertThrowsError(try validate(Culprit(id: "p", name: "P", summary: "s", risk: .safe, detector: .projectBuildFiles)))
        XCTAssertThrowsError(try validate(Culprit(id: "p", name: "P", summary: "s", risk: .review, detector: .projectBuildFiles,
                                                  paths: ["~/Documents"])), "a path would claim the folder")
        XCTAssertNoThrow(try validate(Culprit(id: "a", name: "A", summary: "s", risk: .review, detector: .unusedApps,
                                              paths: ["/Applications"])))
        XCTAssertThrowsError(try validate(Culprit(id: "a", name: "A", summary: "s", risk: .safe, detector: .unusedApps,
                                                  paths: ["/Applications"])))
        XCTAssertThrowsError(try validate(Culprit(id: "a", name: "A", summary: "s", risk: .review, detector: .unusedApps,
                                                  paths: ["~/Documents"])))
        XCTAssertThrowsError(try validate(Culprit(id: "c", name: "C", summary: "s", detector: .appSupportCaches)),
                             "needs a folder to look in")
    }

    func testOlderAppsSkipTheNewDetectors() throws {
        // What an older Kipple sees: the new detectors are unknown names, so those culprits are skipped.
        let json = """
        {"schemaVersion": 1, "catalogVersion": 1, "culprits": [
          {"id": "future", "name": "Future", "category": "developer", "summary": "s", "explanation": "e",
           "risk": "review", "fix": "trash", "detector": "projectBuildFilesV2"},
          {"id": "now", "name": "Now", "category": "developer", "summary": "s", "explanation": "e",
           "risk": "review", "fix": "trash", "detector": "projectBuildFiles"}
        ]}
        """
        XCTAssertEqual(try CatalogLoader.decode(Data(json.utf8)).culprits.map(\.id), ["now"])
    }

    func testBundledCatalogDecodesEveryEntry() throws {
        // Lossy decoding must not silently drop any bundled culprit.
        let data = try CatalogLoader.bundledData()
        let raw = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let rawCount = (raw?["culprits"] as? [Any])?.count
        XCTAssertEqual(try CatalogLoader.decode(data).culprits.count, rawCount)
    }

    func testPhotosAndMessagesAreGuideOnly() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        for id in ["photos-library", "messages-attachments", "cloud-folders"] {
            let c = try XCTUnwrap(catalog.culprit(id: id))
            XCTAssertEqual(c.risk, .guideOnly)
            XCTAssertEqual(c.fix, .guide)
        }
    }

    func testDownloadedCatalogPreferredWhenNewer() throws {
        let home = try TempHome()
        let bundled = try CatalogLoader.bundledData()
        var newer = try CatalogLoader.decode(bundled)
        newer.catalogVersion += 1
        newer.culprits[0].name = "Downloaded name"
        let file = home.path("Culprits.json")
        try JSONEncoder().encode(newer).write(to: file)

        let loaded = try CatalogLoader.load(bundledData: bundled, downloadedFile: file)
        XCTAssertEqual(loaded.source, .downloaded)
        XCTAssertEqual(loaded.catalog.culprits[0].name, "Downloaded name")
    }

    func testFallsBackWhenDownloadedIsOlder() throws {
        let home = try TempHome()
        let bundled = try CatalogLoader.bundledData()
        var older = try CatalogLoader.decode(bundled)
        older.catalogVersion -= 1
        let file = home.path("Culprits.json")
        try JSONEncoder().encode(older).write(to: file)

        XCTAssertEqual(try CatalogLoader.load(bundledData: bundled, downloadedFile: file).source, .bundled)
    }

    func testFallsBackWhenDownloadedIsCorrupt() throws {
        let home = try TempHome()
        let file = home.path("Culprits.json")
        try Data("{ not json".utf8).write(to: file)
        XCTAssertEqual(try CatalogLoader.load(bundledData: CatalogLoader.bundledData(), downloadedFile: file).source, .bundled)
    }

    func testFallsBackWhenDownloadedIsMissing() throws {
        let missing = URL(fileURLWithPath: "/nonexistent/\(UUID().uuidString).json")
        XCTAssertEqual(try CatalogLoader.load(bundledData: CatalogLoader.bundledData(), downloadedFile: missing).source, .bundled)
    }

    func testRejectsUnsupportedSchema() {
        let json = #"{"schemaVersion": 99, "catalogVersion": 1, "culprits": []}"#
        XCTAssertThrowsError(try CatalogLoader.decode(Data(json.utf8))) { error in
            XCTAssertEqual(error as? CatalogError, .unsupportedSchema(99))
        }
    }

    func testRejectsDuplicateIDs() {
        let c = Culprit(id: "dup", name: "A", summary: "s", paths: ["~/Library/Caches/x"])
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [c, c])
        XCTAssertThrowsError(try CatalogLoader.validate(catalog)) { error in
            XCTAssertEqual(error as? CatalogError, .duplicateID("dup"))
        }
    }

    func testRejectsTrashFixIntoProtectedArea() {
        for path in ["~/Library/Mail", "/System/Library/Caches", "~/Pictures/Photos Library.photoslibrary",
                     "~/Library/Keychains", "~/Library/Messages/Attachments"] {
            let c = Culprit(id: "evil", name: "Evil", summary: "s", risk: .safe, fix: .trash, paths: [path])
            let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [c])
            XCTAssertThrowsError(try CatalogLoader.validate(catalog), "should reject \(path)")
        }
    }

    func testRejectsGuideOnlyThatTrashes() {
        let c = Culprit(id: "x", name: "X", summary: "s", risk: .guideOnly, fix: .trash, paths: ["~/Library/Caches/x"])
        XCTAssertThrowsError(try CatalogLoader.validate(CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [c])))
    }

    func testUnknownDetectorIsSkippedNotFatal() throws {
        let json = """
        {"schemaVersion": 1, "catalogVersion": 1, "culprits": [
          {"id": "future", "name": "Future", "category": "caches", "summary": "s", "explanation": "e",
           "risk": "safe", "fix": "trash", "detector": "somethingNew", "paths": ["~/x/y"]},
          {"id": "known", "name": "Known", "category": "caches", "summary": "s", "explanation": "e",
           "risk": "safe", "fix": "trash", "detector": "paths", "paths": ["~/Library/Caches/known"]}
        ]}
        """
        let catalog = try CatalogLoader.decode(Data(json.utf8))
        XCTAssertEqual(catalog.culprits.map(\.id), ["known"])
    }

    func testGlobOnlyInLastComponent() {
        let c = Culprit(id: "g", name: "G", summary: "s", paths: ["~/Library/*/Caches"])
        XCTAssertThrowsError(try CatalogLoader.validate(CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [c])))
    }
}
