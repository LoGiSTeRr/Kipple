import XCTest
@testable import KippleCore

final class UnknownSpaceFinderTests: XCTestCase {
    /// Small enough for test fixtures made of a few real files.
    private let minimum: Int64 = 64_000
    private let emptyCatalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [])

    private func finder(_ home: TempHome, catalog: CulpritCatalog? = nil, report: ScanReport? = nil,
                        fda: Bool = true) -> UnknownSpaceFinder {
        UnknownSpaceFinder(home: home.url, catalog: catalog ?? emptyCatalog, report: report, fullDiskAccess: fda,
                           minimumBytes: minimum)
    }

    /// The path below the fake home, whichever spelling (/var or /private/var) macOS used.
    private func rel(_ url: URL, _ home: TempHome) -> String {
        let base = home.url.standardizedFileURL.resolvingSymlinksInPath().path
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        return path.hasPrefix(base + "/") ? String(path.dropFirst(base.count + 1)) : path
    }

    /// Names without digits and without a shared first word, so they never form a group.
    private func names(_ count: Int, ext: String = "bin") -> [String] {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        return (0..<count).map { "f\(letters[$0 / 26])\(letters[$0 % 26]).\(ext)" }
    }

    /// `count` files of `bytes` each in `folder`.
    private func fill(_ home: TempHome, _ folder: String, count: Int, bytes: Int, ext: String = "bin") throws {
        for name in names(count, ext: ext) { try home.makeFile("\(folder)/\(name)", bytes: bytes) }
    }

    // MARK: Drill down

    func testADominantChildReplacesItsFolderAllTheWayDown() async throws {
        let home = try TempHome()
        try home.makeFile("Projects/notes.txt", bytes: 10_000)
        try home.makeFile("Projects/app/readme.md", bytes: 10_000)
        try fill(home, "Projects/app/out/cache", count: 8, bytes: 30_000)

        let found = try await finder(home).find()
        XCTAssertEqual(found.count, 1)
        let c = try XCTUnwrap(found.first)
        XCTAssertEqual(c.id, "c1")
        XCTAssertEqual(c.kind, .folder)
        XCTAssertEqual(rel(c.url, home), "Projects/app/out/cache", "Projects → app → out → cache, each over 70%")
        XCTAssertEqual(c.members, [c.url])
        XCTAssertNil(c.pattern)
        XCTAssertGreaterThanOrEqual(c.bytes, 8 * 30_000)
        XCTAssertNotNil(c.newestModification)
    }

    func testBigChildrenWithoutADominantOneAreCandidatesAndTheRestIsNot() async throws {
        let home = try TempHome()
        try fill(home, "Work/alpha", count: 4, bytes: 30_000)   // ~128 KB
        try fill(home, "Work/bravo", count: 3, bytes: 30_000)   // ~96 KB
        try home.makeFile("Work/loose.bin", bytes: 50_000)        // under the minimum: what remains

        let found = try await finder(home).find()
        XCTAssertEqual(found.map { rel($0.url, home) }, ["Work/alpha", "Work/bravo"])
        XCTAssertFalse(found.contains { rel($0.url, home) == "Work" }, "the rest of Work is not a candidate")
    }

    // MARK: Groups

    func testLookAlikeFoldersBecomeOneGroup() async throws {
        let home = try TempHome()
        for name in ["bundle-air-ep01", "bundle-air-ep02", "bundle-wood"] {
            try home.makeFile("Renders/out/\(name)/chunk.js", bytes: 40_000)
        }
        try home.makeFile("Renders/out/notes.txt", bytes: 1_000)

        let found = try await finder(home).find()
        XCTAssertEqual(found.count, 1)
        let group = try XCTUnwrap(found.first)
        XCTAssertEqual(group.kind, .group)
        XCTAssertEqual(group.pattern, "bundle-*")
        XCTAssertEqual(rel(group.url, home), "Renders/out", "a group's url is the members' parent")
        XCTAssertEqual(group.members.map(\.lastPathComponent), ["bundle-air-ep01", "bundle-air-ep02", "bundle-wood"])
        XCTAssertGreaterThanOrEqual(group.bytes, 3 * 40_000)
    }

    func testTwoLookAlikesAreNotAGroup() async throws {
        let home = try TempHome()
        for name in ["bundle-1", "bundle-2"] {
            try home.makeFile("Renders/out/\(name)/chunk.js", bytes: 40_000)
        }
        let found = try await finder(home).find()
        XCTAssertEqual(found.map(\.kind), [.folder])
        XCTAssertEqual(found.map { rel($0.url, home) }, ["Renders/out"], "no group, no big child: the folder itself")
    }

    func testNamePatterns() {
        func patterns(_ names: [String], bytes: Int64 = 100) -> [String] {
            UnknownSpaceFinder.groupPatterns(names.map { (name: $0, bytes: bytes) }, minimumBytes: 0).map(\.pattern)
        }
        XCTAssertEqual(patterns(["app-1.42.3", "app-1.42.4", "app-1.43.0"]), ["app-*"])
        XCTAssertEqual(patterns(["bundle-air-ep01", "bundle-air-ep02", "bundle-wood"]), ["bundle-*"])
        XCTAssertEqual(patterns(["2026-11-20 21-15-36.mp4", "2026-11-21 08-00-01.mp4", "2026-11-22 10-10-10.mp4"]),
                       ["YYYY-MM-DD*.mp4"])
        XCTAssertEqual(patterns(["frame0001.png", "frame0002.png", "Frame0003.PNG"]), ["frame*.png"], "case doesn't matter")
        XCTAssertEqual(patterns(["Screen Recording 2026-11-20 at 21.15.36.mov", "Screen Recording 2026-11-21 at 08.00.01.mov",
                                 "Screen Recording 2026-11-22 at 10.10.10.mov"]), ["Screen Recording * at *.mov"])
        XCTAssertEqual(patterns(["clip-1.mp4", "clip-2.mov", "clip-3.mp4"]), [], "extensions must match")
        XCTAssertEqual(patterns(["Alpha", "Beta", "Gamma"]), [])
        XCTAssertEqual(patterns(["v-1", "v-2"]), [], "two aren't a group")

        // The more specific pattern wins; what's left can still share a first word.
        let mixed = UnknownSpaceFinder.groupPatterns(
            ["out-1", "out-2", "out-3", "out-final", "out-old", "out-new"].map { (name: $0, bytes: Int64(10)) },
            minimumBytes: 0)
        XCTAssertEqual(mixed.map(\.pattern).sorted(), ["out-*", "out-*"].sorted())
        XCTAssertEqual(Set(mixed.flatMap(\.names)).count, 6, "every name in exactly one group")

        // Together they must reach the minimum.
        XCTAssertEqual(UnknownSpaceFinder.groupPatterns(["a-1", "a-2", "a-3"].map { (name: $0, bytes: Int64(10)) },
                                                        minimumBytes: 31).count, 0)
        // Biggest member first, ties by name.
        let ordered = UnknownSpaceFinder.groupPatterns(
            [(name: "x-1", bytes: Int64(5)), (name: "x-2", bytes: Int64(9)), (name: "x-3", bytes: Int64(5))], minimumBytes: 0)
        XCTAssertEqual(ordered.first?.names, ["x-2", "x-1", "x-3"])
    }

    // MARK: Exclusions

    func testClaimedPathsAreSubtractedNotJustSkipped() async throws {
        let home = try TempHome()
        try home.makeFile("Work/cache/big.bin", bytes: 300_000)
        try home.makeFile("Work/src/main.swift", bytes: 20_000)
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "wc", name: "Work cache", summary: "s", paths: ["~/Work/cache"]),
        ])
        let claimed = try await finder(home, catalog: catalog).find()
        XCTAssertTrue(claimed.isEmpty, "without the claimed cache, Work is small: \(claimed.map(\.url.path))")

        let unclaimed = try await finder(home).find()
        XCTAssertTrue(unclaimed.contains { rel($0.url, home).hasPrefix("Work/cache") })
    }

    func testAClaimedFolderInsideIsSubtractedFromTheCandidate() async throws {
        let home = try TempHome()
        try fill(home, "Big/data", count: 6, bytes: 30_000)         // ~196 KB of its own
        try home.makeFile("Big/data/cache/blob.bin", bytes: 1_000_000)
        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "dc", name: "Data cache", summary: "s", paths: ["~/Big/data/cache"]),
        ])
        let found = try await finder(home, catalog: catalog).find()
        let c = try XCTUnwrap(found.first)
        XCTAssertEqual(rel(c.url, home), "Big/data")
        XCTAssertLessThan(c.bytes, 500_000, "the claimed cache isn't counted again")
    }

    func testReportItemsAreLeftOutButEarlierAIFindingsAreNot() async throws {
        let home = try TempHome()
        try fill(home, "Media/clips", count: 4, bytes: 30_000)
        try fill(home, "Stuff/renders", count: 4, bytes: 30_000)
        let known = Culprit(id: "x", name: "X", summary: "s", risk: .review, paths: ["~/Media/clips"])
        let ai = AIFindings.reviewCulprit(paths: [home.path("Stuff/renders").path])
        let report = ScanReport(results: [
            CulpritResult(culprit: known, status: .found, items: [ScanItem(id: "m", title: "m", url: home.path("Media/clips"))]),
            CulpritResult(culprit: ai, status: .found, items: [ScanItem(id: "s", title: "s", url: home.path("Stuff/renders"))]),
        ], context: [], disk: nil, fullDiskAccess: true, duration: 0)

        let found = try await finder(home, report: report).find()
        XCTAssertEqual(found.map { rel($0.url, home) }, ["Stuff/renders"])
    }

    // MARK: Never candidates

    func testProtectedAndNeverTrashFoldersAreNeverCandidatesButTheirChildrenCanBe() async throws {
        let home = try TempHome()
        try fill(home, "Documents/BigProject", count: 8, bytes: 30_000)
        try home.makeFile("Documents/note.txt", bytes: 1_000)
        try fill(home, "Movies", count: 8, bytes: 30_000, ext: "mov")   // only loose files: Movies itself would be it
        try home.makeFile(".ssh/keys.bin", bytes: 300_000)
        try home.makeFile(".Trash/old.bin", bytes: 300_000)
        try home.makeFile("Library/Application Support/Kipple/big.bin", bytes: 300_000)
        try fill(home, "Library/Application Support/SomeApp", count: 8, bytes: 30_000)

        let found = try await finder(home, fda: true).find()
        let paths = Set(found.map { rel($0.url, home) })
        XCTAssertEqual(paths, ["Documents/BigProject", "Library/Application Support/SomeApp"])

        // And PathGuard agrees with what was offered.
        let pathGuard = PathGuard(culprits: [AIFindings.reviewCulprit(paths: found.map(\.url.path))], home: home.url)
        for c in found {
            XCTAssertTrue(pathGuard.check(c.url, culpritID: AIFindings.reviewCulpritID).isAllowed, c.url.path)
        }
    }

    func testWithoutFullDiskAccessPrivateFoldersAndLibrariesAreNeverOpened() async throws {
        let home = try TempHome()
        for folder in ["Documents/BigProject", "Desktop/Big", "Downloads/Big", "Library/Containers/com.example.app/Data"] {
            try fill(home, folder, count: 8, bytes: 30_000)
        }
        try home.makeFile("Pictures/Photos Library.photoslibrary/originals/big.bin", bytes: 300_000)
        try home.makeFile("Music/Music/Media/song.bin", bytes: 300_000)
        try fill(home, "Pictures/Wallpapers", count: 8, bytes: 30_000, ext: "jpg")

        let without = try await finder(home, fda: false).find()
        XCTAssertEqual(without.map { rel($0.url, home) }, ["Pictures/Wallpapers"])
        XCTAssertLessThan(without.first?.bytes ?? .max, 300_000, "the Photos library isn't measured into Pictures")

        let with = try await finder(home, fda: true).find()
        let paths = Set(with.map { rel($0.url, home) })
        XCTAssertTrue(paths.contains("Documents/BigProject"))
        XCTAssertTrue(paths.contains("Desktop/Big"))
        XCTAssertTrue(paths.contains { $0.hasPrefix("Library/Containers/com.example.app") })
        XCTAssertFalse(paths.contains { $0.contains(".photoslibrary") }, "protected whatever the access")
    }

    func testSymlinksAreNeverFollowed() async throws {
        let home = try TempHome()
        let outside = try TempHome()
        try fill(outside, "big", count: 8, bytes: 30_000)
        try FileManager.default.createSymbolicLink(at: home.path("LinkToBig"), withDestinationURL: outside.path("big"))
        try fill(home, "Stuff", count: 3, bytes: 30_000)
        try FileManager.default.createSymbolicLink(at: home.path("Stuff/link"), withDestinationURL: outside.path("big"))

        let found = try await finder(home).find()
        XCTAssertEqual(found.map { rel($0.url, home) }, ["Stuff"])
        XCTAssertLessThan(found.first?.bytes ?? .max, 150_000, "the link adds nothing")
    }

    // MARK: Limits and order

    func testAtMostTwentyBiggestFirstEachAtLeastTheMinimum() async throws {
        let home = try TempHome()
        for i in 0..<25 { try fill(home, "Root \(i)", count: 8 + i, bytes: 10_000) }
        try fill(home, "Tiny", count: 2, bytes: 10_000)

        let found = try await finder(home).find()
        XCTAssertEqual(found.count, UnknownSpaceFinder.maxCandidates)
        XCTAssertEqual(found.map(\.id), (1...20).map { "c\($0)" })
        XCTAssertEqual(found.map(\.bytes), found.map(\.bytes).sorted(by: >))
        XCTAssertEqual(rel(found[0].url, home), "Root 24")
        XCTAssertEqual(rel(found[19].url, home), "Root 5", "the five smallest roots don't make the list")
        XCTAssertTrue(found.allSatisfy { $0.bytes >= minimum })
        XCTAssertFalse(found.contains { rel($0.url, home) == "Tiny" })
    }

    func testNothingBigMeansNoCandidates() async throws {
        let home = try TempHome()
        try home.makeFile("Small/a.bin", bytes: 1_000)
        let found = try await finder(home).find()
        XCTAssertTrue(found.isEmpty)
    }

    func testProgressCountsEveryMeasurement() async throws {
        let home = try TempHome()
        try fill(home, "Projects/app", count: 8, bytes: 30_000)
        let progress = ScanProgress()
        _ = try await finder(home).find(progress: progress)
        let snapshot = progress.snapshot
        XCTAssertGreaterThan(snapshot.totalJobs, 0)
        XCTAssertEqual(snapshot.completedJobs, snapshot.totalJobs)
    }

    func testCancellationStopsTheSearch() async throws {
        let home = try TempHome()
        for i in 0..<30 { try fill(home, "Root \(i)", count: 8, bytes: 10_000) }
        let search = finder(home)
        let task = Task { try await search.find() }
        task.cancel()
        do {
            _ = try await task.value
            // Finishing before the cancel landed is fine too; it must never hang or crash.
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }
}
