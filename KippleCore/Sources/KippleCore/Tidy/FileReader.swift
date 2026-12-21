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
    /// When a photo was taken (from the camera's own record).
    public var photoDate: Date?
    public var isScreenshot: Bool
    public var pageCount: Int?

    public init(url: URL, size: Int64 = 0, created: Date? = nil, modified: Date? = nil, downloadedFrom: [String] = [],
                text: String = "", photoDate: Date? = nil, isScreenshot: Bool = false, pageCount: Int? = nil) {
        self.url = url
        self.size = size
        self.created = created
        self.modified = modified
        self.downloadedFrom = downloadedFrom
        self.text = text
        self.photoDate = photoDate
        self.isScreenshot = isScreenshot
        self.pageCount = pageCount
    }

    public var fileExtension: String { url.pathExtension.lowercased() }
    public var baseName: String { url.deletingPathExtension().lastPathComponent }
    public var type: UTType? { UTType(filenameExtension: fileExtension) }
}

/// Reads files with Apple's on-device frameworks only (PDFKit, Vision, ImageIO).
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
        if type?.conforms(to: .pdf) == true {
            let (text, pages) = pdfText(url)
            facts.text = text
            facts.pageCount = pages
            // A scanned PDF has no text layer: read the first page as an image.
            if text.trimmingCharacters(in: .whitespacesAndNewlines).count < 20, let image = pdfFirstPageImage(url) {
                facts.text = recognizeText(in: image)
            }
        } else if type?.conforms(to: .image) == true {
            facts.photoDate = photoDate(url)
            // A giant image (a 300 MB TIFF, a panorama) is fully decoded just to shrink it: not worth it for a name.
            if facts.size <= 80_000_000, let image = loadImage(url, maxPixel: 2_000) {
                facts.text = recognizeText(in: image)
            }
        } else if let type, type.conforms(to: .plainText) || type.conforms(to: .commaSeparatedText) {
            facts.text = plainText(url)
        } else if let type, type.conforms(to: .rtf) || ["docx", "doc", "odt", "rtfd"].contains(facts.fileExtension) {
            facts.text = richText(url)
        }
        facts.text = String(facts.text.prefix(maxTextLength))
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

    static func pdfText(_ url: URL, maxPages: Int = 3) -> (String, Int?) {
        guard let document = PDFDocument(url: url) else { return ("", nil) }
        var text = ""
        for index in 0..<min(document.pageCount, maxPages) {
            text += (document.page(at: index)?.string ?? "") + "\n"
            if text.count > maxTextLength { break }
        }
        return (text, document.pageCount)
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
    public static func recognizeText(in image: CGImage) -> String {
        let languages = recognitionLanguages
        if let text = try? recognize(image, languages: languages) { return text }
        // If Vision refuses that language list, read the way it does by default rather than not at all.
        if !languages.isEmpty, let text = try? recognize(image, languages: []) { return text }
        return ""
    }

    static func recognize(_ image: CGImage, languages: [String]) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true   // macOS 13+; Kipple needs macOS 14
        if !languages.isEmpty { request.recognitionLanguages = languages }
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return lines.joined(separator: "\n")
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

    static func richText(_ url: URL) -> String {
        (try? NSAttributedString(url: url, options: [:], documentAttributes: nil))?.string ?? ""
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
