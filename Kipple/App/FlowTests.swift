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
#endif
