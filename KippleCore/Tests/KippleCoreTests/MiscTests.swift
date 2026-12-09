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
        let state = try await service.activate(key: "kipple-ab12-cd34-ef56-gh78")
        XCTAssertTrue(state.isPro)
        await service.deactivate()
        let after = await service.currentState()
        XCTAssertEqual(after, .free)
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func testUnexplainedGapIsNeverNegative() {
        let report = ScanReport(results: [], context: [ContextBucket(id: "a", name: "A", symbol: "x", bytes: 900)],
                                disk: DiskInfo(totalBytes: 1_000, availableBytes: 500), fullDiskAccess: true, duration: 0)
        XCTAssertEqual(report.unexplainedBytes, 0)
    }
}
