import Foundation
import UniformTypeIdentifiers
import CoreServices
import AVFoundation
import ImageIO

/// Looks inside a file for what it should be called. Only used for files whose name says nothing, and only with
/// what's in the file itself: everything is read on this Mac.
extension FileReader {
    /// The title written in a file, and who made it. Pages and pictures are handled where their text is read.
    static func titleInside(_ facts: FileFacts) -> (title: String?, author: String?) {
        let url = facts.url
        switch facts.fileExtension {
        case "pptx", "ppsx", "potx", "xlsx", "xlsm", "docx", "odp", "ods", "odt": return (officeTitle(url), nil)
        case "key", "numbers", "pages": return (iWorkTitle(url), nil)
        case "epub": return epubTitle(url)
        case "mobi", "azw3", "azw", "prc": return kindleTitle(url)
        case "csv": return (firstRow(prefix(url), separators: [",", ";", "\t"]).flatMap(TitleFinder.table), nil)
        case "tsv": return (firstRow(prefix(url), separators: ["\t"]).flatMap(TitleFinder.table), nil)
        case "html", "htm", "xhtml":
            return (TitleFinder.first("<title[^>]*>(.*?)</title>", in: prefix(url, 200_000)).flatMap { TitleFinder.clean(TitleFinder.unescape($0)) }, nil)
        case "zip": return (ZipReader(url: url).flatMap { TitleFinder.archive(paths: $0.entries.map(\.name)) }, nil)
        case "tar", "tgz", "gz": return (tarTitle(url), nil)
        case "ics", "vcs": return (calendarTitle(prefix(url, 500_000)), nil)
        case "vcf": return (contactTitle(prefix(url, 2_000_000)), nil)
        case "eml": return (mailTitle(prefix(url, 100_000)), nil)
        case "torrent": return (torrentTitle(url), nil)
        case "doc", "xls", "ppt", "rtf": return (spotlightTitle(url), nil)
        default: return (nil, nil)
        }
    }

    static func prefix(_ url: URL, _ count: Int = 64_000) -> String {
        String(decoding: prefixData(url, count), as: UTF8.self)
    }

