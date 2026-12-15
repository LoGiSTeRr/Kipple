import XCTest
@testable import KippleCore

/// Kipple's own logs must never lose entries because one file couldn't be read.
final class LogSafetyTests: XCTestCase {
    func testAnUnreadableRemovalLogIsSetAsideNotOverwritten() async throws {
        let home = try TempHome()
        let url = home.path("RemovalLog.json")
        try Data("{ this is not json".utf8).write(to: url)

        let log = RemovalLog(fileURL: url)
        let entries = await log.entries()
        XCTAssertTrue(entries.isEmpty)
        try await log.append([RemovalLogEntry(culpritID: "c", culpritName: "C", itemTitle: "x", originalPath: "/tmp/x",
                                              trashedPath: nil, bytes: 1, method: .trash)])

        let aside = try FileManager.default.contentsOfDirectory(atPath: home.url.path)
            .filter { $0.hasPrefix("RemovalLog.unreadable-") }
        XCTAssertEqual(aside.count, 1, "the unreadable file is kept next to the new one")
        let kept = try String(contentsOf: home.url.appendingPathComponent(aside[0]), encoding: .utf8)
        XCTAssertEqual(kept, "{ this is not json")
        let fresh = await RemovalLog(fileURL: url).entries()
        XCTAssertEqual(fresh.count, 1)
    }

    func testAnUnreadableHistoryIsSetAsideNotOverwritten() async throws {
        let home = try TempHome()
        let url = home.path("History.json")
        try Data("[{\"broken\": true}]".utf8).write(to: url)

        let history = ChangeHistory(fileURL: url)
        let batches = await history.batches()
        XCTAssertTrue(batches.isEmpty)
        try await history.record(ChangeBatch(title: "t", changes: [FileChange(kind: .rename, from: "/a", to: "/b", bytes: 1)]))

        let aside = try FileManager.default.contentsOfDirectory(atPath: home.url.path)
            .filter { $0.hasPrefix("History.unreadable-") }
        XCTAssertEqual(aside.count, 1)
    }

    func testAMissingLogIsSimplyEmpty() async throws {
        let home = try TempHome()
        let entries = await RemovalLog(fileURL: home.path("none.json")).entries()
        XCTAssertTrue(entries.isEmpty)
        let files = try FileManager.default.contentsOfDirectory(atPath: home.url.path)
        XCTAssertFalse(files.contains { $0.contains("unreadable") }, "nothing to set aside")
    }
}
