import Foundation

/// What the user confirmed: one culprit and the exact items to fix.
public struct FixPlan: Sendable, Identifiable {
    public let id = UUID()
    public var culprit: Culprit
    public var items: [ScanItem]

    public init(culprit: Culprit, items: [ScanItem]) {
        self.culprit = culprit
        self.items = items
    }

    public var totalBytes: Int64 { items.reduce(0) { $0 + $1.bytes } }
    /// True when the fix can't be undone from the Trash.
    public var isPermanent: Bool { culprit.fix == .action }
    /// Only part of the item goes, and it isn't known yet how much (Docker's own cleanup).
    public var cleansInside: Bool { culprit.action?.cleansInside == true }
}

public struct FixFailure: Sendable, Identifiable {
    public var id: String { item.id }
    public var item: ScanItem
    public var reason: String

    public init(item: ScanItem, reason: String) {
        self.item = item
        self.reason = reason
    }
}

public struct FixReport: Sendable {
    public var culprit: Culprit
    public var succeeded: [ScanItem] = []
    public var failed: [FixFailure] = []
    public var movedToTrash: Bool
    /// Only part of the items went: `succeeded` says how much, and they're still on the disk with the rest.
    public var keepsItems = false
    /// The Removal Log couldn't be written: the items are in the Trash, but Kipple can't put them back.
    public var logError: String? = nil

    public init(culprit: Culprit, succeeded: [ScanItem] = [], failed: [FixFailure] = [], movedToTrash: Bool) {
        self.culprit = culprit
        self.succeeded = succeeded
        self.failed = failed
        self.movedToTrash = movedToTrash
    }

    public var bytes: Int64 { succeeded.reduce(0) { $0 + $1.bytes } }
}

/// Moves a file to the Trash and returns where it went.
public protocol Trashing: Sendable {
    func trash(_ url: URL) throws -> URL?
}

public struct FileTrasher: Trashing {
    public init() {}
    public func trash(_ url: URL) throws -> URL? {
        var resulting: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &resulting)
        return resulting as URL?
    }
}

/// Things only the app can do (Finder and admin prompts via AppleScript).
public protocol PrivilegedOperations: Sendable {
    /// Ask Finder to move items to the Trash. Finder asks for a password if needed.
    func trashWithFinder(_ urls: [URL]) async throws
    /// Ask Finder to empty the Trash.
    func emptyTrash() async throws
    /// Run commands with administrator rights. macOS shows its own password dialog.
    func runAsAdministrator(_ commands: [[String]], prompt: String) async throws
}

public enum FixError: LocalizedError, Sendable {
    case cancelled
    case failed(String)
    public var errorDescription: String? {
        switch self {
        case .cancelled: "Cancelled."
        case .failed(let m): m
        }
    }
}

/// Executes fixes. Every file goes through `PathGuard` and then to the Trash.
/// Nothing is ever deleted permanently, except built-in actions that have no files
/// (snapshots, simulators, Docker, emptying the Trash), which the UI confirms explicitly.
public final class Fixer: Sendable {
    public let pathGuard: PathGuard
    let trasher: any Trashing
    let privileged: (any PrivilegedOperations)?
    let runner: any CommandRunning
    let log: RemovalLog
    let home: URL

    public init(
        pathGuard: PathGuard,
        trasher: any Trashing = FileTrasher(),
        privileged: (any PrivilegedOperations)?,
        runner: any CommandRunning = ProcessRunner(),
        log: RemovalLog,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) {
        self.pathGuard = pathGuard
        self.trasher = trasher
        self.privileged = privileged
        self.runner = runner
        self.log = log
        self.home = home
    }

    public func execute(_ plan: FixPlan) async -> FixReport {
        switch plan.culprit.fix {
        case .guide:
            return FixReport(culprit: plan.culprit,
                             failed: plan.items.map { FixFailure(item: $0, reason: "Kipple shows how to clean this one yourself; it doesn't remove it.") },
                             movedToTrash: false)
        case .trash:
            return await trash(plan)
        case .action:
            return await runAction(plan)
        }
    }

