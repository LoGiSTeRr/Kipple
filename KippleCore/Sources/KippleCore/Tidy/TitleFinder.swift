import Foundation

/// Finds what a file calls itself: the heading of a page, the title in a slide deck, the name of the folder in a zip.
///
/// A wrong name is worse than the old one, so a title has to look like one: words a person would write, not a page
/// number, a web address, "Document1" or "PowerPoint Presentation".
enum TitleFinder {
    /// A line of text and how tall its letters are. Only the ratio between heights matters.
    struct Line: Equatable, Sendable {
        var text: String
        var height: Double

        init(_ text: String, _ height: Double) {
            self.text = text
            self.height = height
        }
    }

    static let maxLength = 80

    // MARK: On a page

    /// The heading of a page, from its lines in reading order: the tallest text that reads like a title,
    /// or else the first line when it stands there like a heading.
    /// - Parameter standsOut: how much taller than the ordinary text a heading has to be.
    /// - Parameter orFirstLine: whether the first line will do when nothing is larger than the rest.
    static func title(in allLines: [Line], standsOut: Double = 1.2, orFirstLine: Bool = true) -> String? {
        let lines = allLines.prefix(80).filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty && $0.height > 0 }
        guard !lines.isEmpty else { return nil }
        let ordinary = ordinaryHeight(lines)
        let tall = lines.indices.filter { lines[$0].height >= ordinary * standsOut }
            .sorted { lines[$0].height > lines[$1].height || (lines[$0].height == lines[$1].height && $0 < $1) }
        for i in tall.prefix(8) {
            // A long title runs over two or three lines of the same size.
            func sameSize(_ j: Int) -> Bool { abs(lines[j].height - lines[i].height) <= 0.12 * lines[i].height }
            var first = i, last = i
            while first > 0, sameSize(first - 1) { first -= 1 }
            while last + 1 < lines.count, sameSize(last + 1) { last += 1 }
            if last > first, last - first < 3,
               let title = clean(lines[first...last].map(\.text).joined(separator: " ")) { return title }
            if let title = clean(lines[i].text) { return title }
        }
        return orFirstLine ? heading(lines[0].text) : nil
    }

    /// The height most of the text has: headings are short, so every line counts by its length.
    private static func ordinaryHeight(_ lines: [Line]) -> Double {
        let sorted = lines.sorted { $0.height < $1.height }
        let half = sorted.reduce(0) { $0 + $1.text.count } / 2
        var seen = 0
        for line in sorted {
            seen += line.text.count
            if seen > half { return line.height }
        }
        return sorted[sorted.count - 1].height
    }

    /// The first line of a text without sizes, when it's a heading and not the start of a sentence or a letter.
    static func heading(_ line: String) -> String? {
        let text = line.trimmingCharacters(in: .whitespaces)
        guard let last = text.last, !".,;:!?{}<>=".contains(last) || text.hasPrefix("#"),
              !["{", "[", "<", "//", "/*", "#!", "--", "%", "@", "$"].contains(where: { text.hasPrefix($0) }) else { return nil }
        guard let title = clean(text), title.count <= 70, title.split(separator: " ").count <= 10 else { return nil }
        // "dear Sir", "hallo Anna": how a letter starts isn't what it's about.
        let greetings: Set<String> = ["dear", "hi", "hello", "hey", "hallo", "liebe", "lieber", "sehr", "guten", "bonjour", "cher",
                                      "chère", "madame", "monsieur", "hola", "estimado", "estimada", "ciao", "gentile", "beste", "geachte"]
        let first = title.split(separator: " ").first.map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) } ?? ""
        guard !greetings.contains(first) else { return nil }
        // A heading starts with a capital or a number, or is in a script without capitals.
        guard let start = title.first(where: { $0.isLetter || $0.isNumber }), !start.isLowercase else { return nil }
        return title
    }

    // MARK: Tidying a title

    /// The title as it can stand in a file name, or nil when it says nothing.
    static func clean(_ raw: String) -> String? {
        var text = raw.components(separatedBy: .controlCharacters).joined(separator: " ")
        text = text.replacingOccurrences(of: #"[®™©℠]"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        // "Microsoft Word - Lease agreement.doc" is what Word's PDFs call themselves.
        text = text.replacingOccurrences(of: #"^microsoft (office )?(word|excel|powerpoint|publisher)\s*[-–:]\s*"#, with: "",
                                         options: [.regularExpression, .caseInsensitive])
        text = text.replacingOccurrences(of: #"\.(docx?|dotx?|pdf|pptx?|xlsx?|odt|ods|odp|rtf|txt|md|pages|key|numbers|indd|ai|psd|tex|dvi|html?)$"#,
                                         with: "", options: [.regularExpression, .caseInsensitive])
        if !text.contains(" ") { text = text.replacingOccurrences(of: "_", with: " ") }
        text = text.trimmingCharacters(in: edges)
        guard !text.isEmpty, !text.contains("@"), !text.contains("://"),
              text.range(of: #"\bwww\."#, options: [.regularExpression, .caseInsensitive]) == nil else { return nil }
        // Words, not dates, codes and page numbers.
        let visible = text.filter { !$0.isWhitespace }.count
        let letters = text.filter(\.isLetter).count
        guard letters >= 2, Double(letters) >= 0.55 * Double(visible), !Namer.saysLittle(text) else { return nil }
        guard !templates.contains(text.lowercased()) else { return nil }
        return shorten(text, to: maxLength)
    }

    private static let edges = CharacterSet(charactersIn: " \t.,;:-–—_|•·*#\"“”„‘’'«»‹›<>=~^\\/")

    /// Titles programs put in by themselves.
    private static let templates: Set<String> = [
        "powerpoint presentation", "powerpoint-präsentation", "présentation powerpoint", "presentación de powerpoint", "presentazione di powerpoint",
        "click to edit master title style", "click to add title", "title of the presentation", "your title here", "lorem ipsum",
        "created by scanner", "scanned document", "adobe photoshop pdf", "about blank", "google docs", "google sheets", "google slides",
    ]

    /// Cuts between words.
    static func shorten(_ text: String, to length: Int) -> String {
        guard text.count > length else { return text }
        let cut = text.prefix(length)
        let words = cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut
        return String(words).trimmingCharacters(in: edges)
    }

    // MARK: Lists of things

    /// "Date, Description, Amount" in the first row → "Table of Date, Description, Amount".
    static func table(columns: [String]) -> String? {
        let names = columns.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \t\r\n\"'\u{FEFF}")) }
            .filter { name in name.count <= 30 && name.filter(\.isLetter).count >= 2 && name.filter(\.isNumber).count <= 2 && !name.contains("@") }
        // The first row is a heading only when most of it is words.
        guard names.count >= 2, names.count * 2 >= columns.filter({ !$0.trimmingCharacters(in: .whitespaces).isEmpty }).count else { return nil }
        return "Table of " + names.prefix(3).joined(separator: ", ")
    }

    /// What a zip holds: the one folder or file in it, "24 pictures", or "Budget, Lease and 4 more".
    static func archive(paths: [String]) -> String? {
        var paths = paths.map { $0.hasPrefix("./") ? String($0.dropFirst(2)) : $0 }.filter { path in
            !path.isEmpty && !path.hasPrefix("__MACOSX/") && !path.hasPrefix("/")
                && !path.split(separator: "/").contains { $0.hasPrefix(".") }
        }
        // "files/files/…": a folder that says nothing is looked into, three deep at most.
        for _ in 0..<3 {
            guard let top = paths.first?.split(separator: "/").first.map(String.init),
                  paths.allSatisfy({ $0 == top || $0.hasPrefix(top + "/") }) else { break }
            let isFolder = paths.contains { $0.hasPrefix(top + "/") }
            if let name = clean(isFolder ? top : (top as NSString).deletingPathExtension) { return name }
            guard isFolder else { return nil }
            paths = paths.map { String($0.dropFirst(top.count + 1)) }.filter { !$0.isEmpty }
        }
        let files = paths.filter { !$0.hasSuffix("/") }
        guard files.count > 1 else { return nil }
        let kinds = Dictionary(grouping: files) { Classifier.kindFromType(FileFacts(url: URL(fileURLWithPath: "/" + $0))) }
        if files.count >= 3, let most = kinds.max(by: { $0.value.count < $1.value.count }), most.value.count * 5 >= files.count * 4,
           let word = plural(most.key) {
            return "\(files.count) \(word)"
        }
        var tops: [String] = []
        for path in paths {
            let isFolder = path.contains("/")
            guard let top = path.split(separator: "/").first.map(String.init) else { continue }
            let name = isFolder ? top : (top as NSString).deletingPathExtension
            if !tops.contains(name) { tops.append(name) }
        }
        let clear = tops.compactMap { clean($0) }.filter { $0.count <= 40 }
        guard let first = clear.first else { return nil }
        if tops.count == 1 { return first }
        guard clear.count >= 2 else { return "\(first) and \(tops.count - 1) more" }
        return tops.count == 2 ? "\(clear[0]) and \(clear[1])" : "\(clear[0]), \(clear[1]) and \(tops.count - 2) more"
    }

    private static func plural(_ kind: FileKind) -> String? {
        switch kind {
        case .photo, .image: "pictures"
        case .screenshot: "screenshots"
        case .video: "videos"
        case .audio: "audio files"
        case .document: "documents"
        case .spreadsheet: "spreadsheets"
        case .presentation: "presentations"
        case .ebook: "books"
        default: nil
        }
    }

    // MARK: Reading markup

    /// What the first pair of brackets in `pattern` matches.
    static func first(_ pattern: String, in text: String) -> String? { all(pattern, in: text, limit: 1).first }

    static func all(_ pattern: String, in text: String, limit: Int = 200) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators, .anchorsMatchLines])
        else { return [] }
        let ns = text as NSString
        var found: [String] = []
        regex.enumerateMatches(in: text, range: NSRange(location: 0, length: ns.length)) { match, _, stop in
            guard let match, match.numberOfRanges > 1, match.range(at: 1).location != NSNotFound else { return }
            found.append(ns.substring(with: match.range(at: 1)))
            if found.count >= limit { stop.pointee = true }
        }
        return found
    }

    /// Text without tags, and with "&amp;" and "&#39;" written out.
    static func unescape(_ xml: String) -> String {
        var text = xml.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
        for (code, character) in [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"), ("&nbsp;", " "), ("&ndash;", "–"),
                                  ("&mdash;", "—"), ("&rsquo;", "’"), ("&lsquo;", "‘"), ("&rdquo;", "”"), ("&ldquo;", "“"),
                                  ("&hellip;", "…"), ("&middot;", "·"), ("&szlig;", "ß")] {
            text = text.replacingOccurrences(of: code, with: character)
        }
        // "&eacute;" is an e and an accent.
        for (accent, mark) in [("acute", "\u{301}"), ("grave", "\u{300}"), ("circ", "\u{302}"), ("uml", "\u{308}"), ("tilde", "\u{303}"),
                               ("cedil", "\u{327}"), ("ring", "\u{30A}")] where text.contains(accent + ";") {
            text = text.replacingOccurrences(of: "&([A-Za-z])\(accent);", with: "$1\(mark)", options: .regularExpression)
        }
        text = text.precomposedStringWithCanonicalMapping
        for code in Set(all("&#(x?[0-9a-f]{1,6});", in: text)) {
            let number = code.lowercased().hasPrefix("x") ? UInt32(code.dropFirst(), radix: 16) : UInt32(code)
            if let number, let scalar = Unicode.Scalar(number) {
                text = text.replacingOccurrences(of: "&#\(code);", with: String(Character(scalar)))
            }
        }
        return text.replacingOccurrences(of: "&amp;", with: "&")
    }
}
