import XCTest
@testable import KippleCore

/// "Everything else" is never a number without a place (a tester's Mac showed 309 GB of it, and not a word on where).
final class RestFinderTests: XCTestCase {
    private let size = 40_000

    /// A throwaway disk: its top folder is `disk.url`, Anna's home is Users/anna in it.
    private func report(_ items: [ScanItem] = [], detector: DetectorKind = .paths, fda: Bool = true) -> ScanReport {
        let c = Culprit(id: "fake", name: "Fake", summary: "s", risk: .review, detector: detector, paths: ["~/x"])
        return ScanReport(results: items.isEmpty ? [] : [CulpritResult(culprit: c, status: .found, items: items)],
                          context: [], disk: DiskInfo(totalBytes: 1_000_000_000, availableBytes: 1_000), fullDiskAccess: fda,
                          duration: 1)
    }

    private func find(_ disk: TempHome, _ report: ScanReport) async throws -> RestFindings {
        try await RestFinder(home: disk.path("Users/anna"), report: report, root: disk.url, asksVolumes: false).find()
    }

    private func names(_ findings: RestFindings, _ kind: RestPlace.Kind) -> Set<String> {
        Set(findings.places.first { $0.kind == kind }?.parts.map(\.name) ?? [])
    }

    func testEveryPlaceOutsideKipplesListIsNamed() async throws {
        let disk = try TempHome()
        try disk.makeFile("Users/anna/Projects/film/a.bin", bytes: size)
        try disk.makeFile("Users/anna/.hidden-tool/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Library/Application Support/Orbit/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Library/Group Containers/group.orbit/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Library/Android/sdk/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Library/Mail/V10/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Library/Containers/com.apple.wallpaper/a.bin", bytes: size)
        try disk.makeFile("Users/Shared/Epic Games/a.bin", bytes: size)
        try disk.makeFile("Users/bob/Public/a.bin", bytes: size)
        try disk.makeFile("Library/Application Support/Logic/a.bin", bytes: size)
        try disk.makeFile("Library/Audio/a.bin", bytes: size)
        try disk.makeFile("opt/homebrew/a.bin", bytes: size)
        try disk.makeFile("usr/local/lib/a.bin", bytes: size)
        try disk.makeFile("private/var/folders/zz/a.bin", bytes: size)
        try disk.makeFile("cores/core.1", bytes: size)
        try disk.makeFile("System/Volumes/Data/macOS Install Data/a.bin", bytes: size)

        let found = try await find(disk, report())
        XCTAssertEqual(names(found, .home), ["Projects", ".hidden-tool"])
        XCTAssertEqual(names(found, .appData), ["Orbit", "group.orbit", "Android"])
        XCTAssertEqual(names(found, .appleApps), ["Mail", "com.apple.wallpaper"])
        XCTAssertEqual(names(found, .sharedFolder), ["Epic Games"])
        XCTAssertEqual(names(found, .accounts), ["bob"])
        XCTAssertEqual(names(found, .library), ["Logic", "Audio"])
        XCTAssertEqual(names(found, .tools), ["homebrew", "/usr/local"])
        XCTAssertEqual(names(found, .system), ["Temporary files", "Crash dumps", "macOS Install Data"])
        XCTAssertEqual(found.otherAccounts, 1)
        XCTAssertEqual(found.places.map(\.bytes), found.places.map(\.bytes).sorted(by: >), "biggest first")
    }

    func testNothingTheScanCountedCountsAgain() async throws {
        let disk = try TempHome()
        for folder in ["Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures", ".Trash"] {
            try disk.makeFile("Users/anna/\(folder)/a.bin", bytes: size)
        }
        try disk.makeFile("Applications/Orbit.app/a.bin", bytes: size)
        let caches = try disk.makeFile("Users/anna/Library/Application Support/Orbit/Cache/a.bin", bytes: size)
            .deletingLastPathComponent()
        try disk.makeFile("Users/anna/Library/Application Support/Orbit/data.bin", bytes: size)
        let whole = try disk.makeFile("Library/Application Support/Aerials/a.bin", bytes: size).deletingLastPathComponent()

        let found = try await find(disk, report([ScanItem(id: caches.path, title: "Cache", url: caches, bytes: 1),
                                                 ScanItem(id: whole.path, title: "Aerials", url: whole, bytes: 1)]))
        XCTAssertEqual(found.places.map(\.kind), [.appData], "apps, files, the Trash and the list's own items have rows already")
        let bytes = try XCTUnwrap(found.places.first?.bytes)
        XCTAssertGreaterThanOrEqual(bytes, Int64(size))
        XCTAssertLessThan(bytes, Int64(size) * 2, "the cache inside Orbit's folder is left out")
    }

