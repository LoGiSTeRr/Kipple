import Foundation
import UniformTypeIdentifiers
import PDFKit
import AppKit
import Vision
import ImageIO
import Darwin

/// What Kipple learned about one file. Everything is read on this Mac; nothing leaves it.
public struct FileFacts: Sendable, Equatable {
    public var url: URL
    public var size: Int64
    public var created: Date?
    public var modified: Date?
    /// Websites it was downloaded from (macOS remembers this for downloads).
    public var downloadedFrom: [String]
    /// Text read from inside the file: PDF text, or text recognised in a scan or photo.
    public var text: String
    /// The same text row by row, as it stands on the page: "Total" and its amount share a line even when the file
    /// stores them far apart. Empty when the file has no pages (plain text, Word).
    public var rows: String
    /// When a photo or video was taken, or a sound recorded (from the camera's or recorder's own record).
    public var photoDate: Date?
    public var isScreenshot: Bool
    public var pageCount: Int?
    /// What the file calls itself: a page's heading, a song's or book's title, the folder in a zip.
    /// Only looked for when the file's name says nothing.
    public var title: String?
    /// Who made a song, recording or book.
    public var author: String?
    /// What a photo, picture or video shows: "Beach", "Dog". Only looked for when the file's name says nothing.
    public var subject: String?

    public init(url: URL, size: Int64 = 0, created: Date? = nil, modified: Date? = nil, downloadedFrom: [String] = [],
                text: String = "", rows: String = "", photoDate: Date? = nil, isScreenshot: Bool = false, pageCount: Int? = nil,
                title: String? = nil, author: String? = nil, subject: String? = nil) {
        self.url = url
        self.size = size
        self.created = created
        self.modified = modified
        self.downloadedFrom = downloadedFrom
        self.text = text
        self.rows = rows
        self.photoDate = photoDate
        self.isScreenshot = isScreenshot
        self.pageCount = pageCount
        self.title = title
        self.author = author
        self.subject = subject
    }

    public var fileExtension: String { url.pathExtension.lowercased() }
    public var baseName: String { url.deletingPathExtension().lastPathComponent }
    public var type: UTType? { UTType(filenameExtension: fileExtension) }
}

/// Reads files with Apple's on-device frameworks only (PDFKit, Vision, ImageIO, AVFoundation).
public enum FileReader {
    /// How much text to keep per file. Enough to find dates, totals and names.
    static let maxTextLength = 6_000

