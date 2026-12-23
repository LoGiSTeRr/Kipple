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

    private static func check(_ ok: Bool, _ what: String) {
        lines.append(ok ? "- ok: \(what)" : "- FAIL: \(what)")
        if !ok { failures += 1 }
        ScreenshotRenderer.log((ok ? "ok: " : "FAIL: ") + what)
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
        tidy.folders.removeAll { $0 == folder }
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

        // 0. Free: after a scan, "Kipple doesn't recognise these" lists the folders, with sizes, and offers no way
        // to remove them (Kipple doesn't know what they are). Ask AI about these leads to Pro.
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
        let answer: (verdicts: [AIVerdict], quota: AIQuota)
        do {
            answer = try await model.aiAnalyzer.analyze(key: "flow-test", machine: MachineID.hashed, digests: digests)
        } catch {
            check(false, "the fake server answered (\(error.localizedDescription))")
            return
        }
        let received = await fake.received
        check(received.count == digests.count, "the server got every description (\(received.count))")
        check(answer.verdicts.count == digests.count, "…and answered each one")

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
        check(model.aiResults.count == findings.results.count, "the AI analysis section shows \(model.aiResults.count) group(s)")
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
        let restored = await model.restoreSavedAIFindings(into: base)
        check(restored.results.contains { $0.culprit.id == AIFindings.reviewCulpritID },
              "a saved analysis comes back into a new scan's results")
        let old = AIAnalysisRecord(analyzedAt: Date().addingTimeInterval(-31 * 86_400), candidates: candidates,
                                   verdicts: answer.verdicts)
        check(model.aiStore.save(old), "an analysis from 31 days ago is saved")
        let expired = await model.restoreSavedAIFindings(into: base)
        check(!expired.results.contains { AppModel.isAI($0.culprit) }, "one older than 30 days doesn't come back")
        check(!fm.fileExists(atPath: storeURL.path), "…and its saved file is gone")
        model.aiStore = AIAnalysisStore()

        await askAIFlow(model, base: base, disk: disk, home: home, root: root, out: out)
    }

    // MARK: Kipple doesn't recognise these (free), and Ask AI about these

    /// Can a row of "Kipple doesn't recognise these" remove anything? No action may (listed without a default, so a
    /// new action has to be decided here).
    private static func removes(_ action: UnknownFolderAction) -> Bool {
        switch action {
        case .whatAISaid, .showInFinder: false
        }
    }

    private static func unknownListFlow(_ model: AppModel, base: ScanReport, home: URL, root: URL, memberPaths: Set<String>,
                                        recordingsPath: String, exportsPath: String, out: URL) async {
        lines.append("    Kipple doesn't recognise these (free):")
        model.findUnknownFolders(for: base, home: home, minimumBytes: 2_000_000)
        check(model.unknownPhase == .looking, "after the scan, Kipple looks for folders it doesn't recognise, in the background")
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
              "the grey stone's message points at the list")
        snapshot(MainView(), model, size: CGSize(width: 980, height: 1500), to: out.appendingPathComponent("flow-unknown-free.png"))

        // Free presses Ask AI about these: the Pro sheet, saying why.
        model.runAIAnalysis()
        if case .license = model.sheet {
            check(model.proReason == AppModel.aiProReason, "Ask AI about these opens Kipple Pro for Free, saying why")
        } else {
            check(false, "Ask AI about these opens Kipple Pro for Free")
        }
        model.sheet = nil
        model.licenseSheetClosed()
    }

    /// Pro presses "Ask AI about these": the folders on screen go to the (fake) server, and the answers come back
    /// onto the same rows and into AI analysis's section.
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
        model.runAIAnalysis()
        func settled() -> Bool {
            switch model.aiPhase {
            case .done, .failed, .idle: true
            case .finding, .asking: false
            }
        }
        let finished = await wait(90, until: settled)
        var why = ""
        if case .failed(let message) = model.aiPhase { why = " (\(message))" }
        check(finished && model.aiPhase == .done, "the analysis finished\(why)")
        let sent = await fake.received
        check(sent.count == listed, "AI was asked about exactly the folders the list shows (\(sent.count) of \(listed))")
        check(model.result(id: AIFindings.reviewCulpritID) != nil, "the answers are in AI analysis's section")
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

        model.aiKeyOverride = nil
        model.aiStore = AIAnalysisStore()
        model.aiEnabled = false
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

/// The license server's AI analysis, faked: it answers each description it gets (render bundles: rebuildable;
/// recordings: keep; anything else: unsure) and remembers what it was sent.
actor FakeAIAnalyzer: AIAnalyzing {
    private(set) var received: [FolderDigest] = []

    func quota(key: String, machine: String) async throws -> AIQuota {
        AISamples.quota(limit: 3, used: 0, resetsAt: AISamples.firstOfNextMonth())
    }

    func analyze(key: String, machine: String, digests: [FolderDigest]) async throws -> (verdicts: [AIVerdict], quota: AIQuota) {
        received = digests
        let verdicts = digests.map { d -> AIVerdict in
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
        return (verdicts, AISamples.quota(limit: 3, used: 1, resetsAt: AISamples.firstOfNextMonth()))
    }
}
#endif
