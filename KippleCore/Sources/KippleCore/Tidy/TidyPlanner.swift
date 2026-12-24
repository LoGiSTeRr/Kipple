import Foundation

/// Where sorted files go. The user picks this once.
public enum TidyDestination: Codable, Sendable, Equatable, Hashable {
    /// Documents › Invoices, Documents › Receipts…
    case documents
    /// Downloads › Invoices, Downloads › Receipts… (next to where the file was)
    case sameFolder
    /// A folder the user chose.
    case custom(path: String)

    public func root(for sourceFolder: URL, home: URL) -> URL {
        switch self {
        case .documents: home.appendingPathComponent("Documents", isDirectory: true)
        case .sameFolder: sourceFolder
        case .custom(let path): URL(fileURLWithPath: path, isDirectory: true)
        }
    }

    public var title: String {
        switch self {
        case .documents: "Folders in Documents"
        case .sameFolder: "Folders in the same place"
        case .custom(let path): (path as NSString).abbreviatingWithTildeInPath
        }
    }
}

public struct TidySettings: Codable, Sendable, Equatable {
    public var destination: TidyDestination
    public var renameFiles: Bool
    public var sortFiles: Bool
    /// Files younger than this are skipped: they may still be downloading or in use.
    public var minimumAge: TimeInterval

    public init(destination: TidyDestination = .documents, renameFiles: Bool = true, sortFiles: Bool = true,
                minimumAge: TimeInterval = 60) {
        self.destination = destination
        self.renameFiles = renameFiles
        self.sortFiles = sortFiles
        self.minimumAge = minimumAge
    }
}

/// One proposed change, shown to the user before anything happens.
public struct TidyItem: Sendable, Identifiable, Equatable {
    public enum Status: String, Sendable, Codable {
        /// Kipple is confident: new name and/or new folder.
        case ready
        /// The name is already good; it only moves (or nothing changes).
        case nameKept
        /// Kipple couldn't tell what this is. It keeps the name.
        case notSure
    }

    public var id: String { source.path }
    public var source: URL
    public var insight: Insight
    public var status: Status
    /// Full new file name including extension.
    public var newName: String
    public var destinationFolder: URL
    public var size: Int64
    public var isIncluded: Bool

    public init(source: URL, insight: Insight, status: Status, newName: String, destinationFolder: URL,
                size: Int64, isIncluded: Bool) {
        self.source = source
        self.insight = insight
        self.status = status
        self.newName = newName
        self.destinationFolder = destinationFolder
        self.size = size
        self.isIncluded = isIncluded
    }

    public var oldName: String { source.lastPathComponent }
    public var isRenamed: Bool { newName != oldName }
    public var isMoved: Bool { destinationFolder.standardizedFileURL.path != source.deletingLastPathComponent().standardizedFileURL.path }
    public var changesSomething: Bool { isRenamed || isMoved }
    public var destination: URL { destinationFolder.appendingPathComponent(newName) }
}

public struct TidyPlan: Sendable {
    public var folder: URL
    public var items: [TidyItem]
    public var skipped: [(name: String, reason: String)]

    public init(folder: URL, items: [TidyItem], skipped: [(name: String, reason: String)] = []) {
        self.folder = folder
        self.items = items
        self.skipped = skipped
    }

    /// Destination folders with how many files go into each, biggest first.
    public var folderCounts: [(folder: String, count: Int)] {
        let moved = items.filter { $0.isIncluded && $0.isMoved }
        return Dictionary(grouping: moved, by: { $0.destinationFolder.lastPathComponent })
            .map { (folder: $0.key, count: $0.value.count) }
            .sorted { $0.count > $1.count || ($0.count == $1.count && $0.folder < $1.folder) }
    }

    public var changes: [TidyItem] { items.filter { $0.isIncluded && $0.changesSomething } }
}

