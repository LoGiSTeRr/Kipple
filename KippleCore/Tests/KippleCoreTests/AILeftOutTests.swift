import XCTest
@testable import KippleCore

/// Folders the user left out of AI analysis stay out, however the next scan cuts them.
final class AILeftOutTests: XCTestCase {
    private func folder(_ path: String) -> SpaceCandidate {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        return SpaceCandidate(id: "c1", kind: .folder, url: url, members: [url], bytes: 1)
    }

    private func group(_ parent: String, _ names: [String], pattern: String) -> SpaceCandidate {
        let url = URL(fileURLWithPath: parent, isDirectory: true)
        return SpaceCandidate(id: "c2", kind: .group, url: url,
                              members: names.map { url.appendingPathComponent($0, isDirectory: true) },
                              pattern: pattern, bytes: 1)
    }

    func testAFolderStaysOutOneLevelHigherAndLower() {
        var left = AILeftOut()
        XCTAssertTrue(left.isEmpty)
        left.add(folder("/Users/anna/Clients/Acme"))
        XCTAssertTrue(left.covers(folder("/Users/anna/Clients/Acme")))
        XCTAssertTrue(left.covers(folder("/Users/anna/Clients/Acme/Renders")), "inside it")
        XCTAssertTrue(left.covers(folder("/Users/anna/Clients")), "it holds it: its description could name it")
        XCTAssertFalse(left.covers(folder("/Users/anna/Clients/Acme 2")), "only starts the same")
        XCTAssertFalse(left.covers(folder("/Users/anna/Movies/Exports")))
    }

    func testCapitalsAccentsAndPrivateAreTheSameFolder() {
        var left = AILeftOut()
        left.add(folder("/private/var/work/Caf\u{e9}"))
        XCTAssertTrue(left.covers(folder("/var/work/cafe\u{301}")))
    }

    func testLookAlikesStayOutWithNewOnesAndAlone() {
        var left = AILeftOut()
        left.add(group("/Users/anna/out", ["bundle-a1", "bundle-b2", "bundle-c3"], pattern: "bundle-*"))
        XCTAssertEqual(left.count, 1)
        XCTAssertTrue(left.covers(group("/Users/anna/out", ["bundle-d4", "bundle-e5", "bundle-f6"], pattern: "bundle-*")))
        XCTAssertTrue(left.covers(folder("/Users/anna/out/bundle-a1")), "one of them, now big enough on its own")
        XCTAssertTrue(left.covers(folder("/Users/anna/out/bundle-z9/cache")), "inside a new one")
        XCTAssertTrue(left.covers(folder("/Users/anna/out")), "the folder that holds them")
        XCTAssertFalse(left.covers(folder("/Users/anna/out/final")), "something else beside them")
        XCTAssertFalse(left.covers(group("/Users/anna/other", ["bundle-a1", "bundle-b2"], pattern: "bundle-*")),
                       "the same names somewhere else")
    }

    func testLookAlikesWithADateInTheirNameStayOut() {
        var left = AILeftOut()
        // "YYYY-MM-DD*" is a label, not a pattern files can match: the names from that day still count.
        left.add(group("/Users/anna/Shoots", ["2026-05-01 Beach", "2026-06-12 Forest"], pattern: "YYYY-MM-DD*"))
        XCTAssertTrue(left.covers(folder("/Users/anna/Shoots/2026-05-01 Beach")))
        XCTAssertTrue(left.covers(group("/Users/anna/Shoots", ["2026-07-01 Lake"], pattern: "YYYY-MM-DD*")))
    }

    func testAGroupWithOneLeftOutFolderInItStaysOut() {
        var left = AILeftOut()
        left.add(folder("/Users/anna/out/bundle-b2"))
        XCTAssertTrue(left.covers(group("/Users/anna/out", ["bundle-a1", "bundle-b2"], pattern: "bundle-*")))
        XCTAssertFalse(left.covers(group("/Users/anna/out", ["clip-1", "clip-2"], pattern: "clip-*")))
    }

    func testIncludingAgainRemovesWhateverKeptItOut() {
        var left = AILeftOut()
        left.add(folder("/Users/anna/Clients/Acme"))
        left.add(folder("/Users/anna/Movies/Exports"))
        left.add(folder("/Users/anna/Clients/Acme"))
        XCTAssertEqual(left.count, 2, "twice is once")
        left.remove(folder("/Users/anna/Clients"))
        XCTAssertFalse(left.covers(folder("/Users/anna/Clients/Acme")))
        XCTAssertTrue(left.covers(folder("/Users/anna/Movies/Exports")))
        left.removeAll()
        XCTAssertTrue(left.isEmpty)
    }

    func testItSurvivesBeingSaved() throws {
        var left = AILeftOut()
        left.add(folder("/Users/anna/Clients/Acme"))
        left.add(group("/Users/anna/out", ["bundle-a1"], pattern: "bundle-*"))
        let back = try JSONDecoder().decode(AILeftOut.self, from: JSONEncoder().encode(left))
        XCTAssertEqual(back, left)
    }
}
