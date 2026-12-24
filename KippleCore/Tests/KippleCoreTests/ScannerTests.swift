import XCTest
@testable import KippleCore

final class ScannerTests: XCTestCase {
    private func env(_ home: TempHome, fda: Bool = true) -> ScanEnvironment {
        ScanEnvironment(home: home.url, fullDiskAccess: fda, runCommands: false, commandRunner: NoCommands(), measureContext: false)
    }

    func testGlobExpansion() throws {
        let home = try TempHome()
        try home.makeDir("Apps/Install macOS Sonoma.app")
        try home.makeDir("Apps/Install macOS Sequoia.app")
        try home.makeDir("Apps/Safari.app")
        let urls = PathPattern.expand(home.url.path + "/Apps/Install macOS *.app", home: home.url).urls
        XCTAssertEqual(urls.map(\.lastPathComponent), ["Install macOS Sequoia.app", "Install macOS Sonoma.app"])
    }

    func testGlobIsCaseInsensitive() throws {
        let home = try TempHome()
        try home.makeDir("x/Media Cache Files")
        XCTAssertEqual(PathPattern.expand("~/x/media cache*", home: home.url).urls.count, 1)
    }

    func testTildeExpansion() throws {
        let home = try TempHome()
        XCTAssertEqual(PathPattern.expandTilde("~/Library", home: home.url), home.url.path + "/Library")
        XCTAssertEqual(PathPattern.expandTilde("/System", home: home.url), "/System")
    }

