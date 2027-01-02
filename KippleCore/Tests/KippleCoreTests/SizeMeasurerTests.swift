import XCTest
@testable import KippleCore

final class SizeMeasurerTests: XCTestCase {
    func testMeasuresRealAllocatedSize() throws {
        let home = try TempHome()
        try home.makeFile("box/a.bin", bytes: 100_000)
        try home.makeFile("box/sub/b.bin", bytes: 300_000)
        try home.makeFile("box/sub/deeper/c.bin", bytes: 5)

        let m = SizeMeasurer.measure(home.path("box"))

        XCTAssertEqual(m.fileCount, 3)
        XCTAssertEqual(m.logicalBytes, 400_005)
        // Allocated size is rounded up to whole blocks.
        XCTAssertGreaterThanOrEqual(m.allocatedBytes, 400_005)
        XCTAssertLessThan(m.allocatedBytes, 400_005 + 3 * 64 * 1024)
        XCTAssertFalse(m.rootUnreadable)
    }

    func testSingleFile() throws {
        let home = try TempHome()
        let file = try home.makeFile("one.bin", bytes: 50_000)
        let m = SizeMeasurer.measure(file)
        XCTAssertEqual(m.fileCount, 1)
        XCTAssertGreaterThanOrEqual(m.allocatedBytes, 50_000)
    }

    func testNeverFollowsSymlinks() throws {
        let home = try TempHome()
        try home.makeFile("elsewhere/huge.bin", bytes: 2_000_000)
        try home.makeFile("box/small.bin", bytes: 1_000)
        try FileManager.default.createSymbolicLink(at: home.path("box/link-to-dir"),
                                                   withDestinationURL: home.path("elsewhere"))
        try FileManager.default.createSymbolicLink(at: home.path("box/link-to-file"),
                                                   withDestinationURL: home.path("elsewhere/huge.bin"))

        let m = SizeMeasurer.measure(home.path("box"))

        XCTAssertEqual(m.fileCount, 1)
        XCTAssertLessThan(m.allocatedBytes, 1_000_000, "Symlinked data must not be counted")
    }

    func testSymlinkRootCountsAsZero() throws {
        let home = try TempHome()
        try home.makeFile("real/big.bin", bytes: 500_000)
        try FileManager.default.createSymbolicLink(at: home.path("link"), withDestinationURL: home.path("real"))
        XCTAssertEqual(SizeMeasurer.measure(home.path("link")).allocatedBytes, 0)
    }

    func testExcludedFoldersAreSkipped() throws {
        let home = try TempHome()
        try home.makeFile("box/keep.bin", bytes: 10_000)
        try home.makeFile("box/claimed/skip.bin", bytes: 900_000)

        let excluded: Set<String> = [home.path("box/claimed").path]
        let m = SizeMeasurer.measure(home.path("box"), excluding: excluded)

        XCTAssertEqual(m.fileCount, 1)
        XCTAssertLessThan(m.allocatedBytes, 900_000)
    }

    func testMissingPath() {
        let m = SizeMeasurer.measure(URL(fileURLWithPath: "/definitely/not/here/\(UUID().uuidString)"))
        XCTAssertEqual(m.allocatedBytes, 0)
        XCTAssertEqual(m.fileCount, 0)
        XCTAssertFalse(m.rootUnreadable)
    }

    func testEmptyFolder() throws {
        let home = try TempHome()
        try home.makeDir("empty")
        let m = SizeMeasurer.measure(home.path("empty"))
        XCTAssertEqual(m.allocatedBytes, 0)
        XCTAssertEqual(m.fileCount, 0)
    }

    func testReportsProgress() throws {
        let home = try TempHome()
        for i in 0..<20 { try home.makeFile("box/f\(i).bin", bytes: 1_000) }
        let progress = ScanProgress()
        _ = SizeMeasurer.measure(home.path("box"), progress: progress)
        XCTAssertEqual(progress.snapshot.filesVisited, 20)
        XCTAssertGreaterThan(progress.snapshot.bytesMeasured, 0)
    }