    // MARK: Trash

    func trash(_ plan: FixPlan) async -> FixReport {
        var report = FixReport(culprit: plan.culprit, movedToTrash: true)
        var approved: [ScanItem] = []
        for item in plan.items {
            guard let url = item.url else {
                report.failed.append(FixFailure(item: item, reason: "Kipple couldn't tell where this is on the disk."))
                continue
            }
            if case .denied(let reason) = pathGuard.check(url, culprit: plan.culprit) {
                report.failed.append(FixFailure(item: item, reason: reason))
                continue
            }
            approved.append(item)
        }
        // A folder and something inside it in one plan: trashing the folder takes the inner item along, so the
        // inner one isn't moved again (that would fail as "already gone"). It counts as done with its folder.
        let folders = approved.compactMap { $0.url?.standardizedFileURL.path }
        var nested: [ScanItem] = []
        approved.removeAll { item in
            guard let p = item.url?.standardizedFileURL.path else { return false }
            let inside = folders.contains { $0 != p && p.hasPrefix($0.hasSuffix("/") ? $0 : $0 + "/") }
            if inside { nested.append(item) }
            return inside
        }

        var entries: [RemovalLogEntry] = []
        if plan.culprit.needsAdmin {
            guard let privileged, !approved.isEmpty else {
                report.failed += approved.map { FixFailure(item: $0, reason: "This needs your password, and Kipple couldn't ask for it here.") }
                return report
            }
            // Finder resolves a link to its target ("as alias"), and with the password it would trash the target:
            // links are refused. Items already gone since the scan are left out (one would abort the whole script).
            var sendable: [ScanItem] = []
            for item in approved {
                guard let url = item.url else { continue }
                var info = stat()
                if lstat(url.path, &info) != 0 {
                    report.failed.append(FixFailure(item: item, reason: "It's no longer there."))
                } else if (info.st_mode & S_IFMT) == S_IFLNK {
                    report.failed.append(FixFailure(item: item, reason: "It's a link to somewhere else, so Kipple leaves it alone."))
                } else {
                    sendable.append(item)
                }
            }
            var finderError: Error?
            if !sendable.isEmpty {
                do { try await privileged.trashWithFinder(sendable.compactMap(\.url)) } catch { finderError = error }
            }
            // Success or not, what is really gone is logged: a failure halfway still moved the first ones.
            for item in sendable {
                if let url = item.url, FileManager.default.fileExists(atPath: url.path) {
                    let cancelled: Bool = { if case .cancelled? = finderError as? FixError { true } else { false } }()
                    let reason = cancelled ? "The password prompt was cancelled."
                        : finderError == nil ? "Finder didn't move it." : "Finder stopped before moving it."
                    report.failed.append(FixFailure(item: item, reason: reason))
                } else {
                    report.succeeded.append(item)
                    entries.append(RemovalLogEntry(plan.culprit, item, trashedPath: nil, method: .trashWithFinder))
                }
            }
        } else {
            // AI analysis: Kipple looks inside once more right before a folder goes. Folders change, and the list may
            // have been on screen for a while.
            let originals = plan.culprit.category == .aiAnalysis
                ? OriginalFiles(home: home, leavingOut: approved.compactMap { $0.url?.path }) : nil
            for item in approved {
                guard let url = item.url else { continue }
                if let originals, let reason = Self.aiRefusal(item, url, home: home, originals: originals) {
                    report.failed.append(FixFailure(item: item, reason: reason))
                    continue
                }
                do {
                    let result = try trasher.trash(url)
                    report.succeeded.append(item)
                    entries.append(RemovalLogEntry(plan.culprit, item, trashedPath: result?.path, method: .trash))
                } catch {
                    report.failed.append(FixFailure(item: item, reason: Self.friendly(error)))
                }
                // The log is written as it goes: if Kipple is quit or crashes halfway, what already went
                // to the Trash can still be put back.
                if entries.count >= 25 { await flush(&entries, into: &report) }
            }
        }
        // Inner items went to the Trash with their folder (only if the folder made it).
        for item in nested {
            let p = item.url?.standardizedFileURL.path ?? ""
            let parentDone = report.succeeded.contains { s in
                guard let sp = s.url?.standardizedFileURL.path else { return false }
                return p.hasPrefix(sp.hasSuffix("/") ? sp : sp + "/")
            }
            if parentDone { report.succeeded.append(item) } else {
                report.failed.append(FixFailure(item: item, reason: "Its folder couldn't be moved to the Trash."))
            }
        }
        await flush(&entries, into: &report)
        return report
    }