    static func prefixData(_ url: URL, _ count: Int) -> Data {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return Data() }
        defer { try? handle.close() }
        return (try? handle.read(upToCount: count)) ?? Data()
    }

    /// The title macOS already noted for this file (Spotlight), for old formats Kipple can't open itself.
    static func spotlightTitle(_ url: URL) -> String? {
        guard let item = MDItemCreateWithURL(kCFAllocatorDefault, url as CFURL),
              let title = MDItemCopyAttribute(item, kMDItemTitle) as? String else { return nil }
        return TitleFinder.clean(title)
    }

    // MARK: Office

    static func officeTitle(_ url: URL) -> String? {
        guard let zip = ZipReader(url: url) else { return nil }
        let isOpenDocument = url.pathExtension.lowercased().hasPrefix("od")
        let properties = zip.text(isOpenDocument ? "meta.xml" : "docProps/core.xml") ?? ""
        let named = TitleFinder.first("<dc:title[^>]*>(.*?)</dc:title>", in: properties).flatMap { TitleFinder.clean(TitleFinder.unescape($0)) }
        switch url.pathExtension.lowercased() {
        case "pptx", "ppsx", "potx":
            // The first slide is what people see. The file's own title is often the one of the deck it was copied from.
            return zip.text("ppt/slides/slide1.xml").flatMap(slideTitle) ?? named
        case "xlsx", "xlsm":
            return named ?? sheetTitle(zip)
        case "odp":
            return zip.text("content.xml").flatMap { TitleFinder.first("<text:p[^>]*>(.*?)</text:p>", in: $0) }
                .flatMap { TitleFinder.clean(TitleFinder.unescape($0)) } ?? named
        default:
            return named
        }
    }

    static func slideTitle(_ xml: String) -> String? {
        let shapes = TitleFinder.all("<p:sp[ >](.*?)</p:sp>", in: xml, limit: 40)
        func text(_ shape: String) -> String? {
            // Words set in different styles are separate pieces of one line; a new paragraph is a new line.
            let lines = shape.replacingOccurrences(of: "<a:br", with: "<a:t> </a:t><a:br").components(separatedBy: "</a:p>").map { line in
                TitleFinder.all("<a:t>(.*?)</a:t>", in: line).map(TitleFinder.unescape).joined()
            }
            return TitleFinder.clean(lines.joined(separator: " "))
        }
        if let title = shapes.first(where: { TitleFinder.first("<p:ph[^>]*type=\"((?:ctrT|t)itle)\"", in: $0) != nil }).flatMap(text) {
            return title
        }
        return shapes.lazy.compactMap(text).first
    }

    /// A lone title in the first row, else the sheet's own name, else what the columns are called.
    static func sheetTitle(_ zip: ZipReader) -> String? {
        let row = firstCells(zip)
        if row.count == 1, let title = TitleFinder.clean(row[0]) { return title }
        let sheets = TitleFinder.all("<sheet [^>]*?name=\"([^\"]*)\"", in: zip.text("xl/workbook.xml") ?? "").map(TitleFinder.unescape)
        let ownName = "^(sheet|tabelle|feuil|hoja|foglio|blad|лист|ark|arkusz|planilha|taul|sayfa)\\s*\\d*$"
        if let name = sheets.first, name.range(of: ownName, options: [.regularExpression, .caseInsensitive]) == nil,
           let title = TitleFinder.clean(name) { return title }
        return TitleFinder.table(columns: row)
    }

    /// The texts in the first row of the first sheet that has any.
    private static func firstCells(_ zip: ZipReader) -> [String] {
        guard let sheet = zip.text("xl/worksheets/sheet1.xml"),
              let row = TitleFinder.all("<row [^>]*>(.*?)</row>", in: String(sheet.prefix(200_000)), limit: 5).first(where: { $0.contains("<v>") || $0.contains("<t") })
        else { return [] }
        let shared = row.contains("t=\"s\"")
            ? TitleFinder.all("<si>(.*?)</si>", in: String((zip.text("xl/sharedStrings.xml") ?? "").prefix(400_000)), limit: 2_000) : []
        return TitleFinder.all("(<c [^>]*>.*?</c>)", in: row, limit: 60).compactMap { cell in
            if cell.contains("t=\"s\"") {
                guard let index = TitleFinder.first("<v>(\\d+)</v>", in: cell).flatMap({ Int($0) }), shared.indices.contains(index) else { return nil }
                return TitleFinder.unescape(shared[index])
            }
            guard cell.contains("t=\"inlineStr\"") || cell.contains("t=\"str\"") else { return nil }
            return TitleFinder.unescape(cell)
        }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    /// Pages, Numbers and Keynote keep their text in Apple's own format, and a picture of the first page beside it.
    static func iWorkTitle(_ url: URL) -> String? {
        guard let picture = ZipReader(url: url)?.data("preview.jpg"),
              let source = CGImageSourceCreateWithData(picture as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return TitleFinder.title(in: readImage(image).lines)
    }

    // MARK: Books

    static func epubTitle(_ url: URL) -> (title: String?, author: String?) {
        guard let zip = ZipReader(url: url), let container = zip.text("META-INF/container.xml"),
              let path = TitleFinder.first("full-path=\"([^\"]+)\"", in: container), let book = zip.text(path) else { return (nil, nil) }
        func value(_ tag: String) -> String? {
            TitleFinder.first("<dc:\(tag)[^>]*>(.*?)</dc:\(tag)>", in: book).flatMap { TitleFinder.clean(TitleFinder.unescape($0)) }
        }
        return (value("title"), value("creator"))
    }

    /// Kindle books: a list of records, the first of which says where the title and the author are.
    static func kindleTitle(_ url: URL) -> (title: String?, author: String?) {
        let book = prefixData(url, 400_000)
        guard book.slice(60, 8) == Data("BOOKMOBI".utf8), let start = book.bigUInt32(78), book.slice(start + 16, 4) == Data("MOBI".utf8),
              let nameOffset = book.bigUInt32(start + 84), let nameLength = book.bigUInt32(start + 88), nameLength < 1_000,
              let name = book.slice(start + nameOffset, nameLength) else { return (nil, nil) }
        func text(_ data: Data) -> String? { String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252) }
        var author: String?
        if let flags = book.bigUInt32(start + 128), flags & 0x40 != 0, let headerLength = book.bigUInt32(start + 20),
           case let extra = start + 16 + headerLength, book.slice(extra, 4) == Data("EXTH".utf8), let count = book.bigUInt32(extra + 8) {
            var at = extra + 12
            for _ in 0..<min(count, 200) {
                guard let type = book.bigUInt32(at), let length = book.bigUInt32(at + 4), length >= 8 else { break }
                if type == 100 { author = book.slice(at + 8, length - 8).flatMap(text); break }
                at += length
            }
        }
        return (text(name).flatMap(TitleFinder.clean), author.flatMap(TitleFinder.clean))
    }

    // MARK: Archives

    /// .tar, .tar.gz and .tgz: the names in their first megabytes. A single .gz can carry its old name.
    static func tarTitle(_ url: URL) -> String? {
        let start = prefixData(url, 4_000_000)
        guard start.slice(0, 2) == Data([0x1F, 0x8B]) else { return TitleFinder.archive(paths: tarNames(start)) }
        guard let method = start.slice(2, 1)?.first, method == 8, let flags = start.slice(3, 1)?.first else { return nil }
        var at = 10
        if flags & 4 != 0 { at += 2 + (start.uint16(at) ?? 0) }
        var ownName: String?
        if flags & 8 != 0, at < start.count, let end = start[at...].firstIndex(of: 0) {
            ownName = String(data: start[at..<end], encoding: .utf8)
            at = end + 1
        }
        if flags & 16 != 0, at < start.count, let end = start[at...].firstIndex(of: 0) { at = end + 1 }
        if flags & 2 != 0 { at += 2 }
        guard at < start.count else { return nil }
        if let unpacked = ZipReader.inflate(Data(start[at...]), size: ZipReader.maxFile),
           let name = TitleFinder.archive(paths: tarNames(unpacked)) { return name }
        return ownName.flatMap { TitleFinder.clean((($0 as NSString).deletingPathExtension as NSString).lastPathComponent) }
    }

    static func tarNames(_ tar: Data) -> [String] {
        func text(_ offset: Int, _ count: Int) -> String {
            tar.slice(offset, count).map { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) } ?? ""
        }
        var names: [String] = []
        var at = 0
        while names.count < 2_000, tar.slice(at + 257, 5) == Data("ustar".utf8) {
            guard let size = Int(text(at + 124, 12).trimmingCharacters(in: .whitespaces), radix: 8), size >= 0, size < 1 << 40 else { break }
            let type = tar.slice(at + 156, 1)?.first
            // Files and folders only: the other records carry long names and owners.
            if type == 0 || type == UInt8(ascii: "0") || type == UInt8(ascii: "5") {
                let folder = text(at + 345, 155)
                let name = text(at, 100)
                if !name.isEmpty { names.append(folder.isEmpty ? name : folder + "/" + name) }
            }
            at += 512 + (size + 511) / 512 * 512
        }
        return names
    }

    // MARK: Calendar, contacts, mail, torrents

    static func calendarTitle(_ raw: String) -> String? {
        let text = unfolded(raw)
        let events = TitleFinder.all("^SUMMARY[^:\n]*:([^\n]*)", in: text)
        guard events.count == 1 else {
            return TitleFinder.first("^X-WR-CALNAME[^:\n]*:([^\n]*)", in: text).flatMap { TitleFinder.clean(plainValue($0)) }
        }
        guard let title = TitleFinder.clean(plainValue(events[0])) else { return nil }
        // The start of the event, not of the time zone's rules.
        let event = text.range(of: "BEGIN:VEVENT").map { String(text[$0.lowerBound...]) } ?? text
        guard let day = TitleFinder.first("^DTSTART[^:\n]*:(\\d{8})", in: event) else { return title }
        return "\(title) \(day.prefix(4))-\(day.dropFirst(4).prefix(2))-\(day.suffix(2))"
    }

    static func contactTitle(_ raw: String) -> String? {
        let names = TitleFinder.all("^FN[^:\n]*:([^\n]*)", in: unfolded(raw), limit: 20_000)
        if names.count > 1 { return "\(names.count) contacts" }
        return names.first.flatMap { TitleFinder.clean(plainValue($0)) }
    }

    /// Long lines are broken with a space at the start of the next one.
    private static func unfolded(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\n ", with: "").replacingOccurrences(of: "\n\t", with: "")
    }

    private static func plainValue(_ value: String) -> String {
        value.replacingOccurrences(of: "\\n", with: " ").replacingOccurrences(of: "\\N", with: " ")
            .replacingOccurrences(of: "\\,", with: ",").replacingOccurrences(of: "\\;", with: ";").replacingOccurrences(of: "\\\\", with: "\\")
    }

    static func mailTitle(_ raw: String) -> String? {
        let text = raw.replacingOccurrences(of: "\r\n", with: "\n")
        let head = text.range(of: "\n\n").map { String(text[..<$0.lowerBound]) } ?? text
        let joined = head.replacingOccurrences(of: #"\n[ \t]+"#, with: " ", options: .regularExpression)
        guard let subject = TitleFinder.first("^Subject:([^\n]*)", in: joined) else { return nil }
        return TitleFinder.clean(decodedHeader(subject))
    }

    /// "=?UTF-8?Q?Caf=C3=A9?=" → "Café". Only UTF-8, which nearly all mail uses; anything else gives no title.
    static func decodedHeader(_ header: String) -> String {
        guard header.contains("=?") else { return header }
        // The space between two encoded pieces isn't part of the text.
        var rest = header.replacingOccurrences(of: #"\?=\s+=\?"#, with: "?==?", options: .regularExpression)
        var out = ""
        while let start = rest.range(of: "=?"), let end = rest.range(of: #"=\?[^?]+\?[BbQq]\?[^?]*\?="#, options: .regularExpression),
              start.lowerBound == end.lowerBound {
            out += rest[..<start.lowerBound]
            let parts = rest[end].dropFirst(2).dropLast(2).split(separator: "?", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 3, parts[0].lowercased().hasPrefix("utf-8") else { return "" }
            if parts[1].uppercased() == "B" {
                out += Data(base64Encoded: parts[2]).map { String(decoding: $0, as: UTF8.self) } ?? ""
            } else {
                out += parts[2].replacingOccurrences(of: "%", with: "=25").replacingOccurrences(of: "_", with: " ")
                    .replacingOccurrences(of: "=", with: "%").removingPercentEncoding ?? ""
            }
            rest = String(rest[end.upperBound...])
        }
        return out + rest
    }

    static func torrentTitle(_ url: URL) -> String? {
        let data = prefixData(url, 4_000_000)
        guard let key = data.range(of: Data("4:name".utf8)),
              let colon = data[key.upperBound...].prefix(6).firstIndex(of: UInt8(ascii: ":")),
              let length = Int(String(decoding: data[key.upperBound..<colon], as: UTF8.self)), length > 0, length < 1_000,
              let name = data.slice(colon + 1, length) else { return nil }
        return TitleFinder.clean((String(decoding: name, as: UTF8.self) as NSString).deletingPathExtension)
    }

    /// The columns of the first line of a CSV, with "quoted, fields" kept whole.
    static func firstRow(_ text: String, separators: [Character]) -> [String]? {
        guard let line = text.split(whereSeparator: \.isNewline).first, !line.isEmpty,
              let separator = separators.max(by: { a, b in line.filter { $0 == a }.count < line.filter { $0 == b }.count }) else { return nil }
        var columns = [""], quoted = false
        for character in line.prefix(4_000) {
            if character == "\"" { quoted.toggle() }
            else if character == separator, !quoted { columns.append("") }
            else { columns[columns.count - 1].append(character) }
        }
        return columns
    }

    // MARK: Sound and video

    /// Title, artist and recording time of a sound or video file, and what's in the picture.
    static func readMedia(_ facts: FileFacts) async -> FileFacts {
        guard let type = facts.type, type.conforms(to: .audiovisualContent), Namer.saysLittle(facts.baseName) else { return facts }
        var facts = facts
        let asset = AVURLAsset(url: facts.url)
        for item in (try? await asset.load(.commonMetadata)) ?? [] {
            switch item.commonKey {
            case .commonKeyTitle?: facts.title = (try? await item.load(.stringValue)).flatMap(TitleFinder.clean)
            case .commonKeyArtist?: facts.author = (try? await item.load(.stringValue)).flatMap(TitleFinder.clean)
            default: break
            }
        }
        if let created = try? await asset.load(.creationDate) {
            facts.photoDate = try? await created.load(.dateValue)
        }
        if facts.title == nil, type.conforms(to: .movie) || type.conforms(to: .video) {
            let seconds = (try? await asset.load(.duration))?.seconds ?? 0
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 1_000, height: 1_000)
            // The first second is often black, or the floor.
            let moment = CMTime(seconds: seconds.isFinite ? min(3, seconds / 3) : 0, preferredTimescale: 600)
            if let frame = try? await generator.image(at: moment).image { facts.subject = PictureReader.subject(of: frame) }
        }
        return facts
    }
}