    public static func facts(for url: URL, readContents: Bool = true) -> FileFacts {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .creationDateKey, .contentModificationDateKey])
        var facts = FileFacts(
            url: url,
            size: Int64(values?.fileSize ?? 0),
            created: values?.creationDate,
            modified: values?.contentModificationDate,
            downloadedFrom: whereFroms(url),
            isScreenshot: isScreenshot(url)
        )
        guard readContents else { return facts }

        let type = facts.type
        let needsName = Namer.saysLittle(facts.baseName)
        if type?.conforms(to: .pdf) == true {
            let pdf = pdfText(url)
            var lines = pdf.lines
            facts.text = pdf.text
            facts.rows = pdf.rows
            facts.pageCount = pdf.pages
            // A scanned PDF has no text layer: read the first page as an image.
            if pdf.text.trimmingCharacters(in: .whitespacesAndNewlines).count < 20, let image = pdfFirstPageImage(url) {
                let read = readImage(image)
                facts.text = read.text
                facts.rows = read.rows
                lines = read.lines
            }
            if needsName { facts.title = pdfTitle(pdf.ownTitle, text: facts.text) ?? TitleFinder.title(in: lines) }
        } else if type?.conforms(to: .image) == true {
            facts.photoDate = photoDate(url)
            // A giant image (a 300 MB TIFF, a panorama) is fully decoded just to shrink it: not worth it for a name.
            if facts.size <= 80_000_000, let image = loadImage(url, maxPixel: 2_000) {
                let read = readImage(image)
                facts.text = read.text
                facts.rows = read.rows
                if facts.isScreenshot {
                    // A screenshot is full of text: only a line clearly larger than the rest says what it shows.
                    if needsName { facts.title = TitleFinder.title(in: read.lines, standsOut: 1.35, orFirstLine: false) }
                } else if needsName {
                    facts.subject = PictureReader.subject(of: image)
                    // A poster or a slide with a page of text: its heading says more. The few words on a plane or a pizza
                    // box don't: that picture is a plane.
                    if read.text.count >= 120 || facts.subject == nil { facts.title = TitleFinder.title(in: read.lines, orFirstLine: false) }
                }
            }
        } else if let type, type.conforms(to: .plainText) || type.conforms(to: .commaSeparatedText) {
            facts.text = plainText(url)
            // Notes start with a heading. Program code and data don't.
            if needsName, ["txt", "text", "md", "markdown", ""].contains(facts.fileExtension) {
                facts.title = facts.text.split(whereSeparator: \.isNewline).lazy.map(String.init)
                    .first { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.flatMap(TitleFinder.heading)
            }
        } else if let type, type.conforms(to: .rtf) || ["docx", "doc", "odt", "rtfd"].contains(facts.fileExtension) {
            let (text, lines) = richText(url)
            facts.text = text
            if needsName { facts.title = TitleFinder.title(in: lines) }
        }
        if needsName, facts.title == nil {
            (facts.title, facts.author) = titleInside(facts)
        }
        facts.text = String(facts.text.prefix(maxTextLength))
        facts.rows = String(facts.rows.prefix(maxTextLength * 2))
        return facts
    }

    // MARK: Metadata

    /// `com.apple.metadata:kMDItemWhereFroms`: a binary plist array of URLs, set by browsers and Mail.
    public static func whereFroms(_ url: URL) -> [String] {
        guard let data = xattr(url, "com.apple.metadata:kMDItemWhereFroms"),
              let list = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String] else { return [] }
        return list.filter { !$0.isEmpty }
    }

    static func isScreenshot(_ url: URL) -> Bool {
        if let data = xattr(url, "com.apple.metadata:kMDItemIsScreenCapture"),
           let value = try? PropertyListSerialization.propertyList(from: data, format: nil) as? Bool, value {
            return true
        }
        let name = url.lastPathComponent.lowercased()
        return ["screenshot ", "screen shot ", "cleanshot ", "screenshot_", "bildschirmfoto ", "capture d’écran "]
            .contains { name.hasPrefix($0) }
            // A name Kipple gave: "Flight status screenshot 2026-11-13 at 10.15.02.png"
            || name.range(of: #" screenshot \d{4}-\d{2}-\d{2}"#, options: .regularExpression) != nil
    }

    static func xattr(_ url: URL, _ name: String) -> Data? {
        url.withUnsafeFileSystemRepresentation { path -> Data? in
            guard let path else { return nil }
            let length = getxattr(path, name, nil, 0, 0, XATTR_NOFOLLOW)
            guard length > 0 else { return nil }
            var data = Data(count: length)
            let read = data.withUnsafeMutableBytes { getxattr(path, name, $0.baseAddress, length, 0, XATTR_NOFOLLOW) }
            return read == length ? data : nil
        }
    }

    // MARK: Text

    struct PDFText {
        var text = "", rows = ""
        /// The first page's lines from top to bottom, with the height of their letters.
        var lines: [TitleFinder.Line] = []
        var pages: Int?
        /// The title in the PDF's own properties, true or not.
        var ownTitle: String?
    }

    static func pdfText(_ url: URL, maxPages: Int = 3) -> PDFText {
        guard let document = PDFDocument(url: url) else { return PDFText() }
        var pdf = PDFText(pages: document.pageCount, ownTitle: document.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String)
        for index in 0..<min(document.pageCount, maxPages) {
            guard let page = document.page(at: index) else { continue }
            pdf.text += (page.string ?? "") + "\n"
            let pieces = pagePieces(page)
            pdf.rows += joinRows(pieces) + "\n"
            if index == 0 {
                pdf.lines = pieces.sorted { $0.frame.midY > $1.frame.midY }.map { TitleFinder.Line($0.text, $0.frame.height) }
                // A page stored sideways: its text without sizes.
                if pieces.isEmpty { pdf.lines = pdf.text.split(whereSeparator: \.isNewline).map { TitleFinder.Line(String($0), 1) } }
            }
            if pdf.text.count > maxTextLength { break }
        }
        return pdf
    }

    /// The page's text line by line, with where each line stands. Joined with `joinRows` it's in the order a person
    /// reads it: row by row, left to right.
    static func pagePieces(_ page: PDFPage) -> [(text: String, frame: CGRect)] {
        // On a page stored sideways, "same height" would mean "same column". The plain text has to do there.
        guard page.rotation == 0, let everything = page.selection(for: page.bounds(for: .mediaBox)) else { return [] }
        return everything.selectionsByLine().compactMap { line in
            line.string.map { (text: $0, frame: line.bounds(for: page)) }
        }
    }

    /// A PDF's own title is often left over from a template or another document: it counts when the pages say it too.
    static func pdfTitle(_ raw: String?, text: String) -> String? {
        guard let title = raw.flatMap(TitleFinder.clean) else { return nil }
        let words = title.lowercased().split(whereSeparator: { !($0.isLetter || $0.isNumber) }).filter { $0.count >= 3 }
        let page = text.lowercased()
        let found = words.filter { page.contains($0) }.count
        return !words.isEmpty && found * 3 >= words.count * 2 ? title : nil
    }

    /// Pieces of text at the same height become one line, with a wide gap between them. Heights grow upwards.
    static func joinRows(_ pieces: [(text: String, frame: CGRect)]) -> String {
        var rows: [(middle: CGFloat, height: CGFloat, pieces: [(text: String, x: CGFloat)])] = []
        for piece in pieces.sorted(by: { $0.frame.midY > $1.frame.midY }) {
            let text = piece.text.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { continue }
            if let last = rows.last, abs(last.middle - piece.frame.midY) < 0.5 * min(last.height, piece.frame.height) {
                rows[rows.count - 1].pieces.append((text, piece.frame.minX))
            } else {
                rows.append((piece.frame.midY, piece.frame.height, [(text, piece.frame.minX)]))
            }
        }
        return rows.map { row in row.pieces.sorted { $0.x < $1.x }.map(\.text).joined(separator: "    ") }.joined(separator: "\n")
    }

    static func pdfFirstPageImage(_ url: URL) -> CGImage? {
        guard let page = PDFDocument(url: url)?.page(at: 0) else { return nil }
        let bounds = page.bounds(for: .mediaBox)
        let scale = min(2.0, 2_000 / max(bounds.width, bounds.height, 1))
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(origin: .zero, size: size))
        context.scaleBy(x: scale, y: scale)
        page.draw(with: .mediaBox, to: context)
        return context.makeImage()
    }

    static func loadImage(_ url: URL, maxPixel: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// On-device text recognition (Vision). Works offline on every Mac running macOS 14.
    /// Reads in the person's own languages first, then English, and lets Vision detect the language too,
    /// so a German, French or Japanese receipt isn't read as garbled English.
    public static func recognizeText(in image: CGImage) -> String { readImage(image).text }

    /// The text of a scan or photo, the same text row by row, and its lines from top to bottom.
    struct ReadImage {
        var text = "", rows = ""
        var lines: [TitleFinder.Line] = []
    }

    static func readImage(_ image: CGImage) -> ReadImage {
        let languages = recognitionLanguages
        if let read = try? recognize(image, languages: languages) { return read }
        // If Vision refuses that language list, read the way it does by default rather than not at all.
        if !languages.isEmpty, let read = try? recognize(image, languages: []) { return read }
        return ReadImage()
    }

    static func recognize(_ image: CGImage, languages: [String]) throws -> ReadImage {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true   // macOS 13+; Kipple needs macOS 14
        if !languages.isEmpty { request.recognitionLanguages = languages }
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])
        let read = (request.results ?? []).compactMap { line in
            line.topCandidates(1).first.map { (text: $0.string, line: line, isSure: $0.confidence >= 0.5) }
        }
        let width = CGFloat(image.width), height = CGFloat(image.height)
        // A page that lies at an angle: turn every line back by the tilt most of them share, so rows stay rows.
        let tilts = read.filter { $0.text.count >= 6 }.map { piece in
            atan2((piece.line.topRight.y - piece.line.topLeft.y) * height, (piece.line.topRight.x - piece.line.topLeft.x) * width)
        }.sorted()
        let tilt = tilts.isEmpty ? 0 : tilts[tilts.count / 2]
        let pieces = read.map { piece in
            let middle = CGPoint(x: (piece.line.topLeft.x + piece.line.bottomLeft.x) / 2 * width,
                                 y: (piece.line.topLeft.y + piece.line.bottomLeft.y) / 2 * height)
            let tall = hypot((piece.line.topLeft.x - piece.line.bottomLeft.x) * width, (piece.line.topLeft.y - piece.line.bottomLeft.y) * height)
            let x = middle.x * cos(tilt) + middle.y * sin(tilt), y = middle.y * cos(tilt) - middle.x * sin(tilt)
            return (text: piece.text, frame: CGRect(x: x, y: y - tall / 2, width: 1, height: tall), isSure: piece.isSure)
        }
        return ReadImage(
            text: read.map(\.text).joined(separator: "\n"),
            rows: joinRows(pieces.map { (text: $0.text, frame: $0.frame) }),
            // Lines Vision wasn't sure of never become a name.
            lines: pieces.filter(\.isSure).sorted { $0.frame.midY > $1.frame.midY }.map { TitleFinder.Line($0.text, $0.frame.height) })
    }

    /// The languages Vision reads in, worked out once: the Mac's preferred languages Vision supports, then English.
    static let recognitionLanguages: [String] = {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        let supported = (try? request.supportedRecognitionLanguages()) ?? []
        return chooseLanguages(preferred: Locale.preferredLanguages, supported: supported)
    }()

    /// ["de-CH", "zh-Hant-TW"] with Vision's ["en-US", "de-DE", "zh-Hans", "zh-Hant"] → ["de-DE", "zh-Hant", "en-US"].
    /// Only languages Vision lists are returned: an unsupported one would make the whole request fail.
    static func chooseLanguages(preferred: [String], supported: [String]) -> [String] {
        func code(_ identifier: String) -> String {
            String(identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? "").lowercased()
        }
        var out: [String] = []
        for wanted in preferred + ["en-US"] {
            let sameLanguage = supported.filter { code($0) == code(wanted) }
            guard let fallback = sameLanguage.first else { continue }
            let wantedLower = wanted.lowercased().replacingOccurrences(of: "_", with: "-")
            // "zh-Hant-TW" picks "zh-Hant", not the first Chinese listed.
            let pick = sameLanguage.first { wantedLower.hasPrefix($0.lowercased()) } ?? fallback
            if !out.contains(pick) { out.append(pick) }
        }
        return out
    }

    static func plainText(_ url: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        let data = (try? handle.read(upToCount: maxTextLength * 2)) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// The text of a Word or rich text file, and its first paragraphs with the size of their letters.
    static func richText(_ url: URL) -> (text: String, lines: [TitleFinder.Line]) {
        guard let document = try? NSAttributedString(url: url, options: [:], documentAttributes: nil) else { return ("", []) }
        let text = document.string as NSString
        var lines: [TitleFinder.Line] = []
        var at = 0
        while at < text.length, lines.count < 60 {
            let paragraph = text.paragraphRange(for: NSRange(location: at, length: 0))
            let words = text.substring(with: paragraph).trimmingCharacters(in: .whitespacesAndNewlines)
            if !words.isEmpty {
                let font = document.attribute(.font, at: paragraph.location, effectiveRange: nil) as? NSFont
                lines.append(TitleFinder.Line(words, Double(font?.pointSize ?? 12)))
            }
            at = max(paragraph.upperBound, at + 1)
        }
        return (document.string, lines)
    }

    // MARK: Photos

    static func photoDate(_ url: URL) -> Date? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let raw = exif[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: raw)
    }
}
