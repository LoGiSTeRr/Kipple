import XCTest
@testable import KippleCore

final class CatalogTests: XCTestCase {
    func testBundledCatalogLoadsAndValidates() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        XCTAssertEqual(catalog.schemaVersion, CatalogLoader.supportedSchemaVersion)
        XCTAssertGreaterThan(catalog.culprits.count, 20)

        // Spot-check the spec's must-haves.
        for id in ["xcode-derived-data", "app-caches", "ios-backups", "tm-snapshots", "photos-library",
                   "messages-attachments", "aerial-videos", "macos-installers", "trash", "leftovers"] {
            XCTAssertNotNil(catalog.culprit(id: id), "missing \(id)")
        }
    }

    /// "Safe" means one click and the emergency fix take it without asking item by item. Changing this list must be
    /// a decision, made here on purpose, never a side effect of editing Culprits.json.
    func testTheSafeListChangesOnlyOnPurpose() throws {
        let catalog = try CatalogLoader.decode(CatalogLoader.bundledData())
        let safe = Set(catalog.culprits.filter { $0.risk == .safe }.map(\.id))
        XCTAssertEqual(safe, ["adobe-media-cache", "aerial-videos", "app-caches", "logs", "package-caches",
                              "simulator-caches", "simulators-unavailable", "trash", "xcode-derived-data",
                              "xcode-device-support"])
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