    func testSimulatorRuntimesAreLeftOutOnlyWhenTheListHasThem() async throws {
        let disk = try TempHome()
        try disk.makeFile("Library/Developer/CoreSimulator/Images/a.dmg", bytes: size)
        try disk.makeFile("System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime/a.dmg", bytes: size)
        let without = try await find(disk, report())
        XCTAssertEqual(Set(without.places.map(\.kind)), [.library, .system])
        let with = try await find(disk, report([ScanItem(id: "iOS", title: "iOS 26", bytes: 1)], detector: .simulatorRuntimes))
        XCTAssertEqual(with.places, [])
    }

    func testWithoutFullDiskAccessNothingIsOpened() async throws {
        let disk = try TempHome()
        try disk.makeFile("Users/anna/Projects/a.bin", bytes: size)
        let found = try await find(disk, report(fda: false))
        XCTAssertEqual(found.places, [])
    }

    func testSymlinksAreNotFollowed() async throws {
        let disk = try TempHome()
        let real = try disk.makeFile("Elsewhere/a.bin", bytes: size).deletingLastPathComponent()
        try disk.makeDir("Users/anna")
        try FileManager.default.createSymbolicLink(at: disk.path("Users/anna/Link"), withDestinationURL: real)
        try FileManager.default.createSymbolicLink(at: disk.path("opt"), withDestinationURL: real)
        let found = try await find(disk, report())
        XCTAssertEqual(found.places, [])
    }

    func testDetailNamesTheBigFoldersAndAIAnswersAreTakenOff() {
        let gb: Int64 = 1_000_000_000
        func part(_ path: String, _ bytes: Int64) -> RestPlace.Part {
            let url = URL(fileURLWithPath: path, isDirectory: true)
            return RestPlace.Part(name: url.lastPathComponent, url: url, bytes: bytes)
        }
        let place = RestPlace(kind: .sharedFolder, parts: [part("/Users/Shared/Small", 5), part("/Users/Shared/Epic Games", 42 * gb),
                                                           part("/Users/Shared/Empty", 0), part("/Users/Shared/Steam", 18 * gb)])
        XCTAssertEqual(place.detail, "Epic Games 42 GB, Steam 18 GB")
        XCTAssertEqual(place.parts.count, 3, "empty folders aren't parts")
        let after = place.subtracting([(path: "/Users/Shared/Epic Games/Old", bytes: 40 * gb), (path: "/Users/Shared/Steam 2", bytes: gb)])
        XCTAssertEqual(after.detail, "Steam 18 GB, Epic Games 2 GB", "only what's inside a folder comes off it")
        XCTAssertEqual(RestPlace(kind: .tools, parts: [part("/opt/homebrew", 5)]).detail, RestPlace(kind: .tools, parts: []).summary)
    }

    func testVolumesOfTheSameDisk() {
        XCTAssertEqual(DiskInfo.container(ofDevice: "/dev/disk3s1s1"), "3")
        XCTAssertEqual(DiskInfo.container(ofDevice: "/dev/disk13s5"), "13")
        XCTAssertNil(DiskInfo.container(ofDevice: "//user@server/share"))
        XCTAssertNil(DiskInfo.container(ofDevice: "com.apple.TimeMachine.2027-01-02@/dev/disk3s5"))
        for volume in DiskInfo.neighborVolumes() {
            XCTAssertGreaterThan(volume.bytes, 0)
            XCTAssertFalse(["/", "/System/Volumes/Data"].contains(volume.path), "these two are measured folder by folder")
        }
    }
}
