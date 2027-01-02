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
        try disk.makeFile("Users/anna/Library/Group Containers/group.com.maker.orbit/a.bin", bytes: size)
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
        XCTAssertEqual(names(found, .appData), ["Orbit", "Android"])
        XCTAssertEqual(names(found, .appleApps), ["Mail", "Wallpaper"])
        XCTAssertEqual(names(found, .sharedFolder), ["Epic Games"])
        XCTAssertEqual(names(found, .accounts), ["bob"])
        XCTAssertEqual(names(found, .library), ["Logic", "Audio"])
        XCTAssertEqual(names(found, .tools), ["Homebrew", "/usr/local"])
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
        let listed = report([ScanItem(id: "iOS", title: "iOS 26", bytes: 1)], detector: .simulatorRuntimes)
        let with = try await find(disk, listed)
        XCTAssertEqual(with.places, [])

        // What macOS makes for them lies in the same folder, and isn't part of their size (56 GB on a test Mac).
        try disk.makeFile("Library/Developer/CoreSimulator/Caches/dyld/25A/iOS/cache", bytes: size)
        let caches = try await find(disk, listed)
        XCTAssertEqual(caches.places.map(\.kind), [.library])
        XCTAssertEqual(names(caches, .library), ["iPhone simulator caches"])
    }

    func testAStoneNeverSaysOnlyTheWrongHalfOfAName() {
        XCTAssertEqual(PebbleBuilder.shortName(for: "iPhone simulators"), "Simulators")
        XCTAssertEqual(PebbleBuilder.shortName(for: "iPhone simulator caches"), "Simulators")
        XCTAssertEqual(PebbleBuilder.shortName(for: "Final Cut Pro"), "Final Cut")
    }

    func testWithoutFullDiskAccessOnlyWhatNeverMakesMacOSAsk() async throws {
        let disk = try TempHome()
        try disk.makeFile("Users/anna/Projects/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Documents/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Library/Application Support/Orbit/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Library/Application Support/AddressBook/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Library/Containers/com.maker.orbit/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Library/Mail/a.bin", bytes: size)
        try disk.makeFile("Users/bob/Public/a.bin", bytes: size)
        let found = try await find(disk, report(fda: false))
        XCTAssertEqual(names(found, .home), ["Projects"])
        XCTAssertEqual(names(found, .appData), ["Orbit"])
        XCTAssertEqual(Set(found.places.map(\.kind)), [.home, .appData], "other apps' containers, Mail and other accounts stay shut")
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

    private let gb: Int64 = 1_000_000_000

    private func part(_ path: String, _ bytes: Int64, _ inside: [SpacePart] = []) -> SpacePart {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        return SpacePart(name: url.lastPathComponent, url: url, bytes: bytes, inside: inside)
    }

    func testAIAnswersAreTakenOffWhereTheyAre() {
        let place = RestPlace(kind: .sharedFolder, parts: [
            part("/Users/Shared/Small", 5),
            part("/Users/Shared/Epic Games", 42 * gb, [part("/Users/Shared/Epic Games/Old", 40 * gb)]),
            part("/Users/Shared/Empty", 0), part("/Users/Shared/Steam", 18 * gb),
        ])
        XCTAssertEqual(SpacePart.line(place.parts), "Epic Games 42 GB, Steam 18 GB")
        XCTAssertEqual(place.parts.count, 3, "empty folders aren't parts")
        let after = place.subtracting([(path: "/Users/Shared/Epic Games/Old", bytes: 40 * gb), (path: "/Users/Shared/Steam 2", bytes: gb)])
        XCTAssertEqual(SpacePart.line(after.parts), "Steam 18 GB, Epic Games 2 GB", "only what's inside a folder comes off it")
        XCTAssertEqual(after.parts.last { $0.name == "Epic Games" }?.inside, [], "and it's not in the folder's list either")
        XCTAssertNil(SpacePart.line([part("/opt/homebrew", 5)]), "nothing big, nothing to say")
    }

    func testFoldersWithACodeForANameSayWhatTheyAre() throws {
        let disk = try TempHome()
        func write(_ path: String, _ plist: [String: Any]) throws {
            let url = disk.path(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: url)
        }
        let device = "Library/Developer/CoreSimulator/Devices/0B4A4C0E-5A3B-4E0E-9B7C-2D1F0A9E8C11"
        try write(device + "/device.plist", ["name": "iPhone 17 Pro"])
        XCTAssertEqual(PartName.readable(disk.path(device)), "iPhone 17 Pro")
        let container = "Library/Containers/1C4A4C0E-5A3B-4E0E-9B7C-2D1F0A9E8C12"
        try write(container + "/.com.apple.containermanagerd.metadata.plist", ["MCMMetadataIdentifier": "com.maker.orbit"])
        XCTAssertEqual(PartName.readable(disk.path(container)), "Orbit")
        XCTAssertEqual(PartName.bundleID(of: disk.path(container)), "com.maker.orbit")
    }

    func testNamesPeopleKnow() {
        func name(_ path: String) -> String { PartName.readable(URL(fileURLWithPath: path, isDirectory: true)) }
        let library = "/Users/anna/Library"
        XCTAssertEqual(name("\(library)/Group Containers/group.net.whatsapp.WhatsApp.shared"), "WhatsApp")
        XCTAssertEqual(name("\(library)/Group Containers/UBF8T346G9.Office"), "Office")
        XCTAssertEqual(name("\(library)/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram"), "Telegram")
        XCTAssertEqual(name("\(library)/Containers/com.docker.docker"), "Docker")
        XCTAssertEqual(name("\(library)/Containers/com.apple.Photos"), "Photos")
        XCTAssertEqual(name("\(library)/Developer/CoreSimulator"), "iPhone simulators")
        let caches = "/Library/Developer/CoreSimulator/Caches/dyld/24H241/com.apple.CoreSimulator.SimRuntime"
        XCTAssertEqual(name("\(caches).iOS-26-2.23C54"), "iOS 26.2", "not CoreSimulator, four times in a row")
        XCTAssertEqual(name("\(caches).xrOS-2-5"), "visionOS 2.5")
        XCTAssertEqual(name("\(library)/Application Support/Google"), "Google")
        XCTAssertEqual(name("/Applications/Final Cut Pro.app"), "Final Cut Pro")
        XCTAssertEqual(name("/Users/anna/Pictures/Photos Library.photoslibrary"), "Photos Library")
        XCTAssertEqual(name("/Users/anna/site.v2.final"), "site.v2.final", "a folder someone named keeps its name")
        XCTAssertEqual(PartName.bundleID(of: URL(fileURLWithPath: "\(library)/Group Containers/group.net.whatsapp.WhatsApp.shared")),
                       "net.whatsapp.WhatsApp")
        XCTAssertNil(PartName.bundleID(of: URL(fileURLWithPath: "/Users/anna/site.v2.final")))
    }

    // MARK: What the report and the jar make of it

    /// A full Mac like the one that showed 309 GB of gray.
    private func developerReport(fda: Bool = true) -> ScanReport {
        let home = "/Users/anna"
        let apps: [SpacePart] = (1...12).map { part("/Applications/App \($0).app", Int64($0) * gb / 2) } + [part("/Applications/Tiny.app", gb)]
        let projects: [SpacePart] = (1...6).map { part("\(home)/Projects/p\($0)", Int64($0 * 8) * gb) }
        let small: [SpacePart] = (1...30).map { part("\(home)/Library/Application Support/s\($0)", gb / 2) }
        var r = ScanReport(
            results: [],
            context: [
                ContextBucket(id: "apps", name: "Apps", symbol: "app", bytes: 40 * gb, parts: apps),
                ContextBucket(id: "personal", name: "Your files", symbol: "person", bytes: 30 * gb,
                              parts: [part("\(home)/Movies", 30 * gb, [part("\(home)/Movies/Film", 22 * gb)])]),
            ],
            disk: DiskInfo(totalBytes: 494 * gb, availableBytes: 26 * gb), fullDiskAccess: fda, duration: 1, systemBytes: 14 * gb,
            rest: RestFindings(places: [
                RestPlace(kind: .home, parts: [part("\(home)/Projects", 190 * gb, projects)]),
                RestPlace(kind: .appData, parts: [part("\(home)/Library/Application Support/Orbit", 90 * gb)] + small),
                RestPlace(kind: .system, parts: [part("/private/var/folders", 9 * gb)]),
            ]))
        r.noteUnseen()
        return r
    }

    func testEveryGigabyteHasAPlace() {
        let r = developerReport()
        XCTAssertEqual(r.privateBytes, 384 * gb)
        XCTAssertEqual(r.places.reduce(Int64(0)) { $0 + $1.bytes }, r.privateBytes)
        XCTAssertEqual(r.hiddenBytes, 0)
        XCTAssertEqual(r.places.first { $0.kind == .unseen }?.bytes, 80 * gb, "what no folder accounts for is named too")
        XCTAssertEqual(r.explainedBytes, r.disk!.usedBytes - 80 * gb)
        var shared = r
        shared.rest?.otherAccounts = 1
        XCTAssertEqual(shared.places.first { $0.kind == .accounts }?.bytes, 80 * gb)
    }

    func testNoStoneIsASliceOfANumber() {
        let r = developerReport()
        let stones = PebbleBuilder.pebbles(from: r)
        XCTAssertEqual(stones.reduce(Int64(0)) { $0 + $1.bytes }, r.disk!.usedBytes, "the jar is the disk")
        XCTAssertFalse(stones.contains { $0.isSlice || $0.isPrivate || $0.title == "Everything else" })
        XCTAssertEqual(Set(stones.map(\.id)).count, stones.count)
        XCTAssertTrue(stones.allSatisfy { !$0.title.isEmpty && $0.bytes > 0 })
        // The big folder of projects is opened: a stone for each, with its real size, and one for the rest of it.
        XCTAssertEqual(stones.first { $0.title == "p6" }?.bytes, 48 * gb)
        XCTAssertEqual(stones.first { $0.title == "Projects, the rest" }?.bytes, 22 * gb)
        XCTAssertNil(stones.first { $0.title == "Projects" })
        XCTAssertEqual(stones.first { $0.title == "Smaller app data" }?.bytes, 15 * gb)
        XCTAssertEqual(stones.filter { $0.kind == .context(bucketID: "apps") }.count, PebbleBuilder.maxAppStones + 1)
        XCTAssertEqual(stones.filter { $0.title == "macOS itself" }.count, 1)
        XCTAssertLessThanOrEqual(stones.count, 40, "a jar, not gravel")
    }

    func testAFolderThatIsMostlyOneFolderIsOpenedAgain() {
        let work = part("/Users/anna/dev/work", 95 * gb, [part("/Users/anna/dev/work/shop", 50 * gb), part("/Users/anna/dev/work/site", 40 * gb)])
        let (own, shared) = PebbleBuilder.choose([PebbleBuilder.Piece(part: part("/Users/anna/dev", 100 * gb, [work]), opens: true)], limit: 16)
        XCTAssertEqual(own.map(\.part.name).sorted(), ["dev, the rest", "shop", "site", "work, the rest"])
        XCTAssertEqual((own + shared).reduce(Int64(0)) { $0 + $1.part.bytes }, 100 * gb)
        let (one, _) = PebbleBuilder.choose([PebbleBuilder.Piece(part: work, opens: true)], limit: 1)
        XCTAssertEqual(one.map(\.part.name), ["work"], "no room to open it: it stays one stone")
    }

    func testWithoutFullDiskAccessTheRestIsPrivateFolders() {
        let r = developerReport(fda: false)
        XCTAssertEqual(r.hiddenBytes, 80 * gb)
        let stones = PebbleBuilder.pebbles(from: r)
        XCTAssertEqual(stones.reduce(Int64(0)) { $0 + $1.bytes }, r.disk!.usedBytes)
        XCTAssertEqual(stones.filter(\.isPrivate).reduce(Int64(0)) { $0 + $1.bytes }, 80 * gb)
        XCTAssertTrue(stones.filter(\.isPrivate).allSatisfy { $0.title == "Private folders" && $0.isSlice })
        XCTAssertNotNil(stones.first { $0.title == "p6" }, "what Kipple can see is shown anyway")
    }

    func testWhatIsCleanedOrLeftOutNeverTurnsIntoSomethingElse() {
        var r = developerReport()
        let cache = Culprit(id: "cache", name: "Big cache", summary: "s", risk: .safe, detector: .paths, paths: ["~/x"])
        r.results = [CulpritResult(culprit: cache, status: .found, items: [ScanItem(id: "/c", title: "c", url: URL(fileURLWithPath: "/c"), bytes: 20 * gb)])]
        r.noteUnseen()
        XCTAssertEqual(r.rest?.unseenBytes, 60 * gb)
        let hidden = r.leavingOut(["cache"])
        XCTAssertEqual(hidden.places.first { $0.kind == .leftOut }?.parts.map(\.name), ["Big cache"], "still on the disk, so still in the jar")
        XCTAssertEqual(PebbleBuilder.pebbles(from: hidden).reduce(Int64(0)) { $0 + $1.bytes }, r.disk!.usedBytes)
        r.results = []
        XCTAssertEqual(r.places.first { $0.kind == .unseen }?.bytes, 60 * gb, "deleting a cache doesn't make snapshots grow")
    }

    func testAIAnswersLeaveTheirFolderInTheJarToo() {
        var r = developerReport()
        let ai = Culprit(id: AIFindings.keepCulpritID, name: "AI", category: .aiAnalysis, summary: "s", risk: .guideOnly, detector: .paths, paths: [])
        let path = "/Users/anna/Projects/p6"
        r.results = [CulpritResult(culprit: ai, status: .found, items: [
            ScanItem(id: path, title: "p6", url: URL(fileURLWithPath: path), bytes: 48 * gb, explanation: "A project."),
        ])]
        let stones = PebbleBuilder.pebbles(from: r)
        XCTAssertNil(stones.first { $0.title == "p6" }, "it has AI analysis's stone now")
        XCTAssertEqual(stones.filter { $0.culpritID != nil }.map(\.bytes), [48 * gb])
        XCTAssertEqual(stones.reduce(Int64(0)) { $0 + $1.bytes }, r.disk!.usedBytes)
    }

    /// The whole scan on a throwaway home: what the list doesn't know is measured and placed, nothing twice.
    func testTheScanMeasuresTheRest() async throws {
        let disk = try TempHome()
        try disk.makeFile("Users/anna/Library/Caches/known/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Projects/film/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Library/Application Support/Orbit/a.bin", bytes: size)
        try disk.makeFile("Users/anna/Documents/a.bin", bytes: size)
        try disk.makeFile("opt/homebrew/a.bin", bytes: size)
        let known = Culprit(id: "known", name: "Known", summary: "s", risk: .safe, detector: .paths, paths: ["~/Library/Caches/known"])
        var environment = ScanEnvironment(home: disk.path("Users/anna"), fullDiskAccess: true, runCommands: false,
                                          measureContext: false, measureRest: true)
        environment.diskRoot = disk.url
        let scanner = DiskScanner(catalog: CulpritCatalog(schemaVersion: 1, catalogVersion: 1, culprits: [known]), environment: environment)
        let report = try await scanner.scan()
        let rest = try XCTUnwrap(report.rest)
        func parts(_ kind: RestPlace.Kind) -> [String] { rest.places.first { $0.kind == kind }?.parts.map(\.name) ?? [] }
        XCTAssertEqual(parts(.home), ["Projects"])
        XCTAssertEqual(parts(.appData), ["Orbit"], "Caches holds only what the list has")
        XCTAssertEqual(parts(.tools), ["Homebrew"])
        XCTAssertEqual(rest.places.count, 3, "Documents are the user's files, counted there")
    }

    func testAppsAreOneByOneAndFilesByFolder() {
        let apps = URL(fileURLWithPath: "/Applications"), movies = URL(fileURLWithPath: "/Users/anna/Movies")
        XCTAssertEqual(DiskScanner.parts(of: "apps", [apps: [part("/Applications/A.app", 1), part("/Applications/B.app", 2)]]).map(\.bytes), [2, 1])
        let files = DiskScanner.parts(of: "personal", [movies: [part("/Users/anna/Movies/small", 5), part("/Users/anna/Movies/Film", 3 * gb)]])
        XCTAssertEqual(files.map(\.name), ["Movies"])
        XCTAssertEqual(files.first?.bytes, 3 * gb + 5)
        XCTAssertEqual(files.first?.inside.map(\.name), ["Film"])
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
