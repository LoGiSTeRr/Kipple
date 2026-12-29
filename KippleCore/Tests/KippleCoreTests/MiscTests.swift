import XCTest
@testable import KippleCore

final class MiscTests: XCTestCase {
    func testGrowthAlertComparesWithLastWeek() {
        let now = Date()
        let history = [
            GrowthSnapshot(date: now.addingTimeInterval(-7 * 86_400), sizes: ["whatsapp-media": 2_000_000_000, "logs": 1_000]),
            GrowthSnapshot(date: now.addingTimeInterval(-2 * 86_400), sizes: ["whatsapp-media": 10_000_000_000]),
        ]
        let current = GrowthSnapshot(date: now, sizes: ["whatsapp-media": 16_000_000_000, "logs": 2_000])
        let alerts = GrowthTracker.alerts(history: history, current: current, names: ["whatsapp-media": "WhatsApp"])
        XCTAssertEqual(alerts.map(\.culpritID), ["whatsapp-media"])
        XCTAssertEqual(alerts.first?.grownBytes, 14_000_000_000)
        XCTAssertEqual(alerts.first?.message, "WhatsApp grew 14 GB this week")
    }

    func testNoAlertWithoutHistory() {
        let alerts = GrowthTracker.alerts(history: [], current: GrowthSnapshot(date: Date(), sizes: ["a": .max]), names: [:])
        XCTAssertTrue(alerts.isEmpty)
    }

    func testBundleIDHeuristics() {
        XCTAssertTrue(InstalledAppIndex.looksLikeBundleID("com.spotify.client"))
        XCTAssertTrue(InstalledAppIndex.looksLikeBundleID("UBF8T346G9.com.microsoft.teams"))
        XCTAssertFalse(InstalledAppIndex.looksLikeBundleID("Google"))
        XCTAssertFalse(InstalledAppIndex.looksLikeBundleID("com.spotify"))
        XCTAssertFalse(InstalledAppIndex.looksLikeBundleID("My Stuff.v2.backup"))

        let index = InstalledAppIndex(bundleIDs: ["com.spotify.client", "com.tinyspeck.slackmacgap"])
        XCTAssertTrue(index.isInstalled("com.spotify.client"))
        XCTAssertTrue(index.isInstalled("com.spotify.client.helper"))
        XCTAssertTrue(index.isInstalled("com.tinyspeck.slackmacgap.ShipIt"))
        XCTAssertFalse(index.isInstalled("com.oldvendor.deletedapp"))
    }

    func testSnapshotParsing() {
        let out = """
        Snapshots for disk /:
        com.apple.TimeMachine.2024-05-01-101010.local
        com.apple.TimeMachine.2024-05-01-111111.local
        """
        XCTAssertEqual(CommandDetectors.parseSnapshotDates(out), ["2024-05-01-101010", "2024-05-01-111111"])
        // The text sort that finds the newest works across days, months and years.
        XCTAssertEqual(["2025-12-31-235959", "2026-01-01-000001", "2025-02-03-101010"].max(), "2026-01-01-000001")
        XCTAssertTrue(CommandDetectors.isValidSnapshotDate("2024-05-01-101010"))
        XCTAssertFalse(CommandDetectors.isValidSnapshotDate("2024-05-01-101010; rm -rf /"))
    }

    func testRuntimeParsing() {
        let json = """
        {"D3A1E9A4-0000-4000-8000-000000000001": {"identifier": "D3A1E9A4-0000-4000-8000-000000000001",
          "runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.iOS-17-2", "version": "17.2", "build": "21C62",
          "sizeBytes": 7000000000, "deletable": true},
         "D3A1E9A4-0000-4000-8000-000000000002": {"identifier": "D3A1E9A4-0000-4000-8000-000000000002",
          "runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.xrOS-1-0", "version": "1.0", "sizeBytes": 9000000000,
          "deletable": false}}
        """
        let runtimes = CommandDetectors.parseRuntimes(json)
        XCTAssertEqual(runtimes.map(\.displayName), ["iOS 17.2"])
        XCTAssertEqual(runtimes.first?.sizeBytes, 7_000_000_000)
    }