    func testMissingPathsAreEmptyNotErrors() async throws {
        let home = try TempHome()
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "x", name: "X", summary: "s", paths: ["~/nope/nothing"]),
        ])
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        XCTAssertEqual(report.results.first?.status, .empty)
    }

    func testFullDiskAccessCulpritsAreNotTouchedWithoutAccess() async throws {
        let home = try TempHome()
        try home.makeFile("Library/Application Support/MobileSync/Backup/abc/Info.plist", bytes: 100)
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "b", name: "B", summary: "s", risk: .review, detector: .iosBackups,
                    paths: ["~/Library/Application Support/MobileSync/Backup"], needsFullDiskAccess: true),
        ])
        let without = try await DiskScanner(catalog: catalog, environment: env(home, fda: false)).scan()
        XCTAssertEqual(without.results.first?.status, .needsFullDiskAccess)
        XCTAssertEqual(without.hiddenByFullDiskAccess.count, 1)
    }

    func testIOSBackupsAreLabelledFromInfoPlist() async throws {
        let home = try TempHome()
        let dir = try home.makeDir("Library/Application Support/MobileSync/Backup/00008110-ABC")
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let plist: [String: Any] = ["Device Name": "Anna's iPhone", "Product Name": "iPhone 15 Pro", "Last Backup Date": date]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: dir.appendingPathComponent("Info.plist"))
        try home.makeFile("Library/Application Support/MobileSync/Backup/00008110-ABC/blob", bytes: 50_000)

        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "b", name: "B", summary: "s", risk: .review, detector: .iosBackups,
                    paths: ["~/Library/Application Support/MobileSync/Backup"], needsFullDiskAccess: true),
        ])
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        let item = try XCTUnwrap(report.results.first?.items.first)
        XCTAssertEqual(item.title, "Anna's iPhone")
        XCTAssertTrue(item.subtitle?.contains("iPhone 15 Pro") == true)
        XCTAssertFalse(item.isSuggested, "backups are never pre-selected")
        XCTAssertGreaterThan(item.bytes, 50_000)
    }

    func testLeftoversFindOnlyOldFoldersOfUninstalledApps() throws {
        let home = try TempHome()
        let old = Date().addingTimeInterval(-120 * 86_400)
        for name in ["com.gone.app", "com.installed.app", "com.apple.something", "Plain Folder", "com.gone.recent"] {
            try home.makeFile("Library/Application Support/\(name)/data.bin", bytes: 1_000)
        }
        for name in ["com.gone.app", "com.installed.app", "com.apple.something", "Plain Folder"] {
            // Old inside and out: the newest file decides, not just the folder's own date.
            for path in ["Library/Application Support/\(name)/data.bin", "Library/Application Support/\(name)"] {
                try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: home.path(path).path)
            }
        }
        let culprit = Culprit(id: "l", name: "L", summary: "s", risk: .review, detector: .leftovers,
                              paths: ["~/Library/Application Support", "~/Library/Containers"])
        let resolved = DiskScanner.resolveLeftovers(culprit, env: env(home, fda: false),
                                                    installed: InstalledAppIndex(bundleIDs: ["com.installed.app"]),
                                                    claimed: [])
        XCTAssertEqual(resolved.result.items.map(\.title), ["com.gone.app"])
        XCTAssertFalse(resolved.result.items.first?.isSuggested ?? true)
        XCTAssertEqual(resolved.result.items.first?.subtitle, "Application Support", "which part of the Library; the date shows once, from `modified`")
        XCTAssertNotNil(resolved.result.items.first?.modified)
    }

    /// On a test Mac with 13 deleted apps, none of the big folders had a bundle ID for a name.
    func testLeftoversWithAnOrdinaryFolderName() throws {
        let home = try TempHome()
        let old = Date().addingTimeInterval(-120 * 86_400)
        func plant(_ path: String, _ date: Date) throws {
            try home.makeFile("Library/\(path)/data.bin", bytes: 1_000)
            for p in ["Library/\(path)/data.bin", "Library/\(path)"] {
                try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: home.path(p).path)
            }
        }
        for name in ["Slack", "discord", "Notion", "GitHub Desktop", "Figma", "Code", "Signal", "Steam", "Google", "My Notes"] {
            try plant("Application Support/\(name)", old)
        }
        try plant("Application Support/Spotify", Date())  // deleted last week
        try plant("Containers/Todoist", old)              // not where such a name means anything
        let culprit = Culprit(id: "l", name: "L", summary: "s", risk: .review, detector: .leftovers,
                              paths: ["~/Library/Application Support", "~/Library/Containers"])
        let installed = InstalledAppIndex(bundleIDs: ["com.github.GitHubClient", "com.figma.other"],
                                          bundleIDsByName: ["Figma": "com.figma.other"])
        let items = DiskScanner.resolveLeftovers(culprit, env: env(home, fda: true), installed: installed, claimed: []).result.items
        XCTAssertEqual(items.map(\.title).sorted(), ["Discord", "Notion", "Slack"],
                       "not the installed ones (GitHub Desktop by ID, Figma by name), not what may be the only copy of someone's files, messages or games")
        XCTAssertEqual(items.first { $0.title == "Discord" }?.bundleID, "com.hnc.Discord")
        XCTAssertFalse(items.contains(where: \.isSuggested))
    }

    func testAFolderWithAFreshFileDeepInsideIsNotALeftover() throws {
        let home = try TempHome()
        let old = Date().addingTimeInterval(-200 * 86_400)
        try home.makeFile("Library/Application Support/com.gone.butbusy/db/store.sqlite", bytes: 1_000)  // written today
        for path in ["Library/Application Support/com.gone.butbusy/db", "Library/Application Support/com.gone.butbusy"] {
            try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: home.path(path).path)
        }
        let culprit = Culprit(id: "l", name: "L", summary: "s", risk: .review, detector: .leftovers,
                              paths: ["~/Library/Application Support"])
        let resolved = DiskScanner.resolveLeftovers(culprit, env: env(home, fda: false),
                                                    installed: InstalledAppIndex(bundleIDs: []), claimed: [])
        XCTAssertTrue(resolved.result.items.isEmpty, "something still writes inside it every day")
    }

    func testLeftoversNeedThreeMonthsOfSilence() throws {
        let home = try TempHome()
        for (name, days) in [("com.gone.twomonths", 60.0), ("com.gone.fourmonths", 120.0)] {
            try home.makeFile("Library/Application Support/\(name)/data.bin", bytes: 1_000)
            for path in ["Library/Application Support/\(name)/data.bin", "Library/Application Support/\(name)"] {
                try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-days * 86_400)],
                                                      ofItemAtPath: home.path(path).path)
            }
        }
        let culprit = Culprit(id: "l", name: "L", summary: "s", risk: .review, detector: .leftovers,
                              paths: ["~/Library/Application Support"])
        let resolved = DiskScanner.resolveLeftovers(culprit, env: env(home, fda: false),
                                                    installed: InstalledAppIndex(bundleIDs: []), claimed: [])
        XCTAssertEqual(resolved.result.items.map(\.title), ["com.gone.fourmonths"])
    }

    func testMediaLibrariesAreLeftAloneWithoutFullDiskAccess() throws {
        let home = try TempHome()
        let without = env(home, fda: false), with = env(home, fda: true)
        let photos = home.path("Pictures/Photos Library.photoslibrary")
        let music = home.path("Music/Music")
        let tv = home.path("Movies/TV")
        let plain = home.path("Pictures/Wallpapers")
        XCTAssertTrue(DiskScanner.asksForPermission(photos, env: without), "reading it would show the Photos prompt")
        XCTAssertTrue(DiskScanner.asksForPermission(music, env: without), "reading it would show the Apple Music prompt")
        XCTAssertTrue(DiskScanner.asksForPermission(tv, env: without))
        XCTAssertFalse(DiskScanner.asksForPermission(plain, env: without))
        XCTAssertFalse(DiskScanner.asksForPermission(photos, env: with), "with Full Disk Access there's no prompt")
    }

    func testExcludePathsAreRespected() async throws {
        let home = try TempHome()
        try home.makeFile("Library/Caches/com.apple.Safari/x", bytes: 5_000)
        try home.makeFile("Library/Caches/com.example.app/x", bytes: 5_000)
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "c", name: "C", summary: "s", detector: .appCaches, paths: ["~/Library/Caches"],
                    excludePaths: ["~/Library/Caches/com.apple.*"]),
        ])
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        XCTAssertEqual(report.results.first?.items.map(\.title), ["com.example.app"])
    }

    func testAdobesCacheIsListedButNotTicked() async throws {
        let home = try TempHome()
        try home.makeFile("Library/Caches/Adobe/After Effects/x", bytes: 5_000)
        try home.makeFile("Library/Caches/com.example.app/x", bytes: 5_000)
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "c", name: "C", summary: "s", detector: .appCaches, paths: ["~/Library/Caches"]),
        ])
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        let items = try XCTUnwrap(report.results.first?.items)
        XCTAssertEqual(Set(items.map(\.title)), ["Adobe", "com.example.app"])
        XCTAssertEqual(items.filter(\.isSuggested).map(\.title), ["com.example.app"],
                       "After Effects can keep unfrozen Object Mattes in there")
    }

    func testXcodeArchivesAreListedByAppNotByDay() async throws {
        let home = try TempHome()
        let archives = "Library/Developer/Xcode/Archives"
        try home.makeFile("\(archives)/2026-12-01/Kipple 01-12-2026, 15.04.xcarchive/Products/Applications/Kipple.app/x", bytes: 60_000_000)
        try home.makeFile("\(archives)/2026-12-01/Notes 01-12-2026, 16.20.xcarchive/dSYMs/x", bytes: 60_000_000)
        try home.makeFile("\(archives)/Moved here.xcarchive/Products/x", bytes: 60_000_000)
        let full = try CatalogLoader.decode(CatalogLoader.bundledData())
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [try XCTUnwrap(full.culprit(id: "xcode-archives"))])
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        let items = try XCTUnwrap(report.results.first?.items)
        XCTAssertEqual(Set(items.map(\.title)), ["Kipple 01-12-2026, 15.04.xcarchive", "Notes 01-12-2026, 16.20.xcarchive"],
                       "never the parts of an archive that sits outside a day's folder")
        let guarded = PathGuard(culprits: full.culprits, home: home.url)
        for item in items {
            XCTAssertFalse(item.isSuggested, "nobody can give an archive back, so none is ticked")
            XCTAssertEqual(guarded.check(try XCTUnwrap(item.url), culpritID: "xcode-archives"), .allowed, item.title)
        }
    }

    func testAFolderHoldingSomethingExcludedIsListedByItsParts() async throws {
        let home = try TempHome()
        try home.makeFile("Library/Caches/Google/Chrome/x", bytes: 5_000)
        try home.makeFile("Library/Caches/Google/AndroidStudio2025.2/LocalHistory/x", bytes: 5_000)
        try home.makeFile("Library/Caches/deno/npm/x", bytes: 5_000)
        try home.makeFile("Library/Caches/com.example.app/x", bytes: 5_000)
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "c", name: "C", summary: "s", detector: .appCaches, paths: ["~/Library/Caches"],
                    excludePaths: ["~/Library/Caches/Google/AndroidStudio*", "~/Library/Caches/deno/location_data"]),
        ])
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        let items = try XCTUnwrap(report.results.first?.items)
        // Google is opened up because Android Studio is in it; deno has nothing excluded, so it stays one item.
        XCTAssertEqual(Set(items.map(\.title)), ["Google Chrome", "deno", "com.example.app"])
        let guarded = PathGuard(culprits: catalog.culprits, home: home.url)
        for item in items {
            XCTAssertEqual(guarded.check(try XCTUnwrap(item.url), culpritID: "c"), .allowed, item.title)
        }
    }

    func testTheRealCatalogLeavesCachesThatHoldWorkAlone() async throws {
        let home = try TempHome()
        let kept = ["Adobe InDesign/Version 21.0/en_US/InDesign Recovery/dbTmp", "Google/AndroidStudio2025.2/LocalHistory/c",
                    "unity.Studio.Game/save.dat", "rclone/vfs/remote/report.pages", "deno/location_data/abc/kv.sqlite3",
                    "ms-playwright-mcp/mcp-chrome-profile/Cookies", "GeoServices/tiles", "JetBrains/IntelliJIdea2026.3/LocalHistory/c"]
        for path in kept { try home.makeFile("Library/Caches/\(path)", bytes: 5_000) }
        try home.makeFile("Library/Caches/Google/Chrome/Default/Cache/x", bytes: 60_000_000)
        try home.makeFile("Library/Caches/com.spotify.client/x", bytes: 60_000_000)
        let full = try CatalogLoader.decode(CatalogLoader.bundledData())
        let appCaches = try XCTUnwrap(full.culprit(id: "app-caches"))
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [appCaches])
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        XCTAssertEqual(Set(try XCTUnwrap(report.results.first?.items).map(\.title)), ["Google Chrome", "com.spotify.client"])
        let guarded = PathGuard(culprits: full.culprits, home: home.url)
        for path in kept {
            let folder = "Library/Caches/\(path.split(separator: "/")[0])"
            XCTAssertNotEqual(guarded.check(home.path(folder), culpritID: "app-caches"), .allowed, folder)
        }
    }

    func testMailAttachmentsAreListedByTheirFileNotMailsCode() async throws {
        let home = try TempHome()
        let folder = "Library/Containers/com.apple.mail/Data/Library/Mail Downloads"
        try home.makeFile("\(folder)/1B4E28BA-2FA1-11D2-883F-0016D3CCA427/Tax form.pdf", bytes: 60_000_000)
        try home.makeFile("\(folder)/6BA7B810-9DAD-11D1-80B4-00C04FD430C8/a.png", bytes: 4_000)
        try home.makeFile("\(folder)/6BA7B810-9DAD-11D1-80B4-00C04FD430C8/b.png", bytes: 3_000)
        try home.makeFile("\(folder)/old one.pdf", bytes: 2_000)
        let full = try CatalogLoader.decode(CatalogLoader.bundledData())
        let mail = try XCTUnwrap(full.culprit(id: "mail-downloads"))
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [mail])
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        let items = try XCTUnwrap(report.results.first?.items)
        XCTAssertEqual(Set(items.map(\.title)), ["Tax form.pdf", "a.png and 1 more", "old one.pdf"])
        XCTAssertTrue(items.allSatisfy { !$0.isSuggested })
    }

    func testMinimumBytesHidesTinyCulprits() async throws {
        let home = try TempHome()
        try home.makeFile("Library/Logs/a/x", bytes: 1_000)
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "logs", name: "Logs", summary: "s", itemize: .children, paths: ["~/Library/Logs"], minimumBytes: 100_000_000),
        ])
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        XCTAssertEqual(report.results.first?.status, .empty)
    }

    func testCancellationStopsTheScan() async throws {
        let home = try TempHome()
        for i in 0..<200 { try home.makeFile("Library/Caches/com.x.app\(i)/f", bytes: 100) }
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "c", name: "C", summary: "s", detector: .appCaches, paths: ["~/Library/Caches"]),
        ])
        let scanner = DiskScanner(catalog: catalog, environment: env(home))
        let task = Task { try await scanner.scan() }
        task.cancel()
        do {
            _ = try await task.value
            // Finishing before the cancel landed is fine too; it must never hang or crash.
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    func testPrivateFoldersAreReportedAsUnreadableNotEmpty() async throws {
        let home = try TempHome()
        let locked = try home.makeDir("Private/Index")
        try home.makeFile("Private/Index/store.db", bytes: 10_000)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path) }

        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "spot", name: "Spotlight", summary: "s", risk: .guideOnly, fix: .guide,
                    paths: [locked.path], guideSteps: ["x"]),
        ])
        let report = try await DiskScanner(catalog: catalog, environment: env(home)).scan()
        XCTAssertEqual(report.results.first?.status, .unreadable)
    }

    func testCloudNames() {
        XCTAssertEqual(DiskScanner.cloudName(URL(fileURLWithPath: "/x/OneDrive-Personal")), "OneDrive (Personal)")
        XCTAssertEqual(DiskScanner.cloudName(URL(fileURLWithPath: "/x/GoogleDrive-me@example.com")), "Google Drive (me@example.com)")
        XCTAssertEqual(DiskScanner.cloudName(URL(fileURLWithPath: "/x/Dropbox")), "Dropbox")
        XCTAssertEqual(DiskScanner.cloudName(URL(fileURLWithPath: "/x/Mobile Documents")), "iCloud Drive")
    }

    func testRuntimeNames() {
        XCTAssertEqual(CommandDetectors.runtimeName("com.apple.CoreSimulator.SimRuntime.iOS-17-2"), "iOS 17.2")
        XCTAssertEqual(CommandDetectors.runtimeName("com.apple.CoreSimulator.SimRuntime.xrOS-2-0"), "visionOS 2.0")
        XCTAssertEqual(CommandDetectors.runtimeName("com.apple.CoreSimulator.SimRuntime.watchOS-11-0"), "watchOS 11.0")
    }

    func testRemovalLogPutBack() async throws {
        let home = try TempHome()
        let original = home.path("Library/Caches/com.x.y")
        let trashed = try home.makeFile(".Trash/com.x.y", bytes: 10)
        let log = RemovalLog(fileURL: home.path("log.json"))
        let entry = RemovalLogEntry(culpritID: "c", culpritName: "C", itemTitle: "com.x.y", originalPath: original.path,
                                    trashedPath: trashed.path, bytes: 10, method: .trash)
        try await log.append([entry])
        XCTAssertTrue(entry.canPutBack)
        try await log.putBack(entry.id)
        XCTAssertTrue(FileManager.default.fileExists(atPath: original.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: trashed.path))
        let after = await log.entries()
        XCTAssertEqual(after.first?.restored, true)
        // A second Put Back is refused.
        do {
            try await log.putBack(entry.id)
            XCTFail("should refuse")
        } catch {}
    }

    func testRemovalLogPersists() async throws {
        let home = try TempHome()
        let url = home.path("log.json")
        try await RemovalLog(fileURL: url).append([
            RemovalLogEntry(culpritID: "c", culpritName: "C", itemTitle: "x", originalPath: "/a", trashedPath: nil, bytes: 5, method: .permanent),
        ])
        let reloaded = await RemovalLog(fileURL: url).entries()
        XCTAssertEqual(reloaded.map(\.itemTitle), ["x"])
    }
}

