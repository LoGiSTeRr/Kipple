import SwiftUI
import AppKit
import CoreText
import KippleCore

#if DEBUG
/// CI flow tests: the real flows, end to end, on real files in a throwaway folder (~/KippleFlowTest).
/// No UI automation: the same model calls the buttons make. Tidy reads, renames and moves real files and undoes it;
/// a clean moves real files to the Trash through the real Fixer, the jar plays it, and Put Back brings them home.
/// Writes flow.md (one line per check) and screenshots along the way; exits 0 only if every check passed.
@MainActor
enum FlowTests {
    static func runIfRequested() {
        guard let path = ProcessInfo.processInfo.environment["KIPPLE_FLOW_TEST"] else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            Task { @MainActor in await runAndExit(out: URL(fileURLWithPath: path)) }
        }
    }

    private static func runAndExit(out: URL) async {
        let ok = await run(out: out)
        if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        exit(ok ? 0 : 1)
    }

    private static var lines: [String] = []
    private static var failures = 0
    private static let started = Date()

    private static func check(_ ok: Bool, _ what: String) {
        lines.append(ok ? "- ok: \(what)" : "- FAIL: \(what)")
        if !ok { failures += 1 }
        // With the time: if the run is cut off, the log says where it was stuck, and how long.
        ScreenshotRenderer.log("\(Int(Date().timeIntervalSince(started))) s  \(ok ? "ok" : "FAIL"): \(what)")
    }

    /// Wait (up to a limit) for something the app does asynchronously.
    private static func wait(_ seconds: Double, until done: () -> Bool) async -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if done() { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return done()
    }

    private static func snapshot(_ view: some View, _ model: AppModel, size: CGSize, to url: URL) {
        let root = view
            .environment(model)
            .environment(model.tidy)
            .frame(width: size.width, height: size.height, alignment: .top)
        ScreenshotRenderer.snapshot(root, size: size, appearance: NSAppearance(named: .aqua), to: url)
    }

    static func run(out: URL) async -> Bool {
        let fm = FileManager.default
        try? fm.createDirectory(at: out, withIntermediateDirectories: true)
        let root = fm.homeDirectoryForCurrentUser.appendingPathComponent("KippleFlowTest", isDirectory: true)
        try? fm.removeItem(at: root)
        lines = ["# Flow tests", ""]
        let model = AppModel()
        // A new model loads the license in the background; let that finish first, or it could turn the
        // test's Pro back into Free halfway through (and Sort would open the license sheet instead).
        await model.loadLicense()
        try? await Task.sleep(for: .seconds(1))
        await storageFlow(model, root: root, out: out)
        await tidyFlow(model, root: root, out: out)
        await aiFlow(model, root: root, out: out)
        try? fm.removeItem(at: root)
        lines += ["", failures == 0 ? "All flows passed." : "\(failures) check(s) failed."]
        let text = lines.joined(separator: "\n")
        try? text.write(to: out.appendingPathComponent("flow.md"), atomically: true, encoding: .utf8)
        print(text)
        return failures == 0
    }

    // MARK: Storage: clean, the jar, Put Back

    private static func storageFlow(_ model: AppModel, root: URL, out: URL) async {
        lines.append("## Storage: clean to the Trash, the jar, Put Back")
        let fm = FileManager.default
        let caches = root.appendingPathComponent("Caches", isDirectory: true)
        var items: [ScanItem] = []
        for (name, mb) in [("Big App", 6), ("Small App", 2)] {
            let dir = caches.appendingPathComponent(name, isDirectory: true)
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try? Data(repeating: 7, count: mb * 1_000_000).write(to: dir.appendingPathComponent("cache.bin"))
            items.append(ScanItem(id: dir.path, title: name, url: dir, bytes: Int64(mb * 1_000_000)))
        }
        let ids = Set(items.map(\.id))
        let culprit = Culprit(id: "flow-caches", name: "Flow test caches", category: .caches, symbol: "archivebox",
                              risk: .safe, fix: .trash, itemize: .children, paths: [caches.path])
        model.extraCulprits = [culprit]
        let disk = DiskInfo.current() ?? DiskInfo(totalBytes: 500_000_000_000, availableBytes: 100_000_000_000)
        let report = ScanReport(results: [CulpritResult(culprit: culprit, status: .found, items: items)],
                                context: [ContextBucket(id: "apps", name: "Apps", symbol: "app", bytes: 20_000_000_000)],
                                disk: disk, fullDiskAccess: true, duration: 1)
        model.loadPreview(report: report, disk: disk, license: .pro(licensee: "Flow test"), phase: .finished,
                          fullDiskAccess: true, welcome: false)
        let jar = model.jar
        func ours() -> [Int] { jar.stones.indices.filter { !Set(jar.stones[$0].pebble.itemIDs).isDisjoint(with: ids) } }
        check(!ours().isEmpty, "the scan's items are pebbles in the jar")
        check(model.safeCleanBytes == 8_000_000, "Clean up offers the 8 MB of test caches (offers \(model.safeCleanBytes.byteString))")

        // While a scan is running, nothing is cleaned (the scan would measure files that are on their way).
        let plans = model.safeCleanPlans
        model.loadPreview(report: report, disk: disk, license: .pro(licensee: "Flow test"), phase: .scanning,
                          fullDiskAccess: true, welcome: false)
        await model.perform(plans)
        check(items.allSatisfy { fm.fileExists(atPath: $0.id) }, "during a scan, nothing is cleaned")
        model.loadPreview(report: report, disk: disk, license: .pro(licensee: "Flow test"), phase: .finished,
                          fullDiskAccess: true, welcome: false)

        // The real clean: the confirmed plan goes through the Fixer, its path guard, and the Trash.
        jar.filmStart()   // the jar plays changes on a pretend clock, so this is deterministic
        await model.perform(model.safeCleanPlans)
        check(items.allSatisfy { !fm.fileExists(atPath: $0.id) }, "the caches left their folder")
        let entries = await model.removalLog.entries().filter { ids.contains($0.originalPath ?? "") }
        check(entries.count == 2, "both are in the Removal Log (\(entries.count))")
        check(entries.allSatisfy { e in e.trashedPath.map { fm.fileExists(atPath: $0) } ?? false }, "both are in the Trash")
        check(model.lastClean?.paths.count == 2, "the Put Back strip offers both")
        check(model.result(id: culprit.id)?.items.isEmpty ?? false, "the list below no longer shows them")
        check(jar.cleanedBytes == 0, "the jar waits while the result sheet covers it")
        model.sheet = nil
        jar.playQueued()
        jar.filmAdvance(by: 3)
        check(jar.cleanedBytes == 8_000_000, "after the sheet closes, the jar counts 8 MB cleaned (\(jar.cleanedBytes.byteString))")
        check(ours().allSatisfy { jar.dissolved.contains(jar.stones[$0].id) && !jar.isPresent($0) }, "their pebbles crumbled away")
        check(jar.trashBytes >= 8_000_000, "the bin holds them (\(jar.trashBytes.byteString))")
        snapshot(MainView(), model, size: CGSize(width: 980, height: 760), to: out.appendingPathComponent("flow-storage-cleaned.png"))

        // Put Back, from the strip under the jar.
        await model.putBackLastClean()
        check(items.allSatisfy { fm.fileExists(atPath: $0.id) }, "Put Back brought both folders home\(model.cleanNote.map { " (\($0))" } ?? "")")
        check(model.result(id: culprit.id)?.items.count == 2, "the list shows them again")
        jar.playQueued()
        jar.filmAdvance(by: 3)
        check(jar.cleanedBytes == 0, "the jar no longer counts them as cleaned")
        check(ours().allSatisfy { jar.isPresent($0) }, "their pebbles are back in the jar")
        snapshot(MainView(), model, size: CGSize(width: 980, height: 760), to: out.appendingPathComponent("flow-storage-put-back.png"))
        model.extraCulprits = []
    }

    // MARK: Tidy: read, sort, undo

    private static func tidyFlow(_ model: AppModel, root: URL, out: URL) async {
        lines += ["", "## Tidy: read, sort into folders, Undo"]
        let fm = FileManager.default
        let inbox = root.appendingPathComponent("Inbox", isDirectory: true)
        let sorted = root.appendingPathComponent("Sorted", isDirectory: true)
        try? fm.createDirectory(at: inbox, withIntermediateDirectories: true)
        try? fm.createDirectory(at: sorted, withIntermediateDirectories: true)
        let files: [(String, Data)] = [
            ("Screenshot 2026-11-28 at 10.14.03.png", image(.png)),
            ("IMG_4240.jpg", image(.jpeg)),
            ("Figma-124.5.dmg", Data(repeating: 1, count: 200_000)),
            ("tax-pack-2025.zip", Data([0x50, 0x4B, 0x05, 0x06] + [UInt8](repeating: 0, count: 18))),
            ("document (3).pdf", invoicePDF()),
        ]
        let dayAgo = Date().addingTimeInterval(-86_400)
        for (name, data) in files {
            let url = inbox.appendingPathComponent(name)
            try? data.write(to: url)
            try? fm.setAttributes([.modificationDate: dayAgo, .creationDate: dayAgo], ofItemAtPath: url.path)
        }

        let tidy = model.tidy
        let folder = TidyFolder(path: inbox.path)
        if !tidy.folders.contains(folder) { tidy.folders.append(folder) }
        tidy.settings = TidySettings(destination: .custom(path: sorted.path), minimumAge: 0)
        model.sidebarSelection = .tidy(folder.path)
        tidy.read(folder)
        tidy.stopReading(folder)
        check(tidy.phase(folder) == .idle && tidy.stopped.contains(folder.path), "Stop stops the reading, and the folder waits")
        try? await Task.sleep(for: .seconds(1))
        check(tidy.phase(folder) == .idle, "…and it doesn't start again by itself")
        tidy.read(folder)
        check(!tidy.stopped.contains(folder.path), "Read the files starts it again")
        check(await wait(90) { tidy.phase(folder) == .ready }, "Kipple read the folder")
        guard let plan = tidy.plan(folder) else { return }
        check(plan.items.count == files.count, "all \(files.count) files are on the desk (\(plan.items.count))")
        let changes = plan.changes
        check(changes.count >= 3, "it suggests at least 3 changes (\(changes.count))")
        lines += changes.map { "    - \($0.oldName) → \($0.destinationFolder.lastPathComponent)/\($0.newName)" }
        lines += plan.items.filter { !$0.changesSomething }.map { "    - \($0.oldName) stays (\($0.status))" }
        snapshot(AppShell(), model, size: CGSize(width: 1200, height: 860), to: out.appendingPathComponent("flow-tidy-ready.png"))

        check(model.isPro, "Pro is on for the sort")
        tidy.apply(folder)
        let finished = await wait(60) { tidy.phase(folder).isDone || (tidy.phase(folder) == .ready && !tidy.lastFailures.isEmpty) }
        check(finished && tidy.phase(folder).isDone,
              "the sort finished\(tidy.lastFailures.isEmpty ? "" : " (\(tidy.lastFailures.joined(separator: "; ")))")")
        let placed = changes.allSatisfy { c in
            fm.fileExists(atPath: c.destination.path) && (c.destination.path == c.source.path || !fm.fileExists(atPath: c.source.path))
        }
        check(placed, "every file is at its new name and place, none left behind")
        let movedCount = changes.filter(\.isMoved).count
        let landed = tidy.landed[folder.path]?.values.reduce(0, +) ?? 0
        check(landed == movedCount, "the shelf counted every file that moved (\(landed) of \(movedCount))")
        check(changes.allSatisfy { tidy.flown.contains($0.id) }, "every changed file left the desk")
        check(!changes.contains { $0.newName.lowercased().contains("invoice invoice") },
              "names don't repeat the document's heading (no \"Invoice invoice\")")
        snapshot(AppShell(), model, size: CGSize(width: 1200, height: 860), to: out.appendingPathComponent("flow-tidy-done.png"))

        guard let batch = tidy.lastBatch else { check(false, "the sort can be undone"); return }
        tidy.undo(batch)
        check(await wait(30) { changes.allSatisfy { fm.fileExists(atPath: $0.source.path) } }, "Undo put every file back under its old name")
        check(changes.filter(\.isMoved).allSatisfy { !fm.fileExists(atPath: $0.destination.path) }, "nothing was left behind in the sorted folders")
        check(await wait(90) { tidy.phase(folder) == .ready }, "after Undo, Kipple read the folder again")
        await freeSortFlow(model, folder: folder, changes: changes)
        tidy.folders.removeAll { $0 == folder }
    }

    /// Without Pro: the first files are sorted for free, Undo gives them back, and the rest leads to Pro and carries on.
    private static func freeSortFlow(_ model: AppModel, folder: TidyFolder, changes: [TidyItem]) async {
        lines += ["", "## Tidy without Pro: the first files are free, then the rest"]
        let fm = FileManager.default
        let tidy = model.tidy
        let disk = DiskInfo.current() ?? DiskInfo(totalBytes: 500_000_000_000, availableBytes: 100_000_000_000)
        func license(_ state: LicenseState) {
            model.loadPreview(report: nil, disk: disk, license: state, phase: .idle, fullDiskAccess: true, welcome: false)
        }
        func sortedCount() -> Int { changes.filter { fm.fileExists(atPath: $0.destination.path) && !fm.fileExists(atPath: $0.source.path) }.count }
        license(.free)
        model.sheet = nil
        tidy.autoTidyEnabled = true
        tidy.autoTidySwitch = false
        check(!tidy.autoTidyEnabled && model.sheet == nil, "without Pro, Auto-tidy can still be switched off, with no window about Pro")
        tidy.previewFreeSorted(TidyModel.freeSorts - 2)
        check(tidy.nextToSort(folder).count == 2, "with 2 free files left, Sort takes 2 of \(changes.count)")
        tidy.apply(folder)
        check(model.sheet == nil, "…without asking for Pro")
        check(await wait(60) { tidy.phase(folder).isDone }, "the free sort finished")
        check(sortedCount() == 2, "exactly 2 files moved (\(sortedCount()))")
        check(tidy.freeSortsLeft == 0, "no free files are left (\(tidy.freeSortsLeft))")
        check(tidy.waiting(folder).count == changes.count - 2, "the others wait (\(tidy.waiting(folder).count))")

        guard let batch = tidy.lastBatch else { check(false, "the free sort can be undone"); return }
        tidy.undo(batch)
        check(await wait(90) { tidy.phase(folder) == .ready }, "Undo works without Pro, and the folder is read again")
        check(sortedCount() == 0 && tidy.freeSortsLeft == 2, "…and gives the free files back (\(tidy.freeSortsLeft))")

        tidy.apply(folder)
        check(await wait(60) { tidy.phase(folder).isDone }, "sorted again")
        tidy.apply(folder)   // "Sort the other N"
        if case .license = model.sheet {
            check(sortedCount() == 2, "the rest opens Kipple Pro, and nothing moves (\(model.proReason ?? "no reason"))")
        } else {
            check(false, "the rest opens Kipple Pro")
        }
        license(.pro(licensee: "Flow test"))
        model.sheet = nil
        model.licenseSheetClosed()
        check(await wait(60) { tidy.phase(folder).isDone && tidy.waiting(folder).isEmpty }, "with Pro on, the rest is sorted by itself")
        check(sortedCount() == changes.count, "every file is in its place (\(sortedCount()) of \(changes.count))")
        tidy.previewFreeSorted(0)
    }

    // MARK: AI analysis: find, describe, answer (a fake server), clean to the Trash, Put Back

    private static func aiFlow(_ model: AppModel, root: URL, out: URL) async {
        lines += ["", "## AI analysis: find unknown folders, describe them, answers, clean to the Trash, Put Back"]
        let fm = FileManager.default
        // A home of its own inside the throwaway folder: a project with four render bundles, and recordings.
        let home = root.appendingPathComponent("AIHome", isDirectory: true)
        let project = home.appendingPathComponent("Projects/ai-animations", isDirectory: true)
        let bundlesFolder = project.appendingPathComponent("out", isDirectory: true)
        try? fm.createDirectory(at: bundlesFolder, withIntermediateDirectories: true)
        try? Data("{\"name\": \"ai-animations\"}".utf8).write(to: project.appendingPathComponent("package.json"))
        try? Data("export default {};".utf8).write(to: project.appendingPathComponent("remotion.config.ts"))
        var members: [URL] = []
        for n in 1...4 {
            let dir = bundlesFolder.appendingPathComponent("bundle-a\(n)", isDirectory: true)
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try? Data(repeating: UInt8(n), count: 1_500_000).write(to: dir.appendingPathComponent("\(n).bundle.js"))
            try? Data(repeating: 0x20, count: 200_000).write(to: dir.appendingPathComponent("\(n).bundle.js.map"))
            members.append(dir)
        }
        let recordings = home.appendingPathComponent("Recordings", isDirectory: true)
        try? fm.createDirectory(at: recordings, withIntermediateDirectories: true)
        for name in ["Interview with Sam.mp4", "Studio take.mp4", "Holiday evening.mp4"] {
            try? Data(repeating: 9, count: 1_000_000).write(to: recordings.appendingPathComponent(name))
        }
        // Finished videos in ~/Movies/Exports: big, and nothing on Kipple's list.
        let exports = home.appendingPathComponent("Movies/Exports", isDirectory: true)
        try? fm.createDirectory(at: exports, withIntermediateDirectories: true)
        for name in ["Episode final.mov", "Trailer.mov", "Teaser cut.mov"] {
            try? Data(repeating: 5, count: 1_000_000).write(to: exports.appendingPathComponent(name))
        }
        let memberPaths = Set(members.map(norm))
        let recordingsPath = norm(recordings)
        let exportsPath = norm(exports)
        func inRecordings(_ path: String) -> Bool { path == recordingsPath || path.hasPrefix(recordingsPath + "/") }

        // 0. Free: after a scan, "Kipple doesn't recognize these" lists the folders, with sizes, and offers no way
        // to remove them (Kipple doesn't know what they are). Ask AI about these is free once, then leads to Pro.
        let disk = DiskInfo.current() ?? DiskInfo(totalBytes: 500_000_000_000, availableBytes: 100_000_000_000)
        let base = ScanReport(results: [], context: [ContextBucket(id: "apps", name: "Apps", symbol: "app", bytes: 20_000_000_000)],
                              disk: disk, fullDiskAccess: true, duration: 1)
        model.loadPreview(report: base, disk: disk, license: .free, phase: .finished, fullDiskAccess: true, welcome: false)
        await unknownListFlow(model, base: base, home: home, root: root, memberPaths: memberPaths,
                              recordingsPath: recordingsPath, exportsPath: exportsPath, out: out)

        // 1. The finder, on this home, with a tiny threshold (the real one is 1 GB).
        let finder = UnknownSpaceFinder(home: home, catalog: model.catalog, report: nil, fullDiskAccess: true,
                                        minimumBytes: 2_000_000)
        let candidates: [SpaceCandidate]
        do {
            candidates = try await finder.find()
        } catch {
            check(false, "the finder looked through the folders (\(error.localizedDescription))")
            return
        }
        for c in candidates {
            let place = c.url.path.replacingOccurrences(of: root.path, with: "…")
            let group = c.pattern.map { " (\($0), \(c.members.count) members)" } ?? ""
            lines.append("    - \(c.id): \(c.kind.rawValue) \(place)\(group), \(c.bytes.byteString)")
        }
        let bundleCandidate = candidates.first { memberPaths.isSubset(of: Set($0.members.map(norm))) }
        check(bundleCandidate != nil, "the four render bundles were found (\(candidates.count) candidates)")
        check(bundleCandidate?.kind == .group, "…as one group (\(bundleCandidate?.pattern ?? "no pattern"))")
        check(candidates.contains { norm($0.url) == recordingsPath }, "the recordings folder was found")

        // 2. The descriptions: relative to ~, no user name, never contents.
        let digests = candidates.map { DigestBuilder.digest(for: $0) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        let json = (try? encoder.encode(digests)).map { String(decoding: $0, as: UTF8.self) } ?? ""
        let realHome = fm.homeDirectoryForCurrentUser.path
        check(!json.isEmpty && !json.contains(realHome), "no description holds the home folder's path")
        let user = NSUserName()
        check(user.count < 3 || !json.localizedCaseInsensitiveContains(user), "no description holds the user's name")
        check(digests.allSatisfy { $0.path.hasPrefix("~") }, "every folder is described from ~")
        check(json.contains("package.json"), "the bundles' description names the project's package.json")

        // 3. The answers, from a fake server that answers what it was asked.
        let fake = FakeAIAnalyzer()
        model.aiAnalyzer = fake
        let answer: AIAnalysisOutcome
        do {
            answer = try await model.aiAnalyzer.analyze(key: "flow-test", machine: MachineID.hashed, level: .quick, digests: digests)
        } catch {
            check(false, "the fake server answered (\(error.localizedDescription))")
            return
        }
        let received = await fake.received
        check(received.count == digests.count, "the server got every description (\(received.count))")
        check(answer.verdicts.count == digests.count, "…and answered each one")
        let quickCost = AILevelInfo.defaults.first(where: { $0.id == .quick })?.estimate ?? 1
        check(answer.charged == quickCost && answer.credits?.remaining == 300 - quickCost,
              "a Quick analysis cost what Quick costs (\(answer.charged))")

        // 4. The safety rules.
        let findings = AIFindings.build(candidates: candidates, verdicts: answer.verdicts)
        let review = findings.results.first { $0.culprit.id == AIFindings.reviewCulpritID }
        let keep = findings.results.first { $0.culprit.id == AIFindings.keepCulpritID }
        let reviewPaths = Set(review?.items.compactMap { $0.url.map(norm) } ?? [])
        check(memberPaths.isSubset(of: reviewPaths), "the render bundles can be removed (\(reviewPaths.count) in Found by AI analysis)")
        check(!reviewPaths.contains(where: inRecordings), "the recordings are not removable")
        check(keep?.items.contains { $0.url.map(norm).map(inRecordings) ?? false } ?? false, "the recordings are explained, under keep")
        check(findings.results.allSatisfy { $0.items.allSatisfy { !$0.isSuggested } }, "nothing is ticked for the user")
        check(review?.items.allSatisfy { !($0.explanation ?? "").isEmpty } ?? false, "every removable folder says what it is")
        check(!findings.culprits.flatMap(\.paths).contains { $0.contains("Recordings") }, "the path guard's list leaves the recordings out")

        // 5. Into the app: the list, the jar, and the path guard; never Clean up or emergency mode.
        model.loadPreview(report: base, disk: disk, license: .pro(licensee: "Flow test"), phase: .finished,
                          fullDiskAccess: true, welcome: false)
        let record = AIAnalysisRecord(analyzedAt: findings.analyzedAt, candidates: candidates, verdicts: answer.verdicts)
        model.applyAIFindings(findings, record: record)
        guard let shown = model.result(id: AIFindings.reviewCulpritID) else {
            check(false, "Found by AI analysis is in the list")
            return
        }
        check(true, "Found by AI analysis is in the list (\(shown.items.count) folders, \(shown.totalBytes.byteString))")
        check(model.aiResults.count == findings.results.count, "the list holds \(model.aiResults.count) group(s) of AI answers")
        // With or without a search since: every answer has its place in the one list.
        let answeredPaths = model.aiResults.flatMap(\.items).compactMap(\.url).map(norm)
        let onRows = model.unknownRows.flatMap(\.members).map(norm)
        check(!answeredPaths.isEmpty && answeredPaths.allSatisfy { path in onRows.filter { $0 == path }.count == 1 },
              "every folder AI answered for is on one row, once (\(model.unknownRows.count) rows)")
        check(model.unknownRows.allSatisfy { $0.aiCulpritID != nil && $0.ai?.verdict != nil }, "…with what AI called it")
        check(!model.safeCleanPlans.contains { AppModel.isAI($0.culprit) } && !model.emergencyPlans.contains { AppModel.isAI($0.culprit) },
              "AI findings are never part of Clean up or emergency mode")
        check(model.aiInfo(for: shown.items[0])?.verdict != nil, "the detail sheet knows what the AI said about each folder")
        let jar = model.jar
        check(jar.stones.contains { $0.pebble.culpritID == AIFindings.reviewCulpritID }, "the jar shows them as pebbles")
        snapshot(MainView(), model, size: CGSize(width: 980, height: 1400), to: out.appendingPathComponent("flow-ai-found.png"))
        snapshot(CulpritDetailView(result: shown), model, size: CGSize(width: 660, height: 680),
                 to: out.appendingPathComponent("flow-ai-detail.png"))

        // 6. The bundles to the Trash, through the real Fixer and its path guard.
        let chosen = shown.items.filter { item in item.url.map { memberPaths.contains(norm($0)) } ?? false }
        check(chosen.count == 4, "the four bundles are picked by hand (\(chosen.count))")
        check(chosen.allSatisfy { ($0.caution ?? "").contains("changed in the last two days") },
              "each says it changed in the last two days")
        snapshot(FixConfirmationView(plans: [FixPlan(culprit: shown.culprit, items: chosen)]), model,
                 size: CGSize(width: 580, height: 620), to: out.appendingPathComponent("flow-ai-confirm.png"))
        // Something of the user's turned up in one of them after the list was made: it stays, and says why.
        let secret = members[3].appendingPathComponent("id_ed25519")
        try? Data("not a real key".utf8).write(to: secret)
        let changed = chosen.filter { $0.url.map(norm) == norm(members[3]) }
        await model.perform([FixPlan(culprit: shown.culprit, items: changed)])
        var stayed = false
        if case .result(let summary) = model.sheet {
            stayed = summary.succeededCount == 0 && (summary.failures.first?.reason.contains("id_ed25519") ?? false)
        }
        check(changed.count == 1 && stayed && fm.fileExists(atPath: members[3].path),
              "a bundle with a key in it stays, whatever the AI said")
        model.sheet = nil
        try? fm.removeItem(at: secret)
        jar.filmStart()
        await model.perform([FixPlan(culprit: shown.culprit, items: chosen)])
        var why = ""
        if case .result(let summary) = model.sheet, !summary.failures.isEmpty {
            why = " (" + summary.failures.map(\.reason).joined(separator: "; ") + ")"
        }
        check(members.allSatisfy { !fm.fileExists(atPath: $0.path) }, "the bundles left the project\(why)")
        check(fm.fileExists(atPath: recordings.path), "the recordings stayed where they were")
        let entries = await model.removalLog.entries().filter { memberPaths.contains($0.originalPath ?? "") }
        check(entries.count == 4, "all four are in the Removal Log (\(entries.count))")
        check(entries.allSatisfy { e in e.trashedPath.map { fm.fileExists(atPath: $0) } ?? false }, "all four are in the Trash")
        let chosenIDs = Set(chosen.map(\.id))
        check(!(model.result(id: AIFindings.reviewCulpritID)?.items.contains { chosenIDs.contains($0.id) } ?? true),
              "the list no longer shows them")
        model.sheet = nil
        jar.playQueued()
        jar.filmAdvance(by: 3)

        // 7. Put Back, from the strip under the jar.
        await model.putBackLastClean()
        check(members.allSatisfy { fm.fileExists(atPath: $0.path) }, "Put Back brought all four home\(model.cleanNote.map { " (\($0))" } ?? "")")
        let back = model.result(id: AIFindings.reviewCulpritID)?.items.filter { chosenIDs.contains($0.id) }.count ?? 0
        check(back == 4, "the list shows them again (\(back))")
        jar.playQueued()
        jar.filmAdvance(by: 3)
        snapshot(MainView(), model, size: CGSize(width: 980, height: 1400), to: out.appendingPathComponent("flow-ai-put-back.png"))

        // 8. Saved answers come back after a rescan, but not once they're older than 30 days (folders change).
        let storeURL = root.appendingPathComponent("ai-analysis-test.json")
        model.aiStore = AIAnalysisStore(url: storeURL)
        let fresh = AIAnalysisRecord(analyzedAt: Date(), candidates: candidates, verdicts: answer.verdicts)
        model.aiStore.save(fresh)
        func afterNewScan() async -> [CulpritResult] {
            model.loadPreview(report: base, disk: disk, license: .pro(licensee: "Flow test"), phase: .finished,
                              fullDiskAccess: true, welcome: false)
            model.bringBackAIFindings()
            await model.waitForAIFindings()
            return model.aiResults
        }
        let restored = await afterNewScan()
        check(restored.contains { $0.culprit.id == AIFindings.reviewCulpritID } && !model.aiIsRestoring,
              "a saved analysis comes back into a new scan's results")
        let old = AIAnalysisRecord(analyzedAt: Date().addingTimeInterval(-31 * 86_400), candidates: candidates,
                                   verdicts: answer.verdicts)
        check(model.aiStore.save(old), "an analysis from 31 days ago is saved")
        let expired = await afterNewScan()
        check(expired.isEmpty, "one older than 30 days doesn't come back")
        check(model.unknownRows.allSatisfy { $0.ai == nil }, "…on no row either")
        check(!fm.fileExists(atPath: storeURL.path), "…and its saved file is gone")
        model.aiStore = AIAnalysisStore()

        await askAIFlow(model, base: base, disk: disk, home: home, root: root, out: out)
        await aiWithScanFlow(model, base: base, disk: disk, home: home, root: root)
    }

    // MARK: Kipple doesn't recognize these (free), and Ask AI about these

    /// Can a row of "Kipple doesn't recognize these" remove anything? No action may (listed without a default, so a
    /// new action has to be decided here).
    private static func removes(_ action: UnknownFolderAction) -> Bool {
        switch action {
        case .whatAISaid, .showInFinder: false
        }
    }

    private static func unknownListFlow(_ model: AppModel, base: ScanReport, home: URL, root: URL, memberPaths: Set<String>,
                                        recordingsPath: String, exportsPath: String, out: URL) async {
        lines.append("    Kipple doesn't recognize these (free):")
        model.findUnknownFolders(for: base, home: home, minimumBytes: 2_000_000)
        check(model.unknownPhase == .looking, "after the scan, Kipple looks for folders it doesn't recognize, in the background")
        await model.waitForUnknownFolders()
        check(model.unknownPhase == .done, "the search finished (\(model.unknownPhase))")
        let rows = model.unknownRows
        for row in rows {
            let place = row.candidate.url.path.replacingOccurrences(of: root.path, with: "…")
            let group = row.candidate.pattern.map { " (\($0), \(row.members.count) members)" } ?? ""
            lines.append("    - \(row.id): \(place)\(group), \(row.bytes.byteString)")
        }
        let bundles = rows.first { Set($0.members.map(norm)) == memberPaths }
        check(bundles?.isGroup == true && (bundles?.bytes ?? 0) >= 6_000_000,
              "it lists the four render bundles as one group with their size (\(bundles?.bytes.byteString ?? "missing"))")
        let recordings = rows.first { norm($0.candidate.url) == recordingsPath }
        check((recordings?.bytes ?? 0) >= 3_000_000, "…the recordings folder (\(recordings?.bytes.byteString ?? "missing"))")
        let exports = rows.first { norm($0.candidate.url) == exportsPath }
        check((exports?.bytes ?? 0) >= 3_000_000, "…and ~/Movies/Exports (\(exports?.bytes.byteString ?? "missing"))")
        check(rows.allSatisfy { $0.ai == nil && $0.aiCulpritID == nil }, "no row claims to know what its folder is")
        check(!rows.isEmpty && rows.allSatisfy { UnknownFolderRowView.actions(for: $0).allSatisfy { !removes($0) } },
              "no row offers to remove anything (Show in Finder only)")
        check(!model.safeCleanPlans.contains { plan in plan.items.contains { item in
            item.url.map { url in rows.contains { $0.members.map(norm).contains(norm(url)) } } ?? false } },
              "Clean up never includes them")
        check(model.privateMessage.contains("listed below") || base.fullDiskAccess == false,
              "the private stone's message points at the list")
        snapshot(MainView(), model, size: CGSize(width: 980, height: 1500), to: out.appendingPathComponent("flow-unknown-free.png"))

        await freeAnalysisFlow(model, base: base, root: root, out: out)
    }

    /// Free presses Ask AI about these: what's sent, a yes, the real answers, and once they're closed, the buy window
    /// with the number AI found. The second time: Pro.
    private static func freeAnalysisFlow(_ model: AppModel, base: ScanReport, root: URL, out: URL) async {
        lines.append("    One free analysis without Pro:")
        let disk = model.disk ?? DiskInfo(totalBytes: 500_000_000_000, availableBytes: 100_000_000_000)
        let listed = model.unknownRows.count
        let fake = FakeAIAnalyzer()
        model.aiAnalyzer = fake
        model.aiStore = AIAnalysisStore(url: root.appendingPathComponent("ai-analysis-free.json"))
        check(model.aiFreeAvailable, "the free analysis is there")
        model.runAIAnalysis(level: .deep)
        let before = await fake.calls
        if case .aiConsent(let analyze) = model.sheet {
            check(analyze && before == 0, "the button first shows what gets sent, and sends nothing")
        } else {
            check(false, "the button first shows what gets sent")
        }
        snapshot(AIConsentView(analyzeAfter: true), model, size: CGSize(width: 620, height: 700),
                 to: out.appendingPathComponent("flow-ai-free-consent.png"))
        model.acceptAIConsent(analyze: true)
        func failed() -> Bool {
            if case .failed = model.aiPhase { return true }
            return false
        }
        func buying() -> Bool {
            if case .license = model.sheet { return true }
            return false
        }
        func confirming() -> Bool {
            if case .confirm = model.sheet { return true }
            return false
        }
        let answered = await wait(90) { model.aiPhase == .done || failed() }
        check(answered && model.aiPhase == .done, "the free analysis finished (\(model.aiPhase))")
        let sent = await fake.received.count
        let free = await fake.freeCalls
        let paid = await fake.calls
        check(sent == listed && free == 1 && paid == 0, "it asked about the \(listed) folders, once, without a license key")
        check(model.aiFreeUsed && !model.aiFreeAvailable && !model.aiEnabled, "it's used now, and AI analysis isn't switched on for good")
        check(model.aiLastRun?.line == "Your free analysis", "the answers say it was the free one (\(model.aiLastRun?.line ?? "no line"))")
        if case .detail(let id) = model.sheet {
            check(id == AIFindings.reviewCulpritID, "the real answers open")
        } else {
            check(false, "the real answers open")
        }
        let found = model.result(id: AIFindings.reviewCulpritID)?.totalBytes ?? 0
        model.sheet = nil   // Close
        check(await wait(5) { buying() }, "closing them opens the buy window")
        check(found > 0 && model.proPitch == .ai(found), "…with what AI found on this Mac (\(found.byteString))")
        snapshot(LicenseView(), model, size: CGSize(width: 640, height: 720), to: out.appendingPathComponent("flow-ai-free-buy.png"))
        model.sheet = nil   // Not now
        model.licenseSheetClosed()
        try? await Task.sleep(for: .seconds(1))
        model.sheet = .detail(AIFindings.reviewCulpritID)
        model.sheet = nil
        try? await Task.sleep(for: .seconds(1))
        check(model.sheet == nil && model.proPitch == nil, "it opens by itself only once")

        // Moving what AI found to the Trash: Pro, said with what was picked, and it carries on.
        if let review = model.result(id: AIFindings.reviewCulpritID), let first = review.items.first {
            model.requestFix(review, items: [first])
            check(model.proReason?.hasPrefix("Moving \(first.bytes.byteString)") == true && model.proPitch == .ai(found),
                  "Move to Trash leads to Pro (\(model.proReason ?? "no reason"))")
            model.loadPreview(report: model.report, disk: disk, license: .pro(licensee: "Flow test"), phase: .finished,
                              fullDiskAccess: true, welcome: false)
            model.sheet = nil
            model.licenseSheetClosed()
            check(await wait(5) { confirming() }, "with Pro on, the confirmation opens by itself")
            model.sheet = nil
        }

        // The second time: Pro, saying why. Nothing is sent.
        model.loadPreview(report: model.report, disk: disk, license: .free, phase: .finished, fullDiskAccess: true, welcome: false)
        model.runAIAnalysis()
        let after = await fake.freeCalls
        if case .license = model.sheet {
            check(model.proReason == AppModel.aiProReason && after == 1, "the second analysis opens Kipple Pro, saying why")
        } else {
            check(false, "the second analysis opens Kipple Pro")
        }
        model.sheet = nil
        model.licenseSheetClosed()

        // A Mac the server remembers (Kipple was installed again): the server's word counts, and leads to Pro too.
        model.previewAI(enabled: false, credits: nil, freeAgreed: true)
        model.loadPreview(report: base, disk: disk, license: .free, phase: .finished, fullDiskAccess: true, welcome: false)
        check(model.aiFreeAvailable, "installed again, Kipple thinks the free one is there")
        model.runAIAnalysis()
        check(await wait(90) { buying() || failed() }, "…the server says no, and Kipple Pro opens")
        check(buying() && model.aiFreeUsed && model.aiPhase == .idle, "…and it's remembered")
        model.sheet = nil
        model.licenseSheetClosed()
        model.previewAI(enabled: false, credits: nil)
        model.aiStore = AIAnalysisStore()
    }

    /// Pro presses "Ask AI about these": the folders on screen go to the (fake) server, and the answers come back
    /// onto the same rows.
    private static func askAIFlow(_ model: AppModel, base: ScanReport, disk: DiskInfo, home: URL, root: URL, out: URL) async {
        lines += ["", "## Ask AI about these: the list's folders to the fake server, the answers back on the rows"]
        model.loadPreview(report: base, disk: disk, license: .pro(licensee: "Flow test"), phase: .finished,
                          fullDiskAccess: true, welcome: false)
        model.findUnknownFolders(for: base, home: home, minimumBytes: 2_000_000)
        await model.waitForUnknownFolders()
        let listed = model.unknownRows.count
        check(listed > 0 && model.unknownRows.allSatisfy { $0.ai == nil }, "before asking, \(listed) folders and no answers")

        let fake = FakeAIAnalyzer()
        model.aiAnalyzer = fake
        model.aiStore = AIAnalysisStore(url: root.appendingPathComponent("ai-analysis-ask.json"))
        model.aiKeyOverride = "flow-test"
        model.aiEnabled = true   // a preview model: not saved
        model.aiLevel = .quick
        model.runAIAnalysis()
        let finished = await wait(90) { aiSettled(model) }
        var why = ""
        if case .failed(let message) = model.aiPhase { why = " (\(message))" }
        check(finished && model.aiPhase == .done, "the analysis finished\(why)")
        let sent = await fake.received
        check(sent.count == listed, "AI was asked about exactly the folders the list shows (\(sent.count) of \(listed))")
        let asked = await fake.levels
        check(asked == [.quick], "the level picked under the button (Quick) went along (\(asked.map { $0.rawValue }))")
        let quickCost = AILevelInfo.defaults.first(where: { $0.id == .quick })?.estimate ?? 1
        check(model.aiCredits?.remaining == 300 - quickCost && model.aiLastRun?.charged == quickCost
              && model.aiLastRun?.ownKey == false,
              "the balance and the list's line show what it cost (\(model.aiLastRun?.line ?? "no line"))")
        check(model.result(id: AIFindings.reviewCulpritID) != nil, "the answers are in the list")
        check(model.unknownRows.count == listed, "…on the same rows, none twice (\(model.unknownRows.count) of \(listed))")
        let bundles = model.unknownRows.first(where: \.isGroup)
        check(bundles?.ai?.verdict?.title == "Remotion render bundles", "the bundles' row now says what AI called them")
        check(bundles?.aiCulpritID == AIFindings.reviewCulpritID, "…and leads to Found by AI analysis, where you choose")
        check(model.unknownRows.allSatisfy { UnknownFolderRowView.actions(for: $0).allSatisfy { !removes($0) } },
              "the rows still offer no way to remove anything themselves")
        if case .detail(let id) = model.sheet {
            check(id == AIFindings.reviewCulpritID, "the results open on what may be removable")
        }
        model.sheet = nil
        snapshot(MainView(), model, size: CGSize(width: 980, height: 2000), to: out.appendingPathComponent("flow-unknown-ai.png"))

        await leaveOutFlow(model, listed: listed)
        await creditsFlow(model, base: base, disk: disk, out: out)

        model.aiKeyOverride = nil
        model.aiStore = AIAnalysisStore()
        model.aiEnabled = false
    }

    /// AI as part of the scan: nothing goes out before the yes. After it, the answers come with the scan and no window
    /// opens by itself. With Pro, later scans ask only about what's new.
    private static func aiWithScanFlow(_ model: AppModel, base: ScanReport, disk: DiskInfo, home: URL, root: URL) async {
        lines += ["", "## AI as part of the scan: a yes first, then the answers come by themselves"]
        let fm = FileManager.default
        let minimum: Int64 = 2_000_000
        let fake = FakeAIAnalyzer()
        model.aiAnalyzer = fake
        model.aiStore = AIAnalysisStore(url: root.appendingPathComponent("ai-analysis-scan.json"))
        model.sheet = nil
        func looking(_ license: LicenseState) {
            model.loadPreview(report: nil, disk: disk, license: license, phase: .scanning, fullDiskAccess: true, welcome: false)
        }
        /// The moment a scan ends.
        func scanEnds(_ license: LicenseState) async {
            model.aiNote = nil   // like `startScan`
            model.loadPreview(report: base, disk: disk, license: license, phase: .finished, fullDiskAccess: true, welcome: false)
            model.lookFurther(after: base, home: home, minimumBytes: minimum)
            await model.waitForUnknownFolders()
            await model.waitForAIFollowUp()
            _ = await wait(90) { aiSettled(model) }
            await model.waitForAIFindings()
        }
        func answered() -> Int { model.unknownRows.filter { $0.ai?.verdict != nil }.count }
        func buying() -> Bool {
            if case .license = model.sheet { return true }
            return false
        }

        // Free, and no answer yet: Kipple asks, and a scan sends nothing.
        looking(.free)
        model.previewAI(enabled: false, credits: nil, asks: true)
        check(model.asksAboutAI && !model.aiComesAfterScan, "while Kipple looks, it asks whether AI may look too")
        await scanEnds(.free)
        var freeCalls = await fake.freeCalls
        check(freeCalls == 0 && answered() == 0 && !model.unknownRows.isEmpty, "without a yes, the scan sends nothing")

        // The yes while Kipple is still looking: nothing goes out before the scan is done, then the answers come.
        looking(.free)
        model.previewAI(enabled: false, credits: nil, asks: true)
        model.useAIWithScan()
        freeCalls = await fake.freeCalls
        check(freeCalls == 0 && !model.aiIsRunning && model.aiComesAfterScan && !model.asksAboutAI,
              "a yes during the scan waits for the scan, and the question is gone")
        check(model.privacyLine == "Your files stay on your Mac.", "…and Kipple no longer says that nothing leaves the Mac")
        await scanEnds(.free)
        freeCalls = await fake.freeCalls
        check(freeCalls == 1 && model.aiPhase == .done && model.aiFreeUsed, "the answers come with the scan, and it was the free one (\(model.aiPhase))")
        check(model.sheet == nil && model.aiNoteOpens == AIFindings.reviewCulpritID && model.aiNote?.hasPrefix("AI explained") == true,
              "no window opens by itself: one line says what AI found (\(model.aiNote ?? "no line"))")
        let explained = answered()
        check(explained == model.unknownRows.count, "every folder on the list has its answer (\(explained) of \(model.unknownRows.count))")
        model.openAIAnswers()
        if case .detail(let id) = model.sheet {
            check(id == AIFindings.reviewCulpritID && model.aiNote == nil, "its button opens the answers")
        } else {
            check(false, "its button opens the answers")
        }
        model.sheet = nil   // Close
        check(await wait(5) { buying() }, "closing them opens the buy window, like after the button")
        model.sheet = nil
        model.licenseSheetClosed()
        await scanEnds(.free)
        freeCalls = await fake.freeCalls
        check(freeCalls == 1 && answered() == explained, "the next scan sends nothing, and the answers are still there")

        // Pro: asked once more, because more is sent and it uses credits. Everything here is explained already.
        let pro = LicenseState.pro(licensee: "Flow test")
        model.aiKeyOverride = "flow-test"
        model.loadPreview(report: base, disk: disk, license: pro, phase: .finished, fullDiskAccess: true, welcome: false)
        model.previewAI(enabled: true, credits: AISamples.credits(spent: 0), freeUsed: true, withScan: false)
        await scanEnds(pro)
        var calls = await fake.calls
        check(calls == 0 && !model.aiComesAfterScan, "Pro with AI analysis on, but no yes to every scan: nothing is sent")
        model.useAIWithScan()
        _ = await wait(90) { aiSettled(model) }
        calls = await fake.calls
        check(calls == 0 && model.aiNote?.hasPrefix(AppModel.aiNothingToAnalyze) == true,
              "the yes doesn't pay for folders AI has explained before (\(model.aiNote ?? "no line"))")

        // Something new since: only that is asked about.
        func record(_ name: String) {
            let folder = home.appendingPathComponent(name, isDirectory: true)
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try? Data(repeating: 7, count: 4_000_000).write(to: folder.appendingPathComponent("Take one.mp4"))
        }
        record("New Recordings")
        await scanEnds(pro)
        calls = await fake.calls
        let sent = await fake.received
        let levels = await fake.levels
        let onlyNew = sent.count == 1 && sent.first?.path.contains("New Recordings") == true
        let onQuick = levels == [AILevel.quick]
        check(calls == 1 && onlyNew && onQuick,
              "a later scan asks only about the new folder, on Quick (\(sent.map(\.path)))")
        check(model.sheet == nil && model.aiNote?.hasPrefix("AI explained 1 new folder") == true, "…and says so in a line (\(model.aiNote ?? "no line"))")
        check(answered() == explained + 1, "…the earlier answers are all still there (\(answered()) of \(explained + 1))")
        await scanEnds(pro)
        calls = await fake.calls
        check(calls == 1 && model.aiNote == nil && answered() == explained + 1, "nothing new: nothing sent, nothing said")

        // No internet after a later scan: no fuss, and the next scan asks.
        record("Even More Recordings")
        model.aiAnalyzer = OfflineAIAnalyzer()
        await scanEnds(pro)
        check(model.aiPhase == .idle && model.aiNote == nil && model.sheet == nil, "without internet a later scan stays quiet")
        model.aiAnalyzer = fake
        await scanEnds(pro)
        calls = await fake.calls
        check(calls == 2 && answered() == explained + 2, "…and the next one asks")

        for name in ["New Recordings", "Even More Recordings"] { try? fm.removeItem(at: home.appendingPathComponent(name)) }
        model.aiKeyOverride = nil
        model.aiStore = AIAnalysisStore()
        model.sheet = nil
        model.previewAI(enabled: false, credits: nil)
    }

    /// A folder left out with its row's menu: the next analysis doesn't hear about it, not even its name.
    private static func leaveOutFlow(_ model: AppModel, listed: Int) async {
        guard let row = model.unknownRows.first(where: { !$0.isGroup && $0.canAskAI }) else {
            check(false, "there's a folder to leave out")
            return
        }
        let name = row.candidate.url.lastPathComponent
        model.leaveOutOfAI(row)
        let after = model.unknownRows.first { $0.id == row.id }
        check(after?.isLeftOut == true && after?.canAskAI == false && model.unknownRows.count == listed,
              "a folder left out stays in the list, marked (\(name))")
        let fake = FakeAIAnalyzer()
        model.aiAnalyzer = fake
        model.runAIAnalysis(level: .quick)
        _ = await wait(90) { aiSettled(model) }
        let sent = await fake.received
        let json = (try? JSONEncoder().encode(sent)).map { String(decoding: $0, as: UTF8.self) } ?? name
        check(model.aiPhase == .done && sent.count == listed - 1, "the next analysis asks about one less (\(sent.count) of \(listed))")
        check(!json.contains(name), "…and never mentions its name")
        model.sheet = nil

        // All of them left out: nothing to ask, nothing sent, nothing charged.
        for row in model.unknownRows { model.leaveOutOfAI(row) }
        let silent = FakeAIAnalyzer()
        model.aiAnalyzer = silent
        model.runAIAnalysis(level: .quick)
        _ = await wait(90) { aiSettled(model) }
        let calls = await silent.calls
        check(calls == 0 && model.aiNote?.hasPrefix(AppModel.aiOnlyPrivateOrLeftOut) == true,
              "with all of them left out, nothing is sent (\(model.aiNote ?? "no note"))")
        model.aiNote = nil
        model.sheet = nil

        model.includeAllInAI()
        check(model.aiLeftOut.isEmpty && model.unknownRows.allSatisfy { !$0.isLeftOut }, "Include Again in Settings brings them back")
    }

    /// AI analysis has stopped: done, failed, or back to idle.
    private static func aiSettled(_ model: AppModel) -> Bool {
        switch model.aiPhase {
        case .done, .failed, .idle: true
        case .finding, .asking: false
        }
    }

    // MARK: AI credits: levels, out of credits, your own key, redeeming, the redeem link

    /// Runs on from askAIFlow: Pro, AI analysis on, the list's folders found (so each run asks about exactly those).
    private static func creditsFlow(_ model: AppModel, base: ScanReport, disk: DiskInfo, out: URL) async {
        lines += ["", "## AI credits: the level, out of credits, your own key, redeeming a code"]
        func why() -> String {
            if case .failed(let message) = model.aiPhase { return " (\(message))" }
            return ""
        }

        // 1. Deep, when picked, is what the server is asked for, and costs what Deep costs.
        model.sheet = nil
        let deep = FakeAIAnalyzer()
        model.aiAnalyzer = deep
        model.runAIAnalysis(level: .deep)
        _ = await wait(90) { aiSettled(model) }
        let deepLevels = await deep.levels
        check(model.aiPhase == .done && deepLevels == [.deep], "Deep goes to the server as Deep\(why())")
        check(model.aiLastRun?.charged == AILevelInfo.defaults.first(where: { $0.id == .deep })?.estimate,
              "…and the line says what Deep cost (\(model.aiLastRun?.line ?? "no line"))")
        model.sheet = nil

        // 2. Not enough left for Deep: the server says so, the credits sheet opens, nothing is charged.
        let broke = FakeAIAnalyzer(remaining: 2)
        model.aiAnalyzer = broke
        model.previewCredits(AISamples.credits(spent: 298))
        let answeredAt = model.aiAnalyzedAt
        model.runAIAnalysis(level: .deep)
        _ = await wait(90) { aiSettled(model) }
        if case .aiCredits(.outOfCredits(let level)) = model.sheet {
            check(level == .deep, "without enough credits, the credits sheet opens (for \(level.rawValue))")
        } else {
            check(false, "without enough credits, the credits sheet opens\(why())")
        }
        let brokeCharged = await broke.charged
        check(brokeCharged == 0 && model.aiCredits?.remaining == 2, "…nothing was charged (\(model.aiCredits?.remaining ?? -1) left)")
        check(model.aiAnalyzedAt == answeredAt && model.aiPhase == .idle, "…and the answers on screen stayed as they were")
        snapshot(AICreditsView(reason: .outOfCredits(.deep)), model, size: CGSize(width: 620, height: 760),
                 to: out.appendingPathComponent("flow-ai-no-credits.png"))
        model.sheet = nil

        // 3. None left at all: the button opens the sheet without asking the server.
        model.previewCredits(AISamples.credits(spent: 300))
        let callsBefore = await broke.calls
        model.runAIAnalysis()
        let callsAfter = await broke.calls
        var opened = false
        if case .aiCredits(.outOfCredits) = model.sheet { opened = true }
        check(opened && callsAfter == callsBefore && model.aiPhase == .idle,
              "with no credits left, the button opens the credits sheet and asks nothing")
        model.sheet = nil

        // 4. Your own key: the folders go to the own-key analyzer (Anthropic directly), never to the credits server,
        // and the balance doesn't move.
        let own = FakeAIAnalyzer(ownKey: true)
        model.makeOwnKeyAnalyzer = { _ in own }
        model.aiOwnKeyOverride = "sk-ant-flow-test"
        model.aiUseOwnKey = true
        let balance = model.aiCredits
        let creditCalls = await broke.calls
        check(model.aiOwnKeyActive && model.aiCaption == "Own API key", "with a key saved and switched on, the caption says Own API key")
        model.runAIAnalysis(level: .deep)
        _ = await wait(90) { aiSettled(model) }
        let ownCalls = await own.calls
        let creditCallsAfter = await broke.calls
        check(model.aiPhase == .done && ownCalls == 1, "with your own key, the analysis went to the own-key analyzer\(why())")
        check(creditCallsAfter == creditCalls, "…nothing went to the credits server")
        check(model.aiCredits == balance, "…the credit balance didn't change (\(model.aiCredits?.remaining ?? -1) left)")
        check(model.aiLastRun?.line == "Used your own key", "…and the list says it used your own key")
        model.sheet = nil
        model.aiUseOwnKey = false
        model.aiOwnKeyOverride = nil
        model.makeOwnKeyAnalyzer = { OwnKeyAnalyzer(apiKey: $0) }

        // 5. Redeeming a credits code adds the pack to the balance; an unknown code is refused in plain words.
        let shop = FakeAIAnalyzer(remaining: 0, packs: ["FLOW-PACK-300": 300])
        model.aiAnalyzer = shop
        model.previewCredits(AISamples.credits(spent: 300))
        do {
            let added = try await model.redeemCredits(code: "  FLOW-PACK-300 ")
            check(added == 300 && model.aiCredits?.remaining == 300 && model.aiCredits?.purchased == 300,
                  "a credits code adds its 300 credits (\(model.aiCreditsLine ?? "no balance"))")
        } catch {
            check(false, "a credits code adds its credits (\(error.localizedDescription))")
        }
        do {
            _ = try await model.redeemCredits(code: "NOT-A-CODE")
            check(false, "an unknown code is refused")
        } catch {
            check(error.localizedDescription == AppModel.redeemMessage(.unknownCode), "an unknown code is refused, in plain words")
        }

        // 6. kipple://redeem?code=… opens the credits sheet with the code filled in; without Pro, Kipple Pro first.
        model.sheet = nil
        model.handle(url: URL(string: "kipple://redeem?code=FLOW-LINK-1")!)
        if case .aiCredits(.redeem(let code)) = model.sheet {
            check(code == "FLOW-LINK-1", "a kipple://redeem link opens the credits sheet with its code (\(code ?? "none"))")
        } else {
            check(false, "a kipple://redeem link opens the credits sheet")
        }
        // Over the "out of credits" window, the link must open a fresh one: the same id would keep the old one, without the code.
        model.sheet = .aiCredits(.outOfCredits(.quick))
        let outOfCredits = model.sheet?.id
        model.handle(url: URL(string: "kipple://redeem?code=FLOW-LINK-3")!)
        check(outOfCredits != nil && model.sheet?.id != outOfCredits, "…also over the out-of-credits window")
        model.sheet = nil
        model.loadPreview(report: base, disk: disk, license: .free, phase: .finished, fullDiskAccess: true, welcome: false)
        model.handle(url: URL(string: "kipple://redeem?code=FLOW-LINK-2")!)
        if case .license = model.sheet {
            check(model.proReason == AppModel.aiRedeemProReason, "without Pro, the link opens Kipple Pro first, saying why")
        } else {
            check(false, "without Pro, the link opens Kipple Pro first")
        }
        model.sheet = nil
        model.licenseSheetClosed()
        model.loadPreview(report: base, disk: disk, license: .pro(licensee: "Flow test"), phase: .finished,
                          fullDiskAccess: true, welcome: false)
    }

    /// The same path, written the same way, for comparing (no trailing slash, no "/./").
    private static func norm(_ url: URL) -> String { AppModel.normalizedPath(url) }

    // MARK: Sample files

    private static func image(_ type: NSBitmapImageRep.FileType) -> Data {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 64, pixelsHigh: 48, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0) else { return Data() }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.systemTeal.setFill()
        NSRect(x: 0, y: 0, width: 64, height: 48).fill()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: type, properties: [:]) ?? Data()
    }

    /// A one-page invoice with real text, so the reader has something to read.
    private static func invoicePDF() -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 595, height: 842)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }
        ctx.beginPDFPage(nil)
        let text = "INVOICE\nNorthwind Hosting\nInvoice number INV-20931\nInvoice date: 12 November 2026\nTotal due: $96.00"
        let attributed = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 18)])
        let setter = CTFramesetterCreateWithAttributedString(attributed)
        let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0),
                                             CGPath(rect: CGRect(x: 60, y: 420, width: 470, height: 360), transform: nil), nil)
        CTFrameDraw(frame, ctx)
        ctx.endPDFPage()
        ctx.closePDF()
        return data as Data
    }
}

