import XCTest
@testable import KippleCore

/// Records commands instead of running them.
final class RecordingRunner: CommandRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var _calls: [[String]] = []
    var responses: [String: CommandResult] = [:]
    var calls: [[String]] { lock.withLock { _calls } }

    func run(_ executable: String, _ arguments: [String]) async throws -> CommandResult {
        lock.withLock { _calls.append([executable] + arguments) }
        let key = ([URL(fileURLWithPath: executable).lastPathComponent] + arguments).joined(separator: " ")
        if let r = responses[key] { return r }
        if executable == "/usr/bin/xcode-select" {
            // Read-only: lets tests find the real simctl, which is then only *recorded*, never run.
            return try await ProcessRunner().run(executable, arguments)
        }
        return CommandResult(status: 0, stdout: "", stderr: "")
    }
}

final class FakePrivileged: PrivilegedOperations, @unchecked Sendable {
    private let lock = NSLock()
    private var _adminCommands: [[String]] = []
    private var _finderTrashed: [URL] = []
    private var _emptied = 0
    var shouldFail = false
    var adminCommands: [[String]] { lock.withLock { _adminCommands } }
    var finderTrashed: [URL] { lock.withLock { _finderTrashed } }
    var emptied: Int { lock.withLock { _emptied } }

    func trashWithFinder(_ urls: [URL]) async throws {
        if shouldFail { throw FixError.cancelled }
        lock.withLock { _finderTrashed += urls }
        for url in urls { try? FileManager.default.removeItem(at: url) }
    }

    func emptyTrash() async throws {
        if shouldFail { throw FixError.cancelled }
        lock.withLock { _emptied += 1 }
    }

    func runAsAdministrator(_ commands: [[String]], prompt: String) async throws {
        if shouldFail { throw FixError.cancelled }
        lock.withLock { _adminCommands += commands }
    }
}

final class FixerActionTests: XCTestCase {
    private func makeFixer(home: TempHome, culprits: [Culprit], runner: RecordingRunner = RecordingRunner(),
                           privileged: FakePrivileged? = FakePrivileged(), trasher: FakeTrasher = FakeTrasher()) -> Fixer {
        Fixer(pathGuard: PathGuard(culprits: culprits, home: home.url), trasher: trasher, privileged: privileged,
              runner: runner, log: RemovalLog(fileURL: home.path("log.json")), home: home.url)
    }

    // MARK: Docker

