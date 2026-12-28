import Foundation

/// One change Kipple made to a file. Everything here can be undone.
public struct FileChange: Codable, Sendable, Identifiable, Hashable {
    public enum Kind: String, Codable, Sendable {
        case rename
        case move
        /// Moved to the Trash (duplicates, old installers). Undo moves it back out.
        case trash
    }

    public var id: UUID
    public var kind: Kind
    public var from: String
    public var to: String
    public var bytes: Int64
    /// Short label for the History list: "Invoices".
    public var folderLabel: String?
    public var undone: Bool
    /// Which file this is (its file number where it landed): Undo moves only that file back, never a different
    /// one that took the same name since.
    public var fileNumber: UInt64?

    public init(id: UUID = UUID(), kind: Kind, from: String, to: String, bytes: Int64, folderLabel: String? = nil,
                undone: Bool = false, fileNumber: UInt64? = nil) {
        self.id = id
        self.kind = kind
        self.from = from
        self.to = to
        self.bytes = bytes
        self.folderLabel = folderLabel
        self.undone = undone
        self.fileNumber = fileNumber
    }

    /// The file number of whatever is at `path` now (nil if nothing is, or it can't be read).
    public static func fileNumber(at path: String) -> UInt64? {
        guard !path.isEmpty, let attrs = try? FileManager.default.attributesOfItem(atPath: path) else { return nil }
        return (attrs[.systemFileNumber] as? NSNumber)?.uint64Value
    }

    public var oldName: String { (from as NSString).lastPathComponent }
    public var newName: String { (to as NSString).lastPathComponent }
}

/// Everything one action did: "Tidied Downloads · 42 files".
public struct ChangeBatch: Codable, Sendable, Identifiable, Hashable {
    public var id: UUID
    public var date: Date
    public var title: String
    public var changes: [FileChange]
    public var isAutomatic: Bool

    public init(id: UUID = UUID(), date: Date = Date(), title: String, changes: [FileChange], isAutomatic: Bool = false) {
        self.id = id
        self.date = date
        self.title = title
        self.changes = changes
        self.isAutomatic = isAutomatic
    }

    public var isFullyUndone: Bool { changes.allSatisfy(\.undone) }
    public var activeCount: Int { changes.filter { !$0.undone }.count }
}

public struct UndoReport: Sendable {
    public var restored: [FileChange] = []
    /// Put back next to their old place under a free name ("old 2.pdf"): a new file has the old name now.
    public var renamed: [(change: FileChange, newName: String)] = []
    /// Where the renamed ones are now (Auto-tidy leaves them alone, like the others).
    public var newPaths: [String] {
        renamed.map { (($0.change.from as NSString).deletingLastPathComponent as NSString).appendingPathComponent($0.newName) }
    }
    public var failed: [(change: FileChange, reason: String)] = []
    /// The files are back, but History couldn't note it (it may offer Undo again).
    public var saveError: String? = nil
}

