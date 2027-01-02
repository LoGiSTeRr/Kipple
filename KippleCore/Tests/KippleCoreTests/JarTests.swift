import XCTest
@testable import KippleCore

final class JarTests: XCTestCase {
    private let gb: Int64 = 1_000_000_000

    private func report(usedGB: Int64 = 249, totalGB: Int64 = 256) -> ScanReport {
        func item(_ id: String, _ g: Double, bundle: String? = nil) -> ScanItem {
            ScanItem(id: id, title: id, bundleID: bundle, bytes: Int64(g * 1e9))
        }
        let adobe = Culprit(id: "adobe-media-cache", name: "Adobe video previews", category: .caches, symbol: "film", risk: .safe)
        let caches = Culprit(id: "app-caches", name: "App caches", category: .caches, symbol: "archivebox", risk: .safe, detector: .appCaches)
        let backups = Culprit(id: "ios-backups", name: "iPhone & iPad backups", category: .backups, symbol: "iphone", risk: .review, fix: .trash, detector: .iosBackups)
        let photos = Culprit(id: "photos-library", name: "Photos library", category: .photosAndMessages, symbol: "photo", risk: .guideOnly, fix: .guide)
        let snaps = Culprit(id: "tm-snapshots", name: "Time Machine local copies", category: .backups, symbol: "clock", risk: .review, fix: .action, detector: .timeMachineSnapshots)
        let results = [
            CulpritResult(culprit: adobe, status: .found, items: [item("adobe", 11)]),
            CulpritResult(culprit: caches, status: .found, items: [
                item("spotify", 2.2, bundle: "com.spotify.client"), item("chrome", 1.6), item("slack", 1.2), item("telegram", 1.0), item("tiny", 0.05),
            ]),
            CulpritResult(culprit: backups, status: .found, items: [item("phone-a", 28), item("phone-b", 26)]),
            CulpritResult(culprit: photos, status: .found, items: [item("library", 23.6)]),
            CulpritResult(culprit: snaps, status: .found, items: [item("snap", 0)]),
        ]
        let context = [
            ContextBucket(id: "apps", name: "Apps", symbol: "app", bytes: 44 * gb),
            ContextBucket(id: "personal", name: "Your files", symbol: "person", bytes: 30 * gb),
        ]
        return ScanReport(results: results, context: context,
                          disk: DiskInfo(totalBytes: totalGB * gb, availableBytes: (totalGB - usedGB) * gb),
                          fullDiskAccess: true, duration: 1)
    }

    // MARK: Pebbles

    func testEveryByteAndItemIsAccountedForExactlyOnce() {
        let r = report()
        let pebbles = PebbleBuilder.pebbles(from: r)
        let total = pebbles.reduce(0) { $0 + $1.bytes }
        XCTAssertEqual(total, r.culpritBytes + r.contextBytes + r.unexplainedBytes)

        let itemIDs = pebbles.flatMap(\.itemIDs)
        XCTAssertEqual(itemIDs.count, Set(itemIDs).count, "an item is in two pebbles")
        let expected = Set(r.found.filter(\.sizeIsKnown).flatMap { $0.items.filter { $0.bytes > 0 }.map(\.id) })
        XCTAssertEqual(Set(itemIDs), expected)
    }

    func testBigCulpritsAreSplitButNeverIntoMoreThanThreePebbles() {
        let pebbles = PebbleBuilder.pebbles(from: report())
        let caches = pebbles.filter { $0.culpritID == "app-caches" }
        XCTAssertEqual(caches.count, PebbleBuilder.pebblesPerCulprit)
        XCTAssertEqual(caches.first?.bundleID, "com.spotify.client", "the biggest cache keeps its app for the icon")
        XCTAssertEqual(caches.last?.itemIDs.count, 3, "the smaller ones share the last pebble")
    }

    func testRisksAndKindsComeFromTheCatalog() {
        let pebbles = PebbleBuilder.pebbles(from: report())
        XCTAssertTrue(pebbles.filter { $0.culpritID == "adobe-media-cache" }.allSatisfy(\.isSafe))
        XCTAssertTrue(pebbles.filter { $0.culpritID == "ios-backups" }.allSatisfy(\.isReview))
        XCTAssertFalse(pebbles.first { $0.culpritID == "photos-library" }!.isMovable, "guide-only things never go to the Trash")
        XCTAssertFalse(pebbles.contains { $0.culpritID == "tm-snapshots" }, "unknown sizes don't get a stone")
        XCTAssertTrue(pebbles.contains { $0.kind == .system })
        XCTAssertTrue(pebbles.contains { $0.kind == .context(bucketID: "apps") })
    }