/// No internet.
struct OfflineAIAnalyzer: AIAnalyzing {
    func status(key: String, machine: String) async throws -> (credits: AICredits?, levels: [AILevelInfo]) {
        throw AIAnalysisError.network
    }

    func analyze(key: String, machine: String, level: AILevel, digests: [FolderDigest]) async throws -> AIAnalysisOutcome {
        throw AIAnalysisError.network
    }
}

/// The license server's AI analysis, faked: it answers each description it gets (render bundles: rebuildable;
/// recordings: keep; anything else: unsure), keeps a credit ledger like the server's (no_credits below a level's
/// reserve, charged its estimate), redeems the packs it was given, and remembers what it was sent. With `ownKey`,
/// it stands in for Anthropic with the user's own key: no credits at all. Without a license: one free analysis.
actor FakeAIAnalyzer: AIAnalyzing, AIFreeAnalyzing, AICreditsRedeeming {
    private(set) var received: [FolderDigest] = []
    private(set) var levels: [AILevel] = []
    private(set) var calls = 0
    private(set) var freeCalls = 0
    private(set) var charged = 0
    private let included = 300
    private var spent: Int
    private var purchased = 0
    private let ownKey: Bool
    private let packs: [String: Int]
    private var redeemed: Set<String> = []

    init(remaining: Int = 300, ownKey: Bool = false, packs: [String: Int] = [:]) {
        self.spent = max(0, 300 - remaining)
        self.ownKey = ownKey
        self.packs = packs
    }

    private var credits: AICredits {
        AICredits(included: included, purchased: purchased, spent: spent, remaining: max(0, included + purchased - spent))
    }

    func status(key: String, machine: String) async throws -> (credits: AICredits?, levels: [AILevelInfo]) {
        (ownKey ? nil : credits, AILevelInfo.defaults)
    }

    func analyze(key: String, machine: String, level: AILevel, digests: [FolderDigest]) async throws -> AIAnalysisOutcome {
        calls += 1
        levels.append(level)
        let info = AILevelInfo.defaults.first { $0.id == level }
        if !ownKey, credits.remaining < (info?.reserve ?? 3) { throw AIAnalysisError.noCredits(credits) }
        received = digests
        let verdicts = Self.verdicts(digests)
        if ownKey { return AIAnalysisOutcome(verdicts: verdicts, credits: nil, charged: 0, model: info?.model ?? "") }
        let cost = info?.estimate ?? 1
        spent += cost
        charged += cost
        return AIAnalysisOutcome(verdicts: verdicts, credits: credits, charged: cost, model: info?.model ?? "")
    }

    func analyzeFree(machine: String, digests: [FolderDigest]) async throws -> AIAnalysisOutcome {
        guard freeCalls == 0 else { throw AIAnalysisError.freeUsed }
        freeCalls += 1
        received = digests
        return AIAnalysisOutcome(verdicts: Self.verdicts(digests), credits: nil, charged: 0, model: "claude-haiku-5-5")
    }

    private static func verdicts(_ digests: [FolderDigest]) -> [AIVerdict] {
        digests.map { d -> AIVerdict in
            if d.path.contains("Recordings") {
                return AISamples.verdict(d.id, "Screen recordings", whatItIs: "Videos you recorded.",
                                         verdict: .keep, confidence: .high, advice: "Keep these.")
            }
            if d.path.hasSuffix("/out") || d.path.contains("bundle") {
                return AISamples.verdict(d.id, "Remotion render bundles", whatItIs: "Copies Remotion builds before each render.",
                                         verdict: .rebuildable, confidence: .high,
                                         comesBack: "Remotion builds a fresh one the next time you render.",
                                         advice: "Safe to remove.")
            }
            return AISamples.verdict(d.id, "Something else", whatItIs: "Not clear from the names.",
                                     verdict: .unsure, confidence: .low)
        }
    }

    func redeem(key: String, machine: String, code: String) async throws -> (added: Int, credits: AICredits) {
        guard let pack = packs[code] else { throw AIAnalysisError.unknownCode }
        if redeemed.contains(code) { return (0, credits) }
        redeemed.insert(code)
        purchased += pack
        return (pack, credits)
    }
}
#endif