    func testDockerReportsWhatDockerFreedNotItsWholeDisk() async throws {
        let home = try TempHome()
        let docker = home.url.appendingPathComponent(".docker/bin/docker")
        try FileManager.default.createDirectory(at: docker.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "#!/bin/sh\n".write(to: docker, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: docker.path)
        let culprit = Culprit(id: "docker-disk", name: "Docker disk image", summary: "s", risk: .review, fix: .action,
                              action: .dockerPrune, confirmation: "c")
        let disk = ScanItem(id: "d", title: "Docker disk", bytes: 31_400_000_000)
        let command = "docker --context desktop-linux system prune --force"

        let runner = RecordingRunner()
        runner.responses[command] = CommandResult(status: 0, stdout: "Deleted Images:\ndeleted: sha256:1f\n\nTotal reclaimed space: 1.093GB\n", stderr: "")
        let freed = await makeFixer(home: home, culprits: [culprit], runner: runner).execute(FixPlan(culprit: culprit, items: [disk]))
        XCTAssertEqual(freed.bytes, 1_093_000_000)
        XCTAssertEqual(freed.succeeded.map(\.id), ["d"])
        XCTAssertTrue(freed.keepsItems)
        XCTAssertFalse(freed.movedToTrash)

        // Nothing to clean isn't "1 item removed".
        runner.responses[command] = CommandResult(status: 0, stdout: "Total reclaimed space: 0B\n", stderr: "")
        let nothing = await makeFixer(home: home, culprits: [culprit], runner: runner).execute(FixPlan(culprit: culprit, items: [disk]))
        XCTAssertTrue(nothing.succeeded.isEmpty)
        XCTAssertEqual(nothing.failed.count, 1)
    }

    func testReadsWhatDockerReclaimed() {
        XCTAssertEqual(Fixer.dockerReclaimed("Total reclaimed space: 212.4MB"), 212_400_000)
        XCTAssertEqual(Fixer.dockerReclaimed("Total reclaimed space: 5.12kB\n"), 5_120)
        XCTAssertEqual(Fixer.dockerReclaimed("Total reclaimed space: 0B"), 0)
        XCTAssertNil(Fixer.dockerReclaimed(""))
        XCTAssertNil(Fixer.dockerReclaimed("Total reclaimed space: a lot"))
    }

    // MARK: Time Machine

    func testTheNewestSnapshotIsNotSuggested() async throws {
        let home = try TempHome()
        let culprit = Culprit(id: "tm", name: "TM", summary: "s", risk: .review, fix: .action,
                              action: .tmutilDeleteSnapshots, detector: .timeMachineSnapshots,
                              confirmation: "c", needsAdmin: true, adminReason: "r")
        let runner = RecordingRunner()
        runner.responses["tmutil listlocalsnapshots /"] = CommandResult(status: 0, stdout: """
        Snapshots for disk /:
        com.apple.TimeMachine.2025-12-31-235900.local
        com.apple.TimeMachine.2026-01-01-005900.local
        com.apple.TimeMachine.2025-12-31-225900.local
        """, stderr: "")
        let env = ScanEnvironment(home: home.url, fullDiskAccess: true, runCommands: true, commandRunner: runner, measureContext: false)
        let items = await CommandDetectors.snapshots(culprit, env: env).result.items
        XCTAssertEqual(items.count, 3)
        XCTAssertEqual(items.filter { !$0.isSuggested }.map(\.id), ["2026-01-01-005900"])
        XCTAssertEqual(items.filter { $0.subtitle != nil }.map(\.id), ["2026-01-01-005900"])
    }

    func testSnapshotDeletionValidatesDatesAndUsesAdmin() async throws {
        let home = try TempHome()
        let culprit = Culprit(id: "tm", name: "TM", summary: "s", risk: .review, fix: .action,
                              action: .tmutilDeleteSnapshots, detector: .timeMachineSnapshots,
                              confirmation: "c", needsAdmin: true, adminReason: "r")
        let privileged = FakePrivileged()
        let runner = RecordingRunner()
        // After deleting, tmutil reports nothing left.
        runner.responses["tmutil listlocalsnapshots /"] = CommandResult(status: 0, stdout: "Snapshots for disk /:\n", stderr: "")
        let fixer = makeFixer(home: home, culprits: [culprit], runner: runner, privileged: privileged)

        let report = await fixer.execute(FixPlan(culprit: culprit, items: [
            ScanItem(id: "ok", title: "ok", token: "2026-12-01-101010"),
            ScanItem(id: "evil", title: "evil", token: "2026-12-01-101010; rm -rf ~"),
        ]))

        XCTAssertEqual(report.succeeded.map(\.id), ["ok"])
        XCTAssertEqual(report.failed.map(\.item.id), ["evil"])
        XCTAssertEqual(privileged.adminCommands, [["/usr/bin/tmutil", "deletelocalsnapshots", "2026-12-01-101010"]])
        XCTAssertFalse(report.movedToTrash)
    }

    func testSnapshotStillPresentIsReportedAsFailure() async throws {
        let home = try TempHome()
        let culprit = Culprit(id: "tm", name: "TM", summary: "s", risk: .review, fix: .action,
                              action: .tmutilDeleteSnapshots, detector: .timeMachineSnapshots,
                              confirmation: "c", needsAdmin: true, adminReason: "r")
        let runner = RecordingRunner()
        runner.responses["tmutil listlocalsnapshots /"] = CommandResult(
            status: 0, stdout: "com.apple.TimeMachine.2026-12-01-101010.local\n", stderr: "")
        let report = await makeFixer(home: home, culprits: [culprit], runner: runner)
            .execute(FixPlan(culprit: culprit, items: [ScanItem(id: "a", title: "a", token: "2026-12-01-101010")]))
        XCTAssertTrue(report.succeeded.isEmpty)
        XCTAssertEqual(report.failed.first?.reason, "macOS kept this snapshot.")
    }

    func testCancelledPasswordPromptChangesNothing() async throws {
        let home = try TempHome()
        let culprit = Culprit(id: "tm", name: "TM", summary: "s", risk: .review, fix: .action,
                              action: .tmutilDeleteSnapshots, detector: .timeMachineSnapshots,
                              confirmation: "c", needsAdmin: true, adminReason: "r")
        let privileged = FakePrivileged()
        privileged.shouldFail = true
        let report = await makeFixer(home: home, culprits: [culprit], privileged: privileged)
            .execute(FixPlan(culprit: culprit, items: [ScanItem(id: "a", title: "a", token: "2026-12-01-101010")]))
        XCTAssertTrue(report.succeeded.isEmpty)
        XCTAssertEqual(report.failed.count, 1)
    }

    // MARK: Simulators

    func testRuntimeDeletionOnlyAcceptsUUIDs() async throws {
        let home = try TempHome()
        let culprit = Culprit(id: "rt", name: "RT", summary: "s", risk: .review, fix: .action,
                              action: .simctlDeleteRuntimes, detector: .simulatorRuntimes, confirmation: "c")
        let runner = RecordingRunner()
        let uuid = "D3A1E9A4-0000-4000-8000-000000000001"
        let report = await makeFixer(home: home, culprits: [culprit], runner: runner).execute(FixPlan(culprit: culprit, items: [
            ScanItem(id: "good", title: "iOS 17.2", token: uuid),
            ScanItem(id: "bad", title: "bad", token: "--all"),
        ]))
        XCTAssertEqual(report.succeeded.map(\.id), ["good"])
        XCTAssertEqual(report.failed.map(\.item.id), ["bad"])
        let simctlCalls = runner.calls.filter { $0.first?.hasSuffix("/simctl") == true }.map { Array($0.dropFirst()) }
        XCTAssertEqual(simctlCalls, [["runtime", "delete", uuid]])
    }

    func testNoXcodeMeansNothingRuns() async throws {
        let home = try TempHome()
        let culprit = Culprit(id: "sim", name: "Sim", summary: "s", fix: .action, action: .simctlDeleteUnavailable,
                              detector: .unavailableSimulators, confirmation: "c")
        let runner = RecordingRunner()
        runner.responses["xcode-select -p"] = CommandResult(status: 0, stdout: "/Library/Developer/CommandLineTools\n", stderr: "")
        let report = await makeFixer(home: home, culprits: [culprit], runner: runner)
            .execute(FixPlan(culprit: culprit, items: [ScanItem(id: "x", title: "x")]))
        XCTAssertTrue(report.succeeded.isEmpty)
        XCTAssertEqual(runner.calls.count, 1, "only xcode-select may run")
    }

    // MARK: Trash & Finder

    func testEmptyTrashEmptiesTheUsersTrashItselfAndIsLoggedAsPermanent() async throws {
        let home = try TempHome()
        try home.makeFile(".Trash/old.pdf", bytes: 10)
        try home.makeFile(".Trash/Folder/inside.txt", bytes: 10)
        let culprit = Culprit(id: "trash", name: "Trash", summary: "s", fix: .action, action: .emptyTrash,
                              paths: ["~/.Trash"], confirmation: "c")
        let privileged = FakePrivileged()
        let log = RemovalLog(fileURL: home.path("log.json"))
        let fixer = Fixer(pathGuard: PathGuard(culprits: [culprit], home: home.url), privileged: privileged,
                          runner: RecordingRunner(), log: log, home: home.url)
        let report = await fixer.execute(FixPlan(culprit: culprit, items: [ScanItem(id: "t", title: "Trash", bytes: 42)]))
        XCTAssertEqual(privileged.emptied, 0, "no Finder: other drives' Trash is left alone")
        XCTAssertEqual(report.succeeded.count, 1)
        XCTAssertTrue(report.failed.isEmpty)
        let left = try FileManager.default.contentsOfDirectory(atPath: home.path(".Trash").path)
        XCTAssertTrue(left.isEmpty)
        let entries = await log.entries()
        XCTAssertEqual(entries.first?.method, .permanent)
    }

    func testALockedFileInTheTrashIsNamedWithoutFailingTheWholeJob() async throws {
        let home = try TempHome()
        try home.makeFile(".Trash/big.mov", bytes: 100)
        let locked = try home.makeFile(".Trash/locked.pdf", bytes: 10)
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: locked.path) }
        let culprit = Culprit(id: "trash", name: "Trash", summary: "s", fix: .action, action: .emptyTrash,
                              paths: ["~/.Trash"], confirmation: "c")
        let fixer = Fixer(pathGuard: PathGuard(culprits: [culprit], home: home.url), privileged: FakePrivileged(),
                          runner: RecordingRunner(), log: RemovalLog(fileURL: home.path("log.json")), home: home.url)
        let report = await fixer.execute(FixPlan(culprit: culprit, items: [ScanItem(id: "t", title: "Trash", bytes: 42)]))
        XCTAssertEqual(report.succeeded.count, 1, "most of it went: that's a success")
        XCTAssertEqual(report.failed.count, 1)
        XCTAssertTrue(report.failed.first?.reason.contains("Locked") ?? false)
        XCTAssertFalse(FileManager.default.fileExists(atPath: home.path(".Trash/big.mov").path))
    }

    func testWhatStaysInTheTrashIsNotCountedAsFreed() async throws {
        let home = try TempHome()
        try home.makeFile(".Trash/big.mov", bytes: 3_000_000)
        let locked = try home.makeFile(".Trash/locked.pdf", bytes: 1_000_000)
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: locked.path) }
        let before = SizeMeasurer.measure(home.path(".Trash")).allocatedBytes
        let culprit = Culprit(id: "trash", name: "Trash", summary: "s", fix: .action, action: .emptyTrash,
                              paths: ["~/.Trash"], confirmation: "c")
        let fixer = Fixer(pathGuard: PathGuard(culprits: [culprit], home: home.url), privileged: FakePrivileged(),
                          runner: RecordingRunner(), log: RemovalLog(fileURL: home.path("log.json")), home: home.url)
        let report = await fixer.execute(FixPlan(culprit: culprit, items: [ScanItem(id: "t", title: "Trash", bytes: before)]))
        let stayed = try XCTUnwrap(report.failed.first?.item)
        XCTAssertEqual(stayed.id, Fixer.stayedInTrashID)
        XCTAssertGreaterThanOrEqual(stayed.bytes, 1_000_000, "the locked file still takes its space")
        XCTAssertLessThan(stayed.bytes, 3_000_000)
        XCTAssertEqual(report.bytes, before - stayed.bytes, "only what went was freed")
    }

    func testATrashKippleCantOpenIsNeverReportedEmpty() async throws {
        let home = try TempHome()
        let kept = try home.makeFile(".Trash/kept.pdf", bytes: 10)
        let trash = home.path(".Trash").path
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: trash)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: trash) }
        let culprit = Culprit(id: "trash", name: "Trash", summary: "s", fix: .action, action: .emptyTrash,
                              paths: ["~/.Trash"], confirmation: "c")
        let fixer = Fixer(pathGuard: PathGuard(culprits: [culprit], home: home.url), privileged: FakePrivileged(),
                          runner: RecordingRunner(), log: RemovalLog(fileURL: home.path("log.json")), home: home.url)
        let report = await fixer.execute(FixPlan(culprit: culprit, items: [ScanItem(id: "t", title: "Trash", bytes: 42)]))
        XCTAssertTrue(report.succeeded.isEmpty)
        XCTAssertTrue(report.failed.first?.reason.contains("Full Disk Access") ?? false)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: trash)
        XCTAssertTrue(FileManager.default.fileExists(atPath: kept.path))
    }

    func testATrashWhereNothingCouldGoIsNotASuccess() async throws {
        let home = try TempHome()
        let locked = try home.makeFile(".Trash/locked.pdf", bytes: 10)
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: locked.path) }
        let culprit = Culprit(id: "trash", name: "Trash", summary: "s", fix: .action, action: .emptyTrash,
                              paths: ["~/.Trash"], confirmation: "c")
        let fixer = Fixer(pathGuard: PathGuard(culprits: [culprit], home: home.url), privileged: FakePrivileged(),
                          runner: RecordingRunner(), log: RemovalLog(fileURL: home.path("log.json")), home: home.url)
        let report = await fixer.execute(FixPlan(culprit: culprit, items: [ScanItem(id: "t", title: "Trash", bytes: 42)]))
        XCTAssertTrue(report.succeeded.isEmpty)
        XCTAssertEqual(report.failed.count, 1)
    }

    func testAdminTrashUsesFinderAndStillChecksTheGuard() async throws {
        let home = try TempHome()
        let video = try home.makeFile("Aerials/4KSDR240FPS/a.mov", bytes: 100)
        let culprit = Culprit(id: "aerial", name: "Aerial", summary: "s", itemize: .children,
                              paths: [home.url.path + "/Aerials/4K*"], needsAdmin: true, adminReason: "r")
        let privileged = FakePrivileged()
        let trasher = FakeTrasher()
        let report = await makeFixer(home: home, culprits: [culprit], privileged: privileged, trasher: trasher)
            .execute(FixPlan(culprit: culprit, items: [
                ScanItem(id: "ok", title: "a.mov", url: video),
                ScanItem(id: "no", title: "keychain", url: home.path("Library/Keychains/login.keychain-db")),
            ]))
        XCTAssertEqual(report.succeeded.map(\.id), ["ok"])
        XCTAssertEqual(report.failed.map(\.item.id), ["no"])
        XCTAssertEqual(privileged.finderTrashed.map(\.lastPathComponent), ["a.mov"])
        XCTAssertTrue(trasher.trashed.isEmpty, "admin items never go through the normal trasher")
    }

    func testAdminTrashNeverHandsFinderALink() async throws {
        let home = try TempHome()
        let video = try home.makeFile("Aerials/4KSDR240FPS/a.mov", bytes: 100)
        let precious = try home.makeFile("Documents/precious.txt", bytes: 10)
        let link = home.path("Aerials/4KLINK")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: precious)
        let culprit = Culprit(id: "aerial", name: "Aerial", summary: "s", itemize: .children,
                              paths: [home.url.path + "/Aerials/4K*"], needsAdmin: true, adminReason: "r")
        let privileged = FakePrivileged()
        let report = await makeFixer(home: home, culprits: [culprit], privileged: privileged, trasher: FakeTrasher())
            .execute(FixPlan(culprit: culprit, items: [
                ScanItem(id: "ok", title: "a.mov", url: video),
                ScanItem(id: "lnk", title: "4KLINK", url: link),
            ]))
        XCTAssertEqual(report.succeeded.map(\.id), ["ok"])
        XCTAssertEqual(report.failed.map(\.item.id), ["lnk"])
        XCTAssertEqual(privileged.finderTrashed.map(\.lastPathComponent), ["a.mov"], "Finder never sees the link")
        XCTAssertTrue(FileManager.default.fileExists(atPath: precious.path), "the link's target is untouched")
    }

    func testTrashErrorsBecomeFriendlyFailures() async throws {
        struct Failing: Trashing {
            func trash(_ url: URL) throws -> URL? { throw CocoaError(.fileWriteNoPermission) }
        }
        let home = try TempHome()
        let file = try home.makeFile("Library/Caches/com.x.y/z", bytes: 10)
        let culprit = Culprit(id: "c", name: "C", summary: "s", detector: .appCaches, paths: ["~/Library/Caches"])
        let fixer = Fixer(pathGuard: PathGuard(culprits: [culprit], home: home.url), trasher: Failing(),
                          privileged: nil, runner: RecordingRunner(), log: RemovalLog(fileURL: home.path("l.json")), home: home.url)
        let report = await fixer.execute(FixPlan(culprit: culprit, items: [ScanItem(id: "a", title: "a", url: file.deletingLastPathComponent())]))
        XCTAssertEqual(report.failed.first?.reason, "macOS didn't allow this. Try moving it to the Trash in Finder.")
    }

    func testAFullDiskIsExplainedWithAWayOut() {
        let reason = Fixer.friendly(CocoaError(.fileWriteOutOfSpace))
        XCTAssertTrue(reason.hasPrefix("The disk is too full to move anything to the Trash."), reason)
        XCTAssertTrue(reason.contains("Option-Command-Delete"), "says how to make the first bit of room")
    }

    // MARK: AppleScript (runs as admin: escaping must be airtight)

    func testAppleScriptQuotingCannotBreakOut() {
        XCTAssertEqual(AppleScriptSource.quote(#"a"b\c"#), #""a\"b\\c""#)
        let script = AppleScriptSource.administratorShell([["/usr/bin/tmutil", "x\" & do shell script \"rm -rf /"]], prompt: "p")
        // The injected quote is escaped, so it stays inside one string literal.
        XCTAssertTrue(script.contains(#"quoted form of "x\" & do shell script \"rm -rf /""#))
        XCTAssertTrue(script.hasSuffix("with administrator privileges"))
    }

    func testAdminShellQuotesEveryArgument() {
        let script = AppleScriptSource.administratorShell([["/usr/bin/tmutil", "deletelocalsnapshots", "2026-12-01-101010"],
                                                           ["/usr/bin/tmutil", "deletelocalsnapshots", "2026-12-02-101010"]],
                                                          prompt: "Kipple needs your password")
        XCTAssertEqual(script.components(separatedBy: "quoted form of").count - 1, 6)
        XCTAssertTrue(script.contains(#" & " ; " & "#))
    }

    func testFinderScriptQuotesPaths() {
        let script = AppleScriptSource.trashWithFinder(["/Library/a \"b\".mov"])
        XCTAssertTrue(script.contains(#"POSIX file "/Library/a \"b\".mov" as alias"#))
        XCTAssertTrue(script.contains(#"tell application "Finder" to delete itemsToTrash"#))
        XCTAssertTrue(script.hasPrefix("set itemsToTrash") && script.hasSuffix("end timeout"), "a long Finder job isn't cut off at two minutes")
    }
}