    func testTheUnexplainedSpaceIsSplitIntoMacOSAndTheRest() {
        var r = report()
        r.systemBytes = 14 * gb
        XCTAssertEqual(r.macOSBytes, 14 * gb)
        XCTAssertEqual(r.macOSBytes + r.privateBytes, r.unexplainedBytes)
        let pebbles = PebbleBuilder.pebbles(from: r)
        let mac = pebbles.filter { $0.kind == .system && !$0.isPrivate }
        let rest = pebbles.filter(\.isPrivate)
        XCTAssertEqual(mac.reduce(0) { $0 + $1.bytes }, 14 * gb)
        XCTAssertEqual(rest.reduce(0) { $0 + $1.bytes }, r.privateBytes)
        XCTAssertTrue(mac.allSatisfy { $0.title == "macOS itself" })
        XCTAssertEqual(mac.count, 1, "macOS is one thing, so one stone")
        XCTAssertTrue(rest.allSatisfy { $0.title == "Everything else" && $0.isSlice }, "only when the scan didn't look where it is")
        XCTAssertEqual(pebbles.filter { $0.shortName == "macOS" }.count, 1, "only one stone is painted \"macOS\"")

        r.fullDiskAccess = false
        XCTAssertTrue(PebbleBuilder.pebbles(from: r).filter(\.isPrivate).allSatisfy { $0.title == "Private folders" })
        // A tiny gap is all macOS: the split never goes negative.
        r.systemBytes = 900 * gb
        XCTAssertEqual(r.macOSBytes, r.unexplainedBytes)
        XCTAssertEqual(r.privateBytes, 0)
    }

    func testChunksAreBoundedAndAddUp() {
        for total: Int64 in [1, 3 * gb, 44 * gb, 900 * gb] {
            let parts = PebbleBuilder.chunks(total)
            XCTAssertEqual(parts.reduce(0, +), total)
            XCTAssertTrue((1...PebbleBuilder.maxChunks).contains(parts.count))
        }
        XCTAssertEqual(PebbleBuilder.chunks(0), [])
    }

    // MARK: Sizes

    func testFullerDisksMakeBiggerStones() {
        let pebbles = PebbleBuilder.pebbles(from: report())
        let half = PebbleBuilder.radii(for: pebbles, usedFraction: 0.5)
        let full = PebbleBuilder.radii(for: pebbles, usedFraction: 0.97)
        XCTAssertEqual(half.count, pebbles.count)
        XCTAssertGreaterThan(full.reduce(0, +), half.reduce(0, +))
        XCTAssertTrue(full.allSatisfy { $0 >= PebbleBuilder.minRadius && $0 <= PebbleBuilder.maxRadius })
    }

    // MARK: Physics

    private func pour(usedFraction: Double, seed: UInt64 = 11) -> JarWorld {
        let pebbles = PebbleBuilder.pebbles(from: report())
        let radii = PebbleBuilder.radii(for: pebbles, usedFraction: usedFraction)
        var world = JarWorld(bodies: PebbleBuilder.bodies(for: pebbles, radii: radii, seed: seed).bodies)
        world.schedulePour()
        world.runUntilSettled()
        return world
    }

    func testPouredStonesRestInsideTheJar() {
        let world = pour(usedFraction: 0.97)
        XCTAssertTrue(world.isSettled)
        for b in world.bodies {
            XCTAssertTrue(b.alive)
            XCTAssertGreaterThanOrEqual(b.x - b.radius, JarGeometry.left - 0.5)
            XCTAssertLessThanOrEqual(b.x + b.radius, JarGeometry.right + 0.5)
            XCTAssertLessThanOrEqual(b.y + b.radius, JarGeometry.floor + 0.5)
        }
        XCTAssertGreaterThan(world.pileTop, JarGeometry.neckY, "a full disk still fits below the neck")
    }

    func testTheJarIsAsFullAsTheDisk() {
        let nearlyFull = pour(usedFraction: 0.97).pileTop
        let halfFull = pour(usedFraction: 0.5).pileTop
        XCTAssertLessThan(nearlyFull, halfFull, "a fuller disk reaches higher up the jar (smaller y)")
        let height = JarGeometry.floor - JarGeometry.shoulder
        let fullShare = (JarGeometry.floor - nearlyFull) / height
        XCTAssertGreaterThan(fullShare, 0.75)
    }

    func testPhysicsIsDeterministic() {
        let a = pour(usedFraction: 0.9), b = pour(usedFraction: 0.9)
        XCTAssertEqual(a.bodies, b.bodies)
    }

    func testRemovingStonesLetsTheRestSettleLower() {
        var world = pour(usedFraction: 0.97)
        let before = world.pileTop
        // Take out the top third.
        let top = world.bodies.indices.sorted { world.bodies[$0].y < world.bodies[$1].y }.prefix(world.bodies.count / 3)
        for (n, i) in top.enumerated() { world.schedule(.remove(i), afterSteps: n * 4) }
        var fired: [JarEvent] = []
        for _ in 0..<4000 where !world.isSettled { fired += world.step() }
        XCTAssertEqual(fired.count, top.count, "every removal fires once")
        XCTAssertGreaterThan(world.pileTop, before)
    }

    // MARK: Trash, duplicates, cleaning

    private func trashResult(_ status: CulpritStatus, gb: Double = 0) -> CulpritResult {
        let trash = Culprit(id: PebbleBuilder.trashCulpritID, name: "Trash", category: .leftovers, symbol: "trash",
                            risk: .safe, fix: .action, action: .emptyTrash)
        let items = gb > 0 ? [ScanItem(id: "/Users/me/.Trash", title: "Everything in the Trash", bytes: Int64(gb * 1e9))] : []
        return CulpritResult(culprit: trash, status: status, items: items)
    }