public enum Namer {
    /// "Amazon invoice €42.10 2026-03-14.pdf". Returns nil to keep the current name.
    public static func newName(for facts: FileFacts, insight: Insight) -> String? {
        let ext = facts.url.pathExtension
        let base = facts.baseName
        // A date that is only when the file was saved never goes into the name: it would look like the document's date.
        let date = insight.dateIsGuess ? nil : insight.date.map(dayString)

        var parts: [String] = []
        switch insight.kind {
        case let kind where kind.isPaperwork:
            guard insight.confidence >= 0.5 else { return nil }
            // A name a person chose ("Mortgage offer final signed") says more than one Kipple can make: keep it.
            guard isMachineMade(base) else { return nil }
            // Totals only for invoices and receipts: a statement's or payslip's largest number is a balance or a salary.
            let shownAmount = kind.namesAmount ? insight.amount : nil
            if let org = insight.organization { parts.append(org) }
            // "Harbour Bank" and "bank statement" share a word: say it once.
            var kindWords = kind.label.split(separator: " ").map(String.init)
            if let last = insight.organization?.split(separator: " ").last, kindWords.first?.lowercased() == last.lowercased() {
                kindWords.removeFirst()
            }
            parts += kindWords
            if let shownAmount { parts.append(shownAmount.formatted) }
            if let date { parts.append(date) }
            // "Invoice" alone says nothing, and "Invoice 2026-03-14" alone is barely better than a name with a
            // reference number in it: without a sender or total, only replace names that say nothing at all.
            if insight.organization == nil && shownAmount == nil && (date == nil || !isGeneric(base)) { return nil }
        case .photo:
            guard isGeneric(base), let photoDate = insight.date else { return nil }
            parts = ["Photo", dayAndTime(photoDate)]
        case .screenshot:
            // macOS already names screenshots well. Only fix generic ones.
            guard isGeneric(base), let shotDate = insight.date else { return nil }
            parts = ["Screenshot", dayAndTime(shotDate)]
        default:
            return nil
        }
        var name = sanitize(parts.joined(separator: " "))
        guard !name.isEmpty else { return nil }
        // Without a sender the name starts with the kind: "Invoice $96.00 2026-11-12", not "invoice …".
        name = name.prefix(1).uppercased() + name.dropFirst()
        let full = ext.isEmpty ? name : "\(name).\(ext)"
        return full == facts.url.lastPathComponent ? nil : full
    }

    /// Names that say nothing: "document (3)", "IMG_4021", "168623", "download", "scan0001".
    public static func isGeneric(_ base: String) -> Bool {
        let lower = base.lowercased().trimmingCharacters(in: .whitespaces)
        let patterns = [
            #"^(document|download|downloads|file|untitled|scan|scanned|image|img|dsc|dscn|dcim|pxl|photo|picture|invoice|receipt|attachment|unnamed|export|print|copy|new document|doc)[\s_\-]*\(?\d*\)?$"#,
            #"^(img|dsc|dscn|pxl|mvimg|vid|scan|image)[_\-]?\d{3,}.*$"#,
            #"^[\d\s_\-\(\)]+$"#,
            #"^[0-9a-f]{8,}$"#,
            #"^[0-9a-f\-]{32,36}$"#,
        ]
        return patterns.contains { lower.range(of: $0, options: .regularExpression) != nil }
    }

    /// Words a machine puts in file names, which say nothing a new name wouldn't.
    static let machineWords: Set<String> = [
        "invoice", "invoices", "inv", "receipt", "receipts", "order", "orders", "statement", "statements", "bill", "bills",
        "payment", "document", "documents", "doc", "docs", "file", "files", "scan", "scanned", "download", "copy", "pdf",
        "img", "image", "export", "print", "attachment", "untitled", "unnamed", "page", "pages", "number", "ref", "tax",
        "vat", "rechnung", "facture", "factura", "fattura", "quittung", "beleg", "kontoauszug", "ticket", "eticket",
        "booking", "confirmation", "payslip", "the", "and", "for", "from",
    ]

    /// Names no person chose: generic ones, and ones made only of numbers, codes and document words
    /// ("receipt-2384-1923", "INV-2026-0042", "Rechnung_12345"). Paperwork with any other name keeps it.
    public static func isMachineMade(_ base: String) -> Bool {
        if isGeneric(base) { return true }
        let words = base.lowercased().split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init)
        let meaningful = words.filter { word in
            word.count >= 3 && word.allSatisfy { $0.isLetter } && !machineWords.contains(word)
        }
        return meaningful.isEmpty
    }

    /// Remove characters macOS or Finder dislike; keep it readable.
    public static func sanitize(_ s: String) -> String {
        var out = s.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        out = out.components(separatedBy: .controlCharacters).joined()
        out = out.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        out = out.trimmingCharacters(in: CharacterSet(charactersIn: " .-"))
        return String(out.prefix(120))
    }

    static func dayString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    static func dayAndTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return f.string(from: date)
    }
}

/// Reads every file in a folder and proposes names and folders. Changes nothing.
public struct TidyPlanner: Sendable {
    public var settings: TidySettings
    public var home: URL

    public init(settings: TidySettings, home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.settings = settings
        self.home = home
    }

    /// - Parameter include: optional filter on the candidate files, applied before any file is read, so files the
    ///   caller doesn't want cost no PDF text extraction or OCR. Files it rejects are left out of the plan entirely.
    public func plan(folder: URL, progress: ScanProgress? = nil, now: Date = Date(),
                     include: (@Sendable (URL) -> Bool)? = nil) async -> TidyPlan {
        let (allFiles, skipped) = candidates(in: folder, now: now)
        let files = include.map { keep in allFiles.filter { keep($0) } } ?? allFiles
        progress?.addJobs(files.count)
        let settings = self.settings
        let home = self.home
        let width = max(2, ProcessInfo.processInfo.activeProcessorCount - 1)

        let items = await withTaskGroup(of: (Int, TidyItem).self, returning: [TidyItem].self) { group in
            var out = [TidyItem?](repeating: nil, count: files.count)
            var next = 0
            func enqueue(_ i: Int) {
                let url = files[i]
                group.addTask {
                    let item = Self.makeItem(for: url, folder: folder, settings: settings, home: home, now: now)
                    progress?.completeJob(name: url.lastPathComponent)
                    return (i, item)
                }
            }
            while next < min(width, files.count) { enqueue(next); next += 1 }
            while let done = await group.next() {
                out[done.0] = done.1
                if next < files.count { enqueue(next); next += 1 }
            }
            return out.compactMap { $0 }
        }
        return TidyPlan(folder: folder, items: Self.resolveCollisions(items), skipped: skipped)
    }