    /// Why a folder AI analysis called removable stays after all: it isn't the folder that was looked at, there's
    /// something in it Kipple never removes, or something the user hasn't read yet.
    static func aiRefusal(_ item: ScanItem, _ url: URL, home: URL, originals: OriginalFiles) -> String? {
        guard let identity = FolderWalk.identity(url) else { return "It's already gone." }
        if let token = item.token, token != identity {
            return "This isn't the folder AI analysis looked at any more, so it stays. Ask AI again first."
        }
        let check = FolderCheck.look(at: url, home: home, originals: originals)
        if let keep = check.keep { return keep + " Kipple leaves it alone." }
        let shown = item.caution ?? ""
        if let new = check.cautions.first(where: { FolderCheck.isNew($0, shown: shown) }) {
            return new + " That's new since you picked it, so it stays. Scan again to see it."
        }
        return nil
    }

    private func flush(_ entries: inout [RemovalLogEntry], into report: inout FixReport) async {
        guard !entries.isEmpty else { return }
        do {
            try await log.append(entries)
        } catch {
            report.logError = "Kipple couldn't write its Removal Log, so it can't put these back for you. They're in the Trash: Finder's Put Back still works."
        }
        entries.removeAll()
    }

    // MARK: Actions

    /// The failure that says how much is still in the Trash after emptying it.
    public static let stayedInTrashID = "trash-left"

    /// "Total reclaimed space: 1.093GB", the last line of `docker system prune`. Docker counts in thousands
    /// (kB, MB, GB), like macOS. Nil when the line isn't there.
    static func dockerReclaimed(_ output: String) -> Int64? {
        guard let line = output.split(whereSeparator: \.isNewline).last(where: { $0.contains("reclaimed space:") }),
              let text = line.split(separator: ":").last?.trimmingCharacters(in: .whitespaces) else { return nil }
        let digits = text.prefix { $0.isNumber || $0 == "." }
        let units: [String: Double] = ["B": 1, "KB": 1e3, "MB": 1e6, "GB": 1e9, "TB": 1e12]
        guard let value = Double(digits),
              let unit = units[text.dropFirst(digits.count).trimmingCharacters(in: .whitespaces).uppercased()] else { return nil }
        return Int64((value * unit).rounded())
    }