/// History of every rename, move and removal, saved on this Mac.
public actor ChangeHistory {
    public let fileURL: URL
    private var cache: [ChangeBatch]?

    public init(fileURL: URL = AppPaths.supportDirectory.appendingPathComponent("History.json")) {
        self.fileURL = fileURL
    }

    public func batches() -> [ChangeBatch] {
        load().sorted { $0.date > $1.date }
    }

    /// Saves a batch, or replaces the saved one with the same id (a long sort records itself as it goes).
    public func record(_ batch: ChangeBatch) throws {
        guard !batch.changes.isEmpty else { return }
        var all = load()
        if let i = all.firstIndex(where: { $0.id == batch.id }) { all[i] = batch } else { all.append(batch) }
        try save(all)
    }

    /// Put every file of a batch back where it was, under its old name. Newest changes first.
    @discardableResult
    public func undo(batch id: UUID) -> UndoReport {
        var all = load()
        guard let b = all.firstIndex(where: { $0.id == id }) else { return UndoReport() }
        var report = UndoReport()
        for c in all[b].changes.indices.reversed() where !all[b].changes[c].undone {
            let change = all[b].changes[c]
            var renamedTo: String?
            if let reason = Self.restore(change, renamedTo: &renamedTo) {
                report.failed.append((change, reason))
            } else {
                all[b].changes[c].undone = true
                report.restored.append(change)
                if let renamedTo { report.renamed.append((change, (renamedTo as NSString).lastPathComponent)) }
            }
        }
        do { try save(all) } catch { report.saveError = historyNotSavedMessage }
        return report
    }

    /// Undo one change.
    @discardableResult
    public func undo(change id: UUID) -> UndoReport {
        var all = load()
        var report = UndoReport()
        for b in all.indices {
            if let c = all[b].changes.firstIndex(where: { $0.id == id }), !all[b].changes[c].undone {
                let change = all[b].changes[c]
                var renamedTo: String?
                if let reason = Self.restore(change, renamedTo: &renamedTo) {
                    report.failed.append((change, reason))
                } else {
                    all[b].changes[c].undone = true
                    report.restored.append(change)
                    if let renamedTo { report.renamed.append((change, (renamedTo as NSString).lastPathComponent)) }
                }
            }
        }
        do { try save(all) } catch { report.saveError = historyNotSavedMessage }
        return report
    }

    /// Move a file back. Never overwrites: if something new sits at the old place, it goes next to it under a free
    /// name ("invoice 2.pdf", as Finder does) and `renamedTo` says so.
    static func restore(_ change: FileChange, renamedTo: inout String?) -> String? {
        let fm = FileManager.default
        guard !change.to.isEmpty else { return "Kipple doesn't know where it went. Look in the Trash, then use Finder's Put Back." }
        guard fm.fileExists(atPath: change.to) else { return "It's no longer at \((change.to as NSString).abbreviatingWithTildeInPath)." }
        if let expected = change.fileNumber, let now = FileChange.fileNumber(at: change.to), now != expected {
            return "A different file has that name now, so Kipple leaves it where it is."
        }
        var target = change.from
        if fm.fileExists(atPath: change.from) {
            let old = URL(fileURLWithPath: change.from)
            target = TidyApplier.freeName(in: old.deletingLastPathComponent(), wanted: old.lastPathComponent).path
            renamedTo = target
        }
        do {
            try fm.createDirectory(at: URL(fileURLWithPath: target).deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.moveItem(atPath: change.to, toPath: target)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    private func load() -> [ChangeBatch] {
        if let cache { return cache }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let loaded = LogFile.read([ChangeBatch].self, from: fileURL, decoder: decoder)
        cache = loaded
        return loaded
    }

    private func save(_ all: [ChangeBatch]) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(all).write(to: fileURL, options: .atomic)
        cache = all
    }
}

public struct ApplyReport: Sendable {
    public var batch: ChangeBatch
    public var failed: [(item: TidyItem, reason: String)]
    /// History couldn't be saved: the files moved, but Undo won't know about them.
    public var historyError: String? = nil
}

/// What to tell the user when History can't be written.
public let historyNotSavedMessage =
    "Kipple couldn't save its History, so these changes can't be undone from Kipple. The files themselves are fine."

/// Renames and moves files exactly as planned. Never overwrites, never deletes.
public struct TidyApplier: Sendable {
    public let history: ChangeHistory
    /// Folders Kipple may take files from (the folders being tidied).
    public let allowedSources: [URL]
    /// Folder sorted files may go into (the destination root, or the source folders themselves).
    public let allowedDestinations: [URL]

    public init(history: ChangeHistory, allowedSources: [URL], allowedDestinations: [URL]) {
        self.history = history
        self.allowedSources = allowedSources
        self.allowedDestinations = allowedDestinations
    }

    public func apply(_ items: [TidyItem], title: String, automatic: Bool = false) async -> ApplyReport {
        let fm = FileManager.default
        var changes: [FileChange] = []
        var failed: [(item: TidyItem, reason: String)] = []
        let batchID = UUID()
        let started = Date()

        for item in items where item.isIncluded && item.changesSomething {
            if let reason = refusal(for: item) {
                failed.append((item, reason))
                continue
            }
            do {
                try fm.createDirectory(at: item.destinationFolder, withIntermediateDirectories: true)
                let wanted = item.destinationFolder.appendingPathComponent(item.newName)
                // "invoice.pdf" → "Invoice.pdf": on macOS's case-insensitive disks the "taken" name is the file itself,
                // which must not turn into "Invoice 2.pdf". Rename through a temporary name instead.
                let sameFile = wanted.path.lowercased() == item.source.path.lowercased() && wanted.path != item.source.path
                let target = sameFile ? wanted : Self.freeName(in: item.destinationFolder, wanted: item.newName)
                if sameFile {
                    let temp = item.source.deletingLastPathComponent().appendingPathComponent(".kipple-rename-\(UUID().uuidString)")
                    try fm.moveItem(at: item.source, to: temp)
                    do { try fm.moveItem(at: temp, to: target) } catch {
                        try? fm.moveItem(at: temp, to: item.source)
                        throw error
                    }
                } else {
                    try fm.moveItem(at: item.source, to: target)
                }
                changes.append(FileChange(kind: item.isMoved ? .move : .rename, from: item.source.path, to: target.path,
                                          bytes: item.size, folderLabel: item.isMoved ? item.destinationFolder.lastPathComponent : nil,
                                          fileNumber: FileChange.fileNumber(at: target.path)))
                // A long sort writes History as it goes: if Kipple quits halfway, what moved can still be undone.
                if changes.count % 25 == 0 {
                    try? await history.record(ChangeBatch(id: batchID, date: started, title: title, changes: changes, isAutomatic: automatic))
                }
            } catch {
                failed.append((item, (error as NSError).localizedDescription))
            }
        }
        let batch = ChangeBatch(id: batchID, date: started, title: title, changes: changes, isAutomatic: automatic)
        var report = ApplyReport(batch: batch, failed: failed)
        do { try await history.record(batch) } catch { report.historyError = historyNotSavedMessage }
        return report
    }

    /// Safety checks: same rules as the cleaner's guard, plus "only inside the folders the user picked".
    func refusal(for item: TidyItem) -> String? {
        let source = item.source.standardizedFileURL.path
        let destination = item.destinationFolder.standardizedFileURL.path
        if PathGuard.isAlwaysProtected(source) || PathGuard.isAlwaysProtected(destination) {
            return "Kipple never touches this location."
        }
        guard allowedSources.contains(where: { Self.isInside(source, $0) }) else { return "It's outside the folder being tidied." }
        guard allowedDestinations.contains(where: { Self.isInside(destination, $0) || Self.isSame(destination, $0) })
        else { return "That destination isn't one you chose." }
        guard FileManager.default.fileExists(atPath: source) else { return "It's no longer there." }
        // Still the file Kipple read? A browser may have saved a new download under the same name since: that one
        // must not get the old one's suggested name.
        if let now = try? URL(fileURLWithPath: source).resourceValues(forKeys: [.fileSizeKey]).fileSize,
           item.size > 0, Int64(now) != item.size {
            return "It changed since Kipple read it. Read the folder again."
        }
        // Moving to another drive copies the file first: make sure it fits.
        let keys: Set<URLResourceKey> = [.volumeIdentifierKey, .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]
        let from = try? item.source.resourceValues(forKeys: [.volumeIdentifierKey])
        let dest = Self.nearestExisting(item.destinationFolder)
        if let to = try? dest.resourceValues(forKeys: keys),
           let a = from?.volumeIdentifier as? NSObject, let b = to.volumeIdentifier as? NSObject, !a.isEqual(b),
           to.volumeAvailableCapacity != nil, DiskInfo.available(to) < item.size + 50_000_000 {
            return "There isn't enough room for it on the drive you chose."
        }
        return nil
    }

    /// The destination folder, or the closest folder above it that exists (it may not have been made yet).
    static func nearestExisting(_ url: URL) -> URL {
        var u = url
        while !FileManager.default.fileExists(atPath: u.path), u.path != "/" { u = u.deletingLastPathComponent() }
        return u
    }

    /// Compares every spelling macOS uses for a path (/var vs /private/var, symlinks), case-insensitively.
    static func isInside(_ path: String, _ folder: URL) -> Bool {
        let roots = PathKey.variants(of: folder.standardizedFileURL.path).map { ($0.hasSuffix("/") ? $0 : $0 + "/").lowercased() }
        return PathKey.variants(of: path).contains { p in roots.contains { p.lowercased().hasPrefix($0) } }
    }

    static func isSame(_ path: String, _ folder: URL) -> Bool {
        let a = Set(PathKey.variants(of: path).map { $0.lowercased() })
        return !a.isDisjoint(with: PathKey.variants(of: folder.standardizedFileURL.path).map { $0.lowercased() })
    }

    /// "Amazon invoice.pdf" → "Amazon invoice 2.pdf" if taken, like Finder.
    static func freeName(in folder: URL, wanted: String) -> URL {
        let fm = FileManager.default
        var url = folder.appendingPathComponent(wanted)
        let base = (wanted as NSString).deletingPathExtension
        let ext = (wanted as NSString).pathExtension
        var n = 2
        while fm.fileExists(atPath: url.path) {
            // Thousands of "name N" already: stop counting and make it unique another way.
            let suffix = n > 9_999 ? String(UUID().uuidString.prefix(8)) : String(n)
            url = folder.appendingPathComponent(ext.isEmpty ? "\(base) \(suffix)" : "\(base) \(suffix).\(ext)")
            n += 1
        }
        return url
    }
}