    func testScannerFindsAndMeasuresCulprit() async throws {
        let home = try TempHome()
        try home.makeFile("Library/Developer/Xcode/DerivedData/ProjA-abc/Build/x.bin", bytes: 200_000)
        try home.makeFile("Library/Developer/Xcode/DerivedData/ProjB-def/Build/y.bin", bytes: 100_000)
        try home.makeFile("Library/Caches/com.example.app/blob", bytes: 150_000)
        try home.makeFile("Library/Caches/Homebrew/downloads/z.tar.gz", bytes: 120_000)

        let catalog = CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [
            Culprit(id: "dd", name: "DerivedData", summary: "s", detector: .paths, itemize: .children,
                    paths: ["~/Library/Developer/Xcode/DerivedData"]),
            Culprit(id: "caches", name: "Caches", summary: "s", detector: .appCaches, paths: ["~/Library/Caches"]),
            Culprit(id: "brew", name: "Homebrew", summary: "s", detector: .paths, paths: ["~/Library/Caches/Homebrew"]),
        ])
        let env = ScanEnvironment(home: home.url, fullDiskAccess: false, runCommands: false,
                                  commandRunner: NoCommands(), measureContext: false)
        let report = try await DiskScanner(catalog: catalog, environment: env).scan()

        let dd = try XCTUnwrap(report.results.first { $0.id == "dd" })
        XCTAssertEqual(dd.status, .found)
        XCTAssertEqual(dd.items.count, 2)
        XCTAssertEqual(dd.items.first?.title, "ProjA-abc", "Items sorted by size")

        // Homebrew is claimed by its own culprit, so app caches must not count it twice.
        let caches = try XCTUnwrap(report.results.first { $0.id == "caches" })
        XCTAssertEqual(caches.items.map(\.title), ["com.example.app"])
        XCTAssertEqual(caches.items.first?.bundleID, "com.example.app")

        let brew = try XCTUnwrap(report.results.first { $0.id == "brew" })
        XCTAssertGreaterThanOrEqual(brew.totalBytes, 120_000)
    }

    /// One walk gives the size and the big folders inside, and the parts never add up to more than the whole.
    func testBreakdownNotesTheBigFoldersInside() throws {
        let home = try TempHome()
        try home.makeFile("box/big/deep/deeper/a.bin", bytes: 300_000)
        try home.makeFile("box/big/b.bin", bytes: 20_000)
        try home.makeFile("box/film.mov", bytes: 200_000)
        try home.makeFile("box/small/c.bin", bytes: 20_000)
        try home.makeFile("box/out/d.bin", bytes: 400_000)
        try home.makeDir("box/empty")
        let plain = SizeMeasurer.measure(home.path("box"), excluding: [home.path("box/out").path])
        let m = SizeMeasurer.measure(home.path("box"), excluding: [home.path("box/out").path],
                                     breakdown: Breakdown(levels: 2, minimumBytes: 100_000))
        XCTAssertEqual(m.allocatedBytes, plain.allocatedBytes, "looking closer doesn't change the size")
        XCTAssertEqual(plain.inside, [])
        func name(_ node: SizeNode) -> String { (node.path as NSString).lastPathComponent }
        XCTAssertEqual(m.inside.map(name), ["big", "film.mov"], "the small, the empty and the left-out folder aren't listed")
        let big = try XCTUnwrap(m.inside.first)
        XCTAssertEqual(big.bytes, SizeMeasurer.measure(home.path("box/big")).allocatedBytes)
        XCTAssertEqual(big.inside.map(name), ["deep"])
        XCTAssertEqual(big.inside.first?.inside, [], "two levels, no further")
        XCTAssertFalse(m.inside[1].isDirectory)
        XCTAssertLessThanOrEqual(m.inside.reduce(Int64(0)) { $0 + $1.bytes }, m.allocatedBytes)
    }
}