    func runAction(_ plan: FixPlan) async -> FixReport {
        var report = FixReport(culprit: plan.culprit, movedToTrash: false)
        guard let action = plan.culprit.action else {
            report.failed = plan.items.map { FixFailure(item: $0, reason: "Nothing to do.") }
            return report
        }
        do {
            switch action {
            case .emptyTrash:
                // Kipple empties its user's own Trash itself, item by item: exactly what the confirmation showed
                // (Finder's "empty trash" would also clear other drives' Trash), without holding up the window.
                let trash = home.appendingPathComponent(".Trash")
                guard let emptied = Self.emptyFolder(trash) else {
                    // Couldn't even look inside (no Full Disk Access): never report an empty Trash that isn't.
                    report.failed = plan.items.map {
                        FixFailure(item: $0, reason: "Kipple can't open the Trash without Full Disk Access. Empty it in Finder: Control-click the Trash in the Dock and choose Empty Trash.")
                    }
                    break
                }
                let (before, left) = emptied
                if before > 0 && left == before {
                    report.failed = plan.items.map {
                        FixFailure(item: $0, reason: "Nothing could be removed: \(left) item\(left == 1 ? " is" : "s are") locked or still in use. Quit the app using \(left == 1 ? "it" : "them") and try again.")
                    }
                } else {
                    // What stayed still takes its space: only the rest was freed.
                    let stayed = left > 0 ? SizeMeasurer.measure(trash).allocatedBytes : 0
                    report.succeeded = plan.items.map { item in
                        var item = item
                        item.bytes = max(0, item.bytes - stayed)
                        return item
                    }
                    if left > 0 {
                        // Most of it went; say plainly what stayed, without calling the whole job a failure.
                        report.failed = [FixFailure(
                            item: ScanItem(id: Self.stayedInTrashID, title: "\(left) item\(left == 1 ? "" : "s") still in the Trash", bytes: stayed),
                            reason: "Locked or still in use. Quit the app using \(left == 1 ? "it" : "them"), then empty the Trash again.")]
                    }
                }

            case .simctlDeleteUnavailable:
                let simctl = try await requireSimctl()
                let out = try await runner.run(simctl, ["delete", "unavailable"])
                guard out.succeeded else { throw FixError.failed(Self.trimmed(out.stderr, "Xcode couldn't remove the simulators.")) }
                report.succeeded = plan.items

            case .simctlDeleteRuntimes:
                let simctl = try await requireSimctl()
                for item in plan.items {
                    guard let id = item.token, CommandDetectors.isUUID(id) else {
                        report.failed.append(FixFailure(item: item, reason: "Unknown runtime."))
                        continue
                    }
                    let out = try await runner.run(simctl, ["runtime", "delete", id])
                    if out.succeeded {
                        report.succeeded.append(item)
                    } else {
                        report.failed.append(FixFailure(item: item, reason: Self.trimmed(out.stderr, "Xcode couldn't remove it.")))
                    }
                }

            case .tmutilDeleteSnapshots:
                guard let privileged else { throw FixError.failed("Not available.") }
                let valid = plan.items.filter { $0.token.map(CommandDetectors.isValidSnapshotDate) ?? false }
                report.failed += plan.items.filter { !valid.contains($0) }
                    .map { FixFailure(item: $0, reason: "Unknown snapshot.") }
                guard !valid.isEmpty else { break }
                try await privileged.runAsAdministrator(
                    valid.compactMap(\.token).map { ["/usr/bin/tmutil", "deletelocalsnapshots", $0] },
                    prompt: plan.culprit.adminReason ?? "Kipple needs your password to remove Time Machine snapshots."
                )
                // Check what's really gone.
                let remaining = (try? await runner.run("/usr/bin/tmutil", ["listlocalsnapshots", "/"]))
                    .map { Set(CommandDetectors.parseSnapshotDates($0.stdout)) } ?? []
                for item in valid {
                    if let t = item.token, remaining.contains(t) {
                        report.failed.append(FixFailure(item: item, reason: "macOS kept this snapshot."))
                    } else {
                        report.succeeded.append(item)
                    }
                }

            case .dockerPrune:
                guard let docker = DeveloperTools.dockerPath(home: home) else {
                    throw FixError.failed("Docker isn't installed in a place Kipple knows.")
                }
                // Kipple measured Docker Desktop's disk, so it cleans Docker Desktop's engine: never whatever
                // context happens to be current (Colima, OrbStack, a remote server).
                let out = try await runner.run(docker, ["--context", "desktop-linux", "system", "prune", "--force"])
                guard out.succeeded else {
                    if out.stderr.localizedCaseInsensitiveContains("context") && out.stderr.localizedCaseInsensitiveContains("not found") {
                        throw FixError.failed("Docker Desktop's engine wasn't found on this Mac, so Kipple left Docker alone.")
                    }
                    let notRunning = out.stderr.localizedCaseInsensitiveContains("cannot connect")
                        || out.stderr.localizedCaseInsensitiveContains("daemon running")
                    throw FixError.failed(notRunning
                        ? "Docker needs to be running. Open Docker, wait until it has started, then try again."
                        : Self.trimmed(out.stderr, "Docker couldn't clean up."))
                }
                // Docker empties part of its disk and says how much. The rest (volumes, images in use) stays, so
                // reporting the whole disk as freed would be wrong by most of it.
                report.keepsItems = true
                let freed = Self.dockerReclaimed(out.stdout)
                if freed == 0 {
                    report.failed = plan.items.map {
                        FixFailure(item: $0, reason: "Docker found nothing to clean up by itself. In Docker Desktop, delete the images you don't use any more.")
                    }
                } else if var disk = plan.items.first {
                    disk.bytes = freed ?? 0
                    report.succeeded = [disk]
                }
            }
        } catch {
            let reason = Self.friendly(error)
            let done = Set(report.succeeded.map(\.id)) .union(report.failed.map(\.id))
            report.failed += plan.items.filter { !done.contains($0.id) }.map { FixFailure(item: $0, reason: reason) }
        }
        do {
            try await log.append(report.succeeded.map { RemovalLogEntry(plan.culprit, $0, trashedPath: nil, method: .permanent) })
        } catch {
            report.logError = "Kipple couldn't write its Removal Log, so this won't show there."
        }
        return report
    }