    static func makeItem(for url: URL, folder: URL, settings: TidySettings, home: URL, now: Date) -> TidyItem {
        let facts = FileReader.facts(for: url)
        let insight = Classifier.insight(for: facts, now: now)
        let suggested = settings.renameFiles ? Namer.newName(for: facts, insight: insight) : nil
        let status: TidyItem.Status
        if suggested != nil {
            status = .ready
        } else if insight.confidence < 0.5 {
            status = .notSure
        } else {
            status = .nameKept
        }
        var root = settings.destination.root(for: folder, home: home)
        // Documents that sync to iCloud would upload every installer, video and archive sorted into them, and can
        // fill a 5 GB plan: those stay in folders next to where they were.
        if TidyPlanner.bulkyKinds.contains(insight.kind), root != folder, TidyPlanner.syncsToICloud(root) {
            root = folder
        }
        let destinationFolder = settings.sortFiles && status != .notSure
            ? root.appendingPathComponent(folderName(for: insight.kind, root: root), isDirectory: true)
            : url.deletingLastPathComponent()
        return TidyItem(source: url, insight: insight, status: status, newName: suggested ?? url.lastPathComponent,
                        destinationFolder: destinationFolder, size: facts.size, isIncluded: status != .notSure)
    }

    /// Big files that are easy to get again: never uploaded to iCloud by sorting.
    public static let bulkyKinds: Set<FileKind> = [.video, .installer, .archive]

    /// Is this folder synced with iCloud (Desktop & Documents in iCloud, or inside iCloud Drive)?
    public static func syncsToICloud(_ folder: URL) -> Bool {
        if folder.path.contains("/Library/Mobile Documents/") { return true }
        return (try? folder.resourceValues(forKeys: [.isUbiquitousItemKey]))?.isUbiquitousItem == true
    }

    /// The folder a kind goes into under `root`. Plain documents and letters sorted into Documents go to
    /// "Papers", never to a confusing Documents › Documents.
    static func folderName(for kind: FileKind, root: URL) -> String {
        let name = kind.folderName
        if kind == .document || kind == .letter,
           name.caseInsensitiveCompare(root.lastPathComponent) == .orderedSame {
            return "Papers"
        }
        return name
    }

    /// Top-level files only. Folders, apps, packages, hidden files and files still downloading are left alone.
    func candidates(in folder: URL, now: Date) -> ([URL], [(name: String, reason: String)]) {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey,
                                         .isAliasFileKey, .contentModificationDateKey, .isHiddenKey,
                                         .ubiquitousItemDownloadingStatusKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys),
                                                                      options: [.skipsHiddenFiles]) else { return ([], []) }
        var files: [URL] = []
        var skipped: [(name: String, reason: String)] = []
        let partialExtensions: Set<String> = ["crdownload", "download", "part", "partial", "opdownload", "tmp"]
        for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard let v = try? url.resourceValues(forKeys: keys) else { continue }
            let name = url.lastPathComponent
            if v.isDirectory == true || v.isPackage == true { continue } // folders and apps stay where they are
            if v.isSymbolicLink == true || v.isAliasFile == true { skipped.append((name, "It's a shortcut to another file.")); continue }
            if partialExtensions.contains(url.pathExtension.lowercased()) { skipped.append((name, "It's still downloading.")); continue }
            if v.ubiquitousItemDownloadingStatus == .notDownloaded { skipped.append((name, "It's only in iCloud right now.")); continue }
            if let modified = v.contentModificationDate, now.timeIntervalSince(modified) < settings.minimumAge {
                skipped.append((name, "It changed in the last minute, so it may still be in use."))
                continue
            }
            guard v.isRegularFile == true else { continue }
            files.append(url)
        }
        return (files, skipped)
    }

    /// Two files can't get the same new name in the same folder: number the later ones like Finder does.
    static func resolveCollisions(_ items: [TidyItem]) -> [TidyItem] {
        var taken = Set<String>()
        return items.map { item in
            var item = item
            var candidate = item.newName
            var n = 2
            let base = (item.newName as NSString).deletingPathExtension
            let ext = (item.newName as NSString).pathExtension
            while taken.contains(key(item.destinationFolder, candidate)) {
                candidate = ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"
                n += 1
            }
            taken.insert(key(item.destinationFolder, candidate))
            item.newName = candidate
            return item
        }
    }

    static func key(_ folder: URL, _ name: String) -> String {
        (folder.standardizedFileURL.path + "/" + name).lowercased()
    }
}