    func testStubLicense() async throws {
        let suite = "kipple.tests.\(UUID().uuidString)"
        let service = StubLicenseService(suiteName: suite)
        let initial = await service.currentState()
        XCTAssertEqual(initial, .free)
        do {
            _ = try await service.activate(key: "nope")
            XCTFail("should reject")
        } catch {}
        do {
            _ = try await service.activate(key: "KIPPLE-AB12-CD34-EF56-GH78")
            XCTFail("only the published test key unlocks a test build")
        } catch {}
        let state = try await service.activate(key: " kipple-test-0000-0000-0000\n")
        XCTAssertTrue(state.isPro)
        await service.deactivate()
        let after = await service.currentState()
        XCTAssertEqual(after, .free)
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func testSizesReadLikePeopleSayThem() {
        XCTAssertEqual(Int64(0).byteString, "0 bytes")
        XCTAssertEqual(Int64(408_400_000).byteString, "408 MB")
        XCTAssertEqual(Int64(14_000_000_000).byteString, "14 GB")
        XCTAssertEqual(Int64(37_940_000_000).byteString, "37.9 GB")
        XCTAssertEqual(Int64(137_400_000_000).byteString, "137 GB")
        XCTAssertEqual(Int64(456_180_000_000).byteString, "456 GB")
        XCTAssertEqual(Int64(1_200_000_000_000).byteString, "1.2 TB")
        XCTAssertEqual(Int64(-5).byteString, "0 bytes")
    }

    func testUnexplainedGapIsNeverNegative() {
        let report = ScanReport(results: [], context: [ContextBucket(id: "a", name: "A", symbol: "x", bytes: 900)],
                                disk: DiskInfo(totalBytes: 1_000, availableBytes: 500), fullDiskAccess: true, duration: 0)
        XCTAssertEqual(report.unexplainedBytes, 0)
    }
}

final class EverydaySizeTests: XCTestCase {
    func testSizesInEverydayTerms() {
        XCTAssertNil(Int64(50_000_000).everyday, "too small to be worth saying")
        XCTAssertEqual(Int64(300_000_000).everyday, "about 100 photos")
        XCTAssertEqual(Int64(12_000_000_000).everyday, "about 3 HD movies")
    }
}

final class FullDiskAccessTests: XCTestCase {
    /// macOS 27.3 dropped the direct link to the Full Disk Access list and has apps added with +.
    func testInstructionsAndLinkChangeWithMacOS27Point3() {
        func version(_ major: Int, _ minor: Int) -> OperatingSystemVersion {
            OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
        }
        for (major, minor) in [(14, 0), (15, 8), (26, 7), (27, 0), (27, 2)] {
            XCTAssertFalse(FullDiskAccess.byHand(on: version(major, minor)), "\(major).\(minor)")
        }
        for (major, minor) in [(27, 3), (27, 4), (28, 0)] {
            XCTAssertTrue(FullDiskAccess.byHand(on: version(major, minor)), "\(major).\(minor)")
        }
        XCTAssertTrue(FullDiskAccess.settingsLink(addedByHand: false).absoluteString.hasSuffix("Privacy_AllFiles"))
        XCTAssertFalse(FullDiskAccess.settingsLink(addedByHand: true).absoluteString.contains("Privacy_AllFiles"))
    }

    /// On macOS 27 the first probe (TCC.db) isn't in the home folder any more: the next one decides.
    func testAccessIsFoundWithoutTheOldDatabase() throws {
        let home = try TempHome()
        XCTAssertFalse(FullDiskAccess.isGranted(home: home.url), "nothing to read")
        try home.makeFile("Library/Safari/Bookmarks.plist", bytes: 10)
        XCTAssertTrue(FullDiskAccess.isGranted(home: home.url))
    }

    /// A Mac where Safari was never opened has none of those files: whether the Trash can be listed decides.
    func testTheTrashDecidesWhenSafariWasNeverOpened() throws {
        let home = try TempHome()
        let trash = try home.makeDir(".Trash").path
        XCTAssertTrue(FullDiskAccess.isGranted(home: home.url))
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: trash)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: trash) }
        XCTAssertFalse(FullDiskAccess.isGranted(home: home.url), "a Trash it can't list means no access")
    }
}