    func requireSimctl() async throws -> String {
        guard let path = await DeveloperTools.simctlPath(runner: runner) else {
            throw FixError.failed("Xcode isn't installed or selected.")
        }
        return path
    }

    /// Removes everything inside `folder` (not the folder). Returns how many items were there and how many stayed
    /// (locked, or still in use). Finder's bookkeeping files don't count.
    /// Nil when the folder can't be read at all.
    static func emptyFolder(_ folder: URL) -> (before: Int, left: Int)? {
        let fm = FileManager.default
        let skip: Set<String> = [".DS_Store", ".localized"]
        guard let all = try? fm.contentsOfDirectory(atPath: folder.path) else {
            return fm.fileExists(atPath: folder.path) ? nil : (0, 0)   // no Trash folder yet: nothing to empty
        }
        let names = all.filter { !skip.contains($0) }
        var left = 0
        for name in names {
            do { try fm.removeItem(at: folder.appendingPathComponent(name)) } catch { left += 1 }
        }
        return (names.count, left)
    }

    static func trimmed(_ s: String, _ fallback: String) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? fallback : String(t.prefix(300))
    }

    static func friendly(_ error: any Error) -> String {
        if let e = error as? FixError { return e.localizedDescription }
        let ns = error as NSError
        if ns.domain == NSCocoaErrorDomain {
            switch ns.code {
            case NSFileWriteNoPermissionError, NSFileReadNoPermissionError:
                return "macOS didn't allow this. Try moving it to the Trash in Finder."
            case NSFileNoSuchFileError, NSFileReadNoSuchFileError:
                return "It's already gone."
            case NSFeatureUnsupportedError:
                return "This drive has no Trash, so Kipple won't remove things from it."
            case NSFileWriteOutOfSpaceError:
                // Moving to the Trash writes to the disk first. Measured on macOS 26.7 with a disk filled to the
                // last byte: every move failed with this error, while deleting at once still worked.
                return "The disk is too full to move anything to the Trash. In Finder, select one big file you can download again and press Option-Command-Delete. Then try this once more."
            default: break
            }
        }
        return "macOS couldn't move it: \(ns.localizedDescription)"
    }
}