final class CatalogCopyTests: XCTestCase {
    /// The product promise is "plain English, zero jargon". Keep the list honest.
    func testCopyIsShortAndPlain() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        for c in catalog.culprits {
            XCTAssertLessThanOrEqual(c.summary.count, 110, "\(c.id): summary should fit one line")
            XCTAssertTrue(c.summary.hasSuffix("."), "\(c.id): summary should be a sentence")
            XCTAssertTrue(c.explanation.hasSuffix("."), "\(c.id): explanation should end with a full stop")
            for word in ["sudo", "rm -rf", "TCC", "inode", "APFS", "symlink"] {
                XCTAssertFalse(c.summary.contains(word), "\(c.id): jargon '\(word)' in summary")
                XCTAssertFalse(c.explanation.contains(word), "\(c.id): jargon '\(word)' in explanation")
            }
        }
    }

    func testEveryCulpritHasAKnownSymbolName() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        for c in catalog.culprits {
            XCTAssertFalse(c.symbol.isEmpty, c.id)
        }
    }

    func testEveryReviewOrActionCulpritExplainsWhatHappens() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        for c in catalog.culprits where c.fix == .action {
            XCTAssertNotNil(c.confirmation, c.id)
            XCTAssertGreaterThan(c.confirmation?.count ?? 0, 40, "\(c.id): confirmation must say exactly what happens")
        }
    }

    func testBundledTrashPathsAreAllAllowedByTheGuard() throws {
        // Every trash culprit's own paths must be reachable, otherwise its Fix button can never work.
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        let home = try TempHome()
        let pathGuard = PathGuard(culprits: catalog.culprits, home: home.url)
        // Searching detectors' paths are where they look, not items; their own tests cover what the guard allows.
        for c in catalog.culprits where c.fix == .trash && !c.detector.discoversItems {
            for pattern in c.paths {
                var example = PathPattern.expandTilde(pattern, home: home.url).replacingOccurrences(of: "*", with: "Example")
                if c.itemsAreChildren { example += "/Example" }
                XCTAssertEqual(pathGuard.check(URL(fileURLWithPath: example), culprit: c), .allowed, "\(c.id): \(example)")
            }
        }
    }
}