    func testTheTrashIsTheBinNotAPebble() {
        var r = report()
        r.results.append(trashResult(.found, gb: 5))
        let pebbles = PebbleBuilder.pebbles(from: r)
        XCTAssertFalse(pebbles.contains { $0.culpritID == PebbleBuilder.trashCulpritID })
        XCTAssertEqual(PebbleBuilder.trashBytes(in: r), 5 * gb)

        var empty = report()
        empty.results.append(trashResult(.empty))
        XCTAssertEqual(PebbleBuilder.trashBytes(in: empty), 0)

        var hidden = report()
        hidden.results.append(trashResult(.needsFullDiskAccess))
        XCTAssertNil(PebbleBuilder.trashBytes(in: hidden), "unknown is not the same as empty")
        XCTAssertNil(PebbleBuilder.trashBytes(in: report()))
    }

    func testAFolderListedByTwoCulpritsIsShownOnce() {
        var r = report()
        let other = Culprit(id: "also-adobe", name: "Also Adobe", category: .caches, symbol: "film", risk: .safe)
        r.results.append(CulpritResult(culprit: other, status: .found, items: [ScanItem(id: "adobe", title: "adobe", bytes: 11 * gb)]))
        let pebbles = PebbleBuilder.pebbles(from: r)
        XCTAssertEqual(pebbles.flatMap(\.itemIDs).filter { $0 == "adobe" }.count, 1)
        XCTAssertFalse(pebbles.contains { $0.culpritID == "also-adobe" })
    }

    func testOnlyTheBiggestContextStoneIsNamed() {
        let pebbles = PebbleBuilder.pebbles(from: report())
        let apps = pebbles.filter { $0.kind == .context(bucketID: "apps") }
        XCTAssertGreaterThan(apps.count, 1)
        XCTAssertEqual(apps.filter { !$0.shortName.isEmpty }.count, 1)
        XCTAssertEqual(apps.first?.shortName, "Apps")
        XCTAssertEqual(apps.first?.bytes, apps.map(\.bytes).max(), "the named stone is the biggest")
    }

    func testRemovalAccountsForEveryItem() {
        let pebbles = PebbleBuilder.pebbles(from: report())
        let caches = pebbles.indices.filter { pebbles[$0].culpritID == "app-caches" }
        let shared = caches.last!                                   // the shared tail: slack, telegram, tiny
        let spotify = caches.first!
        let removed: Set<String> = ["spotify", "slack", "phone-a"]
        let inTrash: Set<String> = ["spotify", "slack"]             // phone-a was deleted for good
        let r = PebbleBuilder.removal(of: pebbles, removed: removed, inTrash: inTrash)
        XCTAssertTrue(r.gone.contains(spotify))
        XCTAssertTrue(r.shrunk.contains(shared))
        XCTAssertEqual(r.cleanedBytes, Int64(2.2 * 1e9) + Int64(1.2 * 1e9) + 28 * gb)
        XCTAssertEqual(r.trashBytes, Int64(2.2 * 1e9) + Int64(1.2 * 1e9))
        XCTAssertTrue(PebbleBuilder.removal(of: pebbles, removed: removed, inTrash: inTrash, skipping: [spotify]).gone.allSatisfy { $0 != spotify })
    }

    func testRemovingAndRestoringItemsRoundTrips() {
        let pebbles = PebbleBuilder.pebbles(from: report())
        let shared = pebbles.last { $0.culpritID == "app-caches" }!
        let smaller = shared.removing(["slack"])
        XCTAssertEqual(smaller.itemIDs.count, shared.itemIDs.count - 1)
        XCTAssertEqual(smaller.bytes, shared.bytes - Int64(1.2 * 1e9))
        let back = smaller.restoring(["slack", "not-mine"], from: shared)
        XCTAssertEqual(Set(back.itemIDs), Set(shared.itemIDs))
        XCTAssertEqual(back.bytes, shared.bytes)
        XCTAssertEqual(back.restoring(["slack"], from: shared).bytes, shared.bytes, "restoring twice adds nothing")
    }

    func testResizedStonesStayInsideTheJar() {
        var world = pour(usedFraction: 0.9)
        let biggest = world.bodies.indices.max { world.bodies[$0].radius < world.bodies[$1].radius }!
        world.resize(biggest, radius: world.bodies[biggest].radius * 0.5)
        world.runUntilSettled()
        XCTAssertTrue(world.isSettled)
        let b = world.bodies[biggest]
        XCTAssertGreaterThanOrEqual(b.x - b.radius, JarGeometry.left - 0.5)
        XCTAssertLessThanOrEqual(b.y + b.radius, JarGeometry.floor + 0.5)
    }

    func testSeededRandomRepeats() {
        var a = SeededRandom(seed: 3), b = SeededRandom(seed: 3)
        for _ in 0..<10 {
            let x = a.next()
            XCTAssertEqual(x, b.next())
            XCTAssertTrue((0..<1).contains(x))
        }
    }
}
