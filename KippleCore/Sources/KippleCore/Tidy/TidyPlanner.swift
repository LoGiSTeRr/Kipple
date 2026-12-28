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
    /// macOS didn't let Kipple list the folder: an empty plan then says nothing about what's in it.
    public var isUnreadable: Bool

    public init(folder: URL, items: [TidyItem], skipped: [(name: String, reason: String)] = [], isUnreadable: Bool = false) {
        self.folder = folder
        self.items = items
        self.skipped = skipped
        self.isUnreadable = isUnreadable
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
    /// "Amazon invoice €42.10 2026-03-14.pdf", "Beach 2026-11-04 at 18.22.05.heic", "Miles Davis - So What.mp3".
    /// Returns nil to keep the current name: one a person chose, or one Kipple found nothing better for.
    public static func newName(for facts: FileFacts, insight: Insight) -> String? {
        var ext = facts.url.pathExtension
        var base = facts.baseName
        // "download.tar.gz" ends in ".tar.gz".
        if base.lowercased().hasSuffix(".tar") {
            ext = "\(base.suffix(3)).\(ext)"
            base = String(base.dropLast(4))
        }
        // Unsure which paper it is: naming it after its heading would still file it in the wrong folder.
        if insight.kind.isPaperwork, insight.confidence < 0.5 { return nil }
        // A medical letter's heading can be a diagnosis, and names show up in emails and shared folders: only who it's from.
        let found = paperworkName(for: facts, insight: insight) ?? (insight.kind == .medical ? nil : contentName(for: facts, insight: insight))
        guard let found else { return nil }
        var name = sanitize(found)
        guard !name.isEmpty else { return nil }
        // Without a sender the name starts with the kind: "Invoice $96.00 2026-11-12", not "invoice …". "eBay" stays "eBay".
        if let word = name.split(separator: " ").first, word == word.lowercased() { name = name.prefix(1).uppercased() + name.dropFirst() }
        // Already named by Kipple, and numbered because another file had that name: leave it.
        if base == name || (base.hasPrefix(name + " ") && base.dropFirst(name.count + 1).allSatisfy(\.isNumber)) { return nil }
        return ext.isEmpty ? name : "\(name).\(ext)"
    }

    /// Sender, kind, total and date of an invoice, ticket, contract…
    private static func paperworkName(for facts: FileFacts, insight: Insight) -> String? {
        guard insight.kind.isPaperwork else { return nil }
        let kind = insight.kind, base = facts.baseName
        // A name a person chose ("Mortgage offer final signed") says more than one Kipple can make: keep it.
        guard saysLittle(base) else { return nil }
        // A date that is only when the file was saved never goes into the name: it would look like the document's date.
        let date = insight.dateIsGuess ? nil : insight.date.map(dayString)

        var parts: [String] = []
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
        // No sender: "Residential lease agreement 2026-09-01" says more than "Contract 2026-09-01".
        if insight.organization == nil, shownAmount == nil, kind != .medical, let title = facts.title {
            return [title, date].compactMap { $0 }.joined(separator: " ")
        }
        // "Invoice" alone says nothing, and "Invoice 2026-03-14" alone is barely better than a name with a
        // reference number in it: without a sender or total, only replace names that say nothing at all.
        if insight.organization == nil && shownAmount == nil && (date == nil || !isGeneric(base)) { return nil }
        return parts.joined(separator: " ")
    }

    /// What the file calls itself or shows, for files whose name says nothing. The day or time in the old name is kept.
    private static func contentName(for facts: FileFacts, insight: Insight) -> String? {
        let base = facts.baseName
        guard saysLittle(base) else { return nil }
        let stamp = Self.stamp(in: base)
        /// "Beach" and when it was taken.
        func dated(_ what: String, _ date: Date?) -> String? { (stamp ?? date.map(dayAndTime)).map { "\(what) \($0)" } }

        switch insight.kind {
        case .photo:
            // The camera's own time counts, not the one an app wrote into the name when it saved a copy.
            let what = facts.subject ?? facts.title ?? "Photo"
            return facts.photoDate.map { "\(what) \(dayAndTime($0))" } ?? dated(what, insight.date)
        case .screenshot:
            // Nothing stands out in it: the name macOS gave says when it was taken, and that's the best there is.
            guard facts.title != nil || isGeneric(base) else { return nil }
            return dated(facts.title.map { "\($0) screenshot" } ?? "Screenshot", insight.date)
        case .video:
            if let title = facts.title { return title }
            let what = facts.subject.map { "\($0) video" }
            if let name = dated(what ?? "Video", insight.date) ?? what { return name }
        case .audio:
            if let title = facts.title { return [facts.author, title].compactMap { $0 }.joined(separator: " - ") }
            if let name = dated("Recording", insight.date) { return name }
        case .ebook:
            if let title = facts.title { return [facts.author, title].compactMap { $0 }.joined(separator: " - ") }
        case .cv:
            if let title = facts.title {
                let says = ["cv", "resume", "résumé", "curriculum", "lebenslauf"].contains { Classifier.containsWord($0, in: title.lowercased()) }
                return says ? title : "\(title) CV"
            }
        default:
            if let what = facts.title ?? facts.subject {
                return [what, stamp.flatMap { what.contains($0.prefix(10)) ? nil : $0 }].compactMap { $0 }.joined(separator: " ")
            }
        }
        // Nothing inside to go by: where it was downloaded from is still better than "download (3)".
        guard insight.kind != .other, let site = facts.downloadedFrom.lazy.compactMap(Classifier.siteName).first else { return nil }
        return [insight.kind.label, "from", site, stamp].compactMap { $0 }.joined(separator: " ")
    }

    /// The moment written in names cameras, phones and macOS make: "Screenshot 2026-11-13 at 10.15.02" and
    /// "VID_20261113_101502" both hold "2026-11-13 at 10.15.02", "IMG-20261113-WA0012" holds "2026-11-13".
    static func stamp(in base: String) -> String? {
        let day = #"(20\d{2})-?(0[1-9]|1[0-2])-?(0[1-9]|[12]\d|3[01])"#
        func groups(_ pattern: String) -> [String]? {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
            let ns = base as NSString
            guard let match = regex.firstMatch(in: base, range: NSRange(location: 0, length: ns.length)) else { return nil }
            return (1..<match.numberOfRanges).map { match.range(at: $0).location == NSNotFound ? "" : ns.substring(with: match.range(at: $0)) }
        }
        if let g = groups("(?<!\\d)" + day + #"(?:\s+(?:at|um|à|a las|alle|om)\s+|[_\-\sT]*)([01]?\d|2[0-3])[.:\-_]?([0-5]\d)[.:\-_]?([0-5]\d)(?:\d{3})?(?!\d)(?:[\s\x{202F}]*([ap])\.?m\b)?"#) {
            var hour = Int(g[3]) ?? 0
            // "at 1.15.02 PM" → 13.15.02, so names sort in order.
            if g[6].lowercased() == "p", hour < 12 { hour += 12 } else if g[6].lowercased() == "a", hour == 12 { hour = 0 }
            return "\(g[0])-\(g[1])-\(g[2]) at \(String(format: "%02d", hour)).\(g[4]).\(g[5])"
        }
        return groups("(?<!\\d)" + day + "(?!\\d)").map { "\($0[0])-\($0[1])-\($0[2])" }
    }

    /// Names that say nothing: "document (3)", "IMG_4021", "168623", "download", "scan0001".
    public static func isGeneric(_ base: String) -> Bool {
        let lower = base.lowercased().trimmingCharacters(in: .whitespaces)
        let patterns = [
            #"^(document|download|downloads|file|untitled|scan|scanned|image|img|dsc|dscn|dcim|pxl|photo|picture|invoice|receipt|attachment|unnamed|export|print|copy|new document|doc)[\s_\-]*\(?\d*\)?$"#,
            // Cameras and phones: "IMG_4021", "IMG_E4021 (1)", "PXL_20261101_101502123.PORTRAIT", "IMG-20261101-WA0012".
            // "IMG_4021 Anna's birthday" has a name.
            #"^(img|dsc|dscn|dscf|pxl|mvimg|vid|mov|scan|image)[_\-]?e?\d{3,}+(?:[\s_\-.~]++(?:\(?\d++\)?|wa\d++|copy|edited|hdr|portrait|night|raw|mp|ts|cover|burst|pano|bokeh|collage)|\(\d++\))*+$"#,
            // Apps that number or date what they save.
            #"^(fullsizerender|fullsizeoutput|received|inshot|snapchat|signal|fb_img|rpreplay_final|capcut|lv|vn)[\s_\-(]*[\d_\-]*\)?$"#,
            #"^chatgpt image .*\d.*$"#,
            #"^(gemini_generated_image|dall[\s·_\-]?e[\s_\-]\d).*$"#,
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
        "booking", "confirmation", "payslip", "the", "and", "for", "from", "boarding", "pass", "boardingpass", "reservation", "itinerary",
        "bordkarte",
    ]

    /// Names no person chose: generic ones, and ones made only of numbers, codes and document words
    /// ("receipt-2384-1923", "INV-2026-0042", "Rechnung_12345"). Paperwork with any other name keeps it.
    public static func isMachineMade(_ base: String) -> Bool {
        if isGeneric(base) { return true }
        return !words(of: base).contains { !machineWords.contains($0) }
    }

    /// Names that say too little to find a file by: machine-made ones, and "Report", "Presentation1", "Untitled design (3)",
    /// "New Recording 5". Those get a new name when Kipple finds a clear one inside the file, and keep theirs otherwise.
    public static func saysLittle(_ base: String) -> Bool {
        isGeneric(base) || !words(of: base).contains { !machineWords.contains($0) && !vagueWords.contains($0) }
    }

    /// The words in a name that a person could have written, in lower case. Codes ("x7f2a9", "GfKxYwWWsAA") don't count,
    /// nor do one and two letters, except in scripts that write a word with two signs.
    private static func words(of base: String) -> [String] {
        // "Presentation1" and "Book2" are a word with a number stuck to it.
        base.replacingOccurrences(of: #"(\p{L}{4,})\d{1,3}\b"#, with: "$1", options: .regularExpression)
            .split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init)
            .filter { word in
                guard word.allSatisfy(\.isLetter), !looksRandom(word) else { return false }
                return word.count >= 3 || (word.count == 2 && word.unicodeScalars.allSatisfy { $0.value >= 0x2E80 })
            }
            .map { $0.lowercased() }
    }

    /// Letters a computer drew: capitals all over the place, or no vowel in five letters.
    private static func looksRandom(_ word: String) -> Bool {
        guard word.count >= 5, word.allSatisfy(\.isASCII) else { return false }
        if !word.lowercased().contains(where: { "aeiouy".contains($0) }) { return true }
        let jumps = zip(word, word.dropFirst()).filter { $0.isLowercase && $1.isUppercase }.count
        return jumps >= 3 && jumps * 4 >= word.count
    }

    /// Words people and programs name files with when they don't name them.
    static let vagueWords: Set<String> = [
        "presentation", "powerpoint", "keynote", "slides", "slide", "deck", "book", "workbook", "sheet", "spreadsheet", "table", "excel", "word",
        "list", "data", "dataset", "text", "note", "notes", "letter", "report", "paper", "form", "brief", "draft", "final", "version", "new",
        "old", "revised", "recording", "audio", "voice", "memo", "track", "sound", "music", "song", "movie", "film", "video", "clip", "photo",
        "photos", "picture", "pictures", "pic", "pics", "images", "screenshot", "screenshots", "screen", "shot", "cleanshot", "capture",
        "archive", "folder", "temp", "tmp", "test", "result", "results", "output", "contents", "content", "misc", "html", "index", "main",
        "default", "template", "sample", "example", "unknown", "noname", "name", "title", "design", "item", "items", "all", "with", "your",
        "our", "confidential", "private", "invite", "invitation", "event", "calendar", "contact", "contacts", "message", "mail", "email", "tar", "installer", "setup", "install", "app", "ebook", "whatsapp", "telegram", "signal", "chatgpt",
        "copie", "kopie", "copia", "neu", "neue", "neues", "nouveau", "nuevo", "dokument", "dokumente", "präsentation", "présentation",
        "presentación", "presentazione", "tabelle", "mappe", "classeur", "libro", "datei", "fichier", "archivo", "bild", "foto", "fotos",
        "aufnahme", "enregistrement", "grabación", "bildschirmfoto", "bildschirmaufnahme", "écran", "captura", "pantalla", "entwurf",
        "brouillon", "borrador", "unbenannt", "titel", "titre", "sin", "título", "sans", "ohne",
    ]

    /// Remove characters macOS or Finder dislike; keep it readable.
    public static func sanitize(_ s: String) -> String {
        var out = s.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        out = out.components(separatedBy: .controlCharacters).joined()
        out = out.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        out = String(out.trimmingCharacters(in: CharacterSet(charactersIn: " .-")).prefix(120))
        // A name may take 255 bytes on disk, and a Chinese or Arabic letter takes two or three: leave room for the ending.
        while out.utf8.count > 220 { out.removeLast() }
        return out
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
        let unreadable = allFiles.isEmpty && skipped.isEmpty && !Self.canList(folder)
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
                    // Stopped while it waited: the file isn't opened, nobody will look at the result.
                    let read = await BlockingWork.run { stopped in FileReader.facts(for: url, readContents: !stopped) }
                    let facts = Task.isCancelled ? read : await FileReader.readMedia(read)
                    let item = Self.makeItem(for: facts, folder: folder, settings: settings, home: home, now: now)
                    progress?.completeJob(name: url.lastPathComponent)
                    return (i, item)
                }
            }
            while next < min(width, files.count) { enqueue(next); next += 1 }
            while let done = await group.next() {
                if Task.isCancelled { group.cancelAll(); break }   // stopped: the rest isn't read
                out[done.0] = done.1
                if next < files.count { enqueue(next); next += 1 }
            }
            return out.compactMap { $0 }
        }
        return TidyPlan(folder: folder, items: Self.resolveCollisions(items), skipped: skipped, isUnreadable: unreadable)
    }

    /// Can Kipple see what's in this folder? (No for a folder macOS keeps from it, or one that isn't there.)
    public static func canList(_ folder: URL) -> Bool {
        (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) != nil
    }

    static func makeItem(for url: URL, folder: URL, settings: TidySettings, home: URL, now: Date) -> TidyItem {
        makeItem(for: FileReader.facts(for: url), folder: folder, settings: settings, home: home, now: now)
    }

    static func makeItem(for facts: FileFacts, folder: URL, settings: TidySettings, home: URL, now: Date) -> TidyItem {
        let url = facts.url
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
        // A calendar invite or contact card gets a clear name, but Kipple has no folder for it: it stays where it is.
        let destinationFolder = settings.sortFiles && status != .notSure && insight.kind != .other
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
