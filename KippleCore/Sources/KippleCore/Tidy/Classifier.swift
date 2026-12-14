import Foundation
import NaturalLanguage
import UniformTypeIdentifiers

/// What a file is, in words a person would use.
public enum FileKind: String, Codable, Sendable, CaseIterable {
    case invoice, receipt, bankStatement, payslip, tax, contract, ticket, booking, medical, insurance, cv
    case letter, document, presentation, spreadsheet
    case screenshot, photo, image, video, audio
    case installer, archive, ebook, other

    /// Folder it goes into when sorting.
    public var folderName: String {
        switch self {
        case .invoice: "Invoices"
        case .receipt: "Receipts"
        case .bankStatement: "Bank statements"
        case .payslip: "Payslips"
        case .tax: "Taxes"
        case .contract: "Contracts"
        case .ticket, .booking: "Travel"
        case .medical: "Health"
        case .insurance: "Insurance"
        case .cv: "CVs"
        case .letter, .document: "Documents"
        case .presentation: "Presentations"
        case .spreadsheet: "Spreadsheets"
        case .screenshot: "Screenshots"
        case .photo, .image: "Pictures"
        case .video: "Videos"
        case .audio: "Audio"
        case .installer: "Installers"
        case .archive: "Archives"
        case .ebook: "Books"
        case .other: "Other"
        }
    }

    /// Word used inside a new file name: "Amazon invoice €42.10 2026-03-14".
    public var label: String {
        switch self {
        case .invoice: "invoice"
        case .receipt: "receipt"
        case .bankStatement: "bank statement"
        case .payslip: "payslip"
        case .tax: "tax document"
        case .contract: "contract"
        case .ticket: "ticket"
        case .booking: "booking"
        case .medical: "medical letter"
        case .insurance: "insurance"
        case .cv: "CV"
        case .letter: "letter"
        case .document: "document"
        case .presentation: "presentation"
        case .spreadsheet: "spreadsheet"
        case .screenshot: "screenshot"
        case .photo: "photo"
        case .image: "image"
        case .video: "video"
        case .audio: "recording"
        case .installer: "installer"
        case .archive: "archive"
        case .ebook: "book"
        case .other: "file"
        }
    }

    /// Kinds whose names benefit from a sender, amount and date.
    var isPaperwork: Bool {
        [.invoice, .receipt, .bankStatement, .payslip, .tax, .contract, .ticket, .booking, .medical, .insurance].contains(self)
    }
}

public struct Money: Sendable, Equatable, Codable {
    public var amount: Decimal
    /// Symbol or code as printed: "€", "$", "CHF".
    public var currency: String

    public init(amount: Decimal, currency: String) {
        self.amount = amount
        self.currency = currency
    }

    /// "€42.10", "CHF 1,250.00"
    public var formatted: String {
        let number = NSDecimalNumber(decimal: amount).doubleValue
            .formatted(.number.precision(.fractionLength(2)).grouping(.automatic).locale(Locale(identifier: "en_US")))
        return currency.count == 1 ? currency + number : currency + " " + number
    }
}

/// What Kipple understood about a file, and why.
public struct Insight: Sendable, Equatable {
    public var kind: FileKind
    /// 0…1. Below 0.5 Kipple keeps the original name and says it's not sure.
    public var confidence: Double
    public var date: Date?
    public var organization: String?
    public var amount: Money?
    public var reasons: [String]

    public init(kind: FileKind, confidence: Double, date: Date? = nil, organization: String? = nil,
                amount: Money? = nil, reasons: [String] = []) {
        self.kind = kind
        self.confidence = confidence
        self.date = date
        self.organization = organization
        self.amount = amount
        self.reasons = reasons
    }

    /// "Invoice from Amazon · €42.10 · 14 Mar 2026"
    public var summary: String {
        var parts = [kind.label.prefix(1).uppercased() + kind.label.dropFirst()]
        if let organization { parts[0] += " from \(organization)" }
        if let amount { parts.append(amount.formatted) }
        if let date { parts.append(date.formatted(date: .abbreviated, time: .omitted)) }
        return parts.joined(separator: " · ")
    }
}

public enum Classifier {
    public static func insight(for facts: FileFacts, now: Date = Date()) -> Insight {
        let text = facts.text
        let lower = text.lowercased()
        var insight = Insight(kind: kindFromType(facts), confidence: 0.9)

        // Paperwork: decide by what the text says.
        if let (kind, hits) = paperworkKind(lower), (insight.kind == .document || insight.kind == .image || insight.kind == .other) {
            insight.kind = kind
            insight.confidence = min(1, 0.45 + 0.2 * Double(hits))
            insight.reasons.append("Mentions \(hitWords(lower, for: kind).prefix(2).map { "\"\($0)\"" }.joined(separator: " and "))")
        } else if insight.kind == .document {
            insight.confidence = text.isEmpty ? 0.3 : 0.55
        }

        if insight.kind.isPaperwork {
            insight.amount = amount(in: text)
            insight.date = documentDate(in: text, now: now)
            insight.organization = organization(facts: facts, text: text)
            if insight.amount != nil { insight.reasons.append("Found a total") }
            if insight.organization != nil { insight.reasons.append("Found who it's from") }
        } else if insight.kind == .photo || insight.kind == .screenshot {
            insight.date = facts.photoDate ?? facts.created
        }
        if insight.date == nil, insight.kind.isPaperwork {
            insight.date = facts.created
            insight.confidence -= 0.1
        }
        return insight
    }

    // MARK: Kind

    static func kindFromType(_ facts: FileFacts) -> FileKind {
        let ext = facts.fileExtension
        if facts.isScreenshot { return .screenshot }
        switch ext {
        case "dmg", "pkg", "mpkg": return .installer
        case "zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz": return .archive
        case "epub", "mobi", "azw3": return .ebook
        case "key", "ppt", "pptx", "odp": return .presentation
        case "numbers", "xls", "xlsx", "csv", "ods", "tsv": return .spreadsheet
        default: break
        }
        guard let type = facts.type else { return .other }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return .video }
        if type.conforms(to: .audio) { return .audio }
        if type.conforms(to: .image) { return facts.photoDate != nil ? .photo : .image }
        if type.conforms(to: .pdf) || type.conforms(to: .text) || type.conforms(to: .rtf)
            || ["doc", "docx", "pages", "odt"].contains(ext) {
            return .document
        }
        return .other
    }

    /// Words that point to each kind of paperwork, in a few common languages.
    static let keywords: [(FileKind, [String])] = [
        (.invoice, ["invoice", "invoice number", "invoice no", "amount due", "bill to", "rechnung", "facture", "factura", "fattura", "tax invoice"]),
        (.receipt, ["receipt", "order confirmation", "thank you for your order", "thank you for your purchase", "total paid", "payment received", "quittung", "reçu", "kassenbon"]),
        (.bankStatement, ["account statement", "bank statement", "opening balance", "closing balance", "iban", "statement period", "kontoauszug"]),
        (.payslip, ["payslip", "pay slip", "gross pay", "net pay", "salary", "lohnabrechnung", "earnings statement"]),
        (.tax, ["tax return", "w-2", "1099", "hmrc", "internal revenue service", "steuerbescheid", "tax assessment", "vat return"]),
        (.contract, ["agreement", "contract", "hereinafter", "the parties", "terms and conditions", "vertrag", "signed by"]),
        (.ticket, ["boarding pass", "gate", "seat", "flight", "e-ticket", "departure", "platform", "train"]),
        (.booking, ["booking confirmation", "reservation", "check-in", "check-out", "itinerary", "hotel", "your stay"]),
        (.medical, ["patient", "diagnosis", "prescription", "lab results", "clinic", "dr. med"]),
        (.insurance, ["policy number", "insurance", "premium", "policyholder", "claim number"]),
        (.cv, ["curriculum vitae", "resume", "work experience", "education", "skills"]),
    ]

    static func paperworkKind(_ lower: String) -> (FileKind, Int)? {
        guard !lower.isEmpty else { return nil }
        let scored = keywords.map { kind, words in (kind, words.filter { lower.contains($0) }.count) }
        guard let best = scored.max(by: { $0.1 < $1.1 }), best.1 > 0 else { return nil }
        // A ticket needs two signals: "gate" or "seat" alone appear in plenty of other text.
        if best.0 == .ticket && best.1 < 2 { return nil }
        return best
    }

    static func hitWords(_ lower: String, for kind: FileKind) -> [String] {
        keywords.first { $0.0 == kind }?.1.filter { lower.contains($0) } ?? []
    }

    // MARK: Amount

    static let currencySymbols = ["€", "$", "£", "¥", "₹", "CHF", "USD", "EUR", "GBP", "CAD", "AUD", "SEK", "NOK", "DKK", "PLN"]

    /// The total: an amount on a line that says "total"/"amount due", else the largest amount.
    public static func amount(in text: String) -> Money? {
        let lines = text.components(separatedBy: .newlines)
        let totalWords = ["total", "amount due", "balance due", "grand total", "gesamt", "summe", "montant", "importe", "to pay", "amount paid"]
        var candidates: [(Money, Bool)] = []
        for line in lines {
            let lowered = line.lowercased()
            let isTotal = totalWords.contains { lowered.contains($0) } && !lowered.contains("subtotal")
            for money in amounts(in: line) { candidates.append((money, isTotal)) }
        }
        if let total = candidates.filter(\.1).map(\.0).max(by: { $0.amount < $1.amount }) { return total }
        return candidates.map(\.0).max { $0.amount < $1.amount }
    }

    static func amounts(in line: String) -> [Money] {
        let symbols = currencySymbols.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
        let number = #"(\d{1,3}(?:[.,' ]\d{3})*(?:[.,]\d{2})|\d+(?:[.,]\d{2})?)"#
        let patterns = [
            "(\(symbols))\\s?\(number)",   // €42.10, CHF 1'250.00
            "\(number)\\s?(\(symbols))",   // 42,10 €
        ]
        var out: [Money] = []
        for (index, pattern) in patterns.enumerated() {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(line.startIndex..., in: line)
            for match in regex.matches(in: line, range: range) {
                guard let r1 = Range(match.range(at: 1), in: line), let r2 = Range(match.range(at: 2), in: line) else { continue }
                let (symbol, raw) = index == 0 ? (String(line[r1]), String(line[r2])) : (String(line[r2]), String(line[r1]))
                if let value = parseNumber(raw), value > 0 { out.append(Money(amount: value, currency: symbol)) }
            }
        }
        return out
    }

    /// "1,234.56", "1.234,56", "1'234.56", "42,10" → Decimal.
    static func parseNumber(_ raw: String) -> Decimal? {
        var s = raw.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "'", with: "")
        let lastComma = s.lastIndex(of: ","), lastDot = s.lastIndex(of: ".")
        if let c = lastComma, let d = lastDot {
            // Whichever comes last is the decimal separator.
            if c > d { s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".") }
            else { s = s.replacingOccurrences(of: ",", with: "") }
        } else if let c = lastComma {
            let decimals = s.distance(from: c, to: s.endIndex) - 1
            s = decimals == 2 ? s.replacingOccurrences(of: ",", with: ".") : s.replacingOccurrences(of: ",", with: "")
        } else if let d = lastDot {
            let decimals = s.distance(from: d, to: s.endIndex) - 1
            if decimals == 3 { s = s.replacingOccurrences(of: ".", with: "") }
        }
        return Decimal(string: s, locale: Locale(identifier: "en_US_POSIX"))
    }

    // MARK: Date

    /// The first plausible date written in the document (not in the future, not before 1990).
    static func documentDate(in text: String, now: Date) -> Date? {
        guard !text.isEmpty, let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return nil }
        let earliest = Date(timeIntervalSince1970: 631_152_000) // 1990-01-01
        let latest = now.addingTimeInterval(400 * 86_400)
        let head = String(text.prefix(3_000))
        for match in detector.matches(in: head, range: NSRange(head.startIndex..., in: head)) {
            guard let date = match.date, date > earliest, date < latest else { continue }
            // Only real dates: the text must show a year that matches. Phrases like "until 3" or "10:30"
            // are turned into today's date by NSDataDetector and must be ignored.
            let snippet = (head as NSString).substring(with: match.range)
            guard writtenYearMatches(snippet, date) else { continue }
            return date
        }
        return nil
    }

    static func writtenYearMatches(_ snippet: String, _ date: Date) -> Bool {
        let year = Calendar(identifier: .gregorian).component(.year, from: date)
        if snippet.range(of: #"\b(19|20)\d{2}\b"#, options: .regularExpression) != nil {
            return snippet.contains(String(year))
        }
        // Numeric dates with a two-digit year: 14.03.26, 03/14/26
        if snippet.range(of: #"\b\d{1,2}[./-]\d{1,2}[./-]\d{2}\b"#, options: .regularExpression) != nil {
            return snippet.hasSuffix(String(format: "%02d", year % 100))
        }
        return false
    }

    // MARK: Who it's from

    /// Known site names that don't capitalise simply.
    static let brandNames: [String: String] = [
        "paypal": "PayPal", "ebay": "eBay", "linkedin": "LinkedIn", "youtube": "YouTube", "github": "GitHub",
        "dhl": "DHL", "ups": "UPS", "fedex": "FedEx", "bahn": "Deutsche Bahn", "airbnb": "Airbnb", "uber": "Uber",
        "booking": "Booking.com", "easyjet": "easyJet", "ryanair": "Ryanair", "klm": "KLM", "hmrc": "HMRC", "irs": "IRS",
        "openai": "OpenAI", "icloud": "iCloud", "adobe": "Adobe", "amazon": "Amazon", "apple": "Apple", "google": "Google",
        "microsoft": "Microsoft", "stripe": "Stripe", "shopify": "Shopify", "netflix": "Netflix", "spotify": "Spotify",
    ]

    /// Sites that host other people's files: the domain says nothing about who sent it.
    static let hostingDomains: Set<String> = [
        "mail", "gmail", "googleusercontent", "outlook", "live", "office", "sharepoint", "dropbox", "dropboxusercontent",
        "drive", "docs", "wetransfer", "box", "icloud", "onedrive", "slack", "files", "cdn", "s3", "amazonaws",
        "cloudfront", "whatsapp", "telegram", "localhost",
    ]

    static func organization(facts: FileFacts, text: String) -> String? {
        if let fromSite = facts.downloadedFrom.lazy.compactMap(siteName).first { return fromSite }
        let head = String(text.prefix(1_500))
        guard !head.isEmpty else { return nil }
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = head
        var found: String?
        tagger.enumerateTags(in: head.startIndex..<head.endIndex, unit: .word, scheme: .nameType,
                             options: [.omitWhitespace, .omitPunctuation, .joinNames]) { tag, range in
            if tag == .organizationName, let name = cleanedOrganization(String(head[range])) {
                found = name
                return false
            }
            return true
        }
        return found
    }

    /// Words a document's heading is made of, never part of who sent it ("INVOICE", "Receipt", "Total due").
    static let documentWords: Set<String> = [
        "invoice", "invoices", "receipt", "receipts", "bill", "statement", "order", "orders", "total", "due", "tax",
        "date", "number", "no", "amount", "payment", "paid", "quote", "estimate", "ticket", "booking", "confirmation",
        "page", "subtotal", "vat", "from", "to", "the",
    ]

    /// The tagger sometimes calls a document's heading an organization: "INVOICE" or "INVOICE Northwind Hosting".
    /// Drop document words from the edges; nothing left means it wasn't a sender.
    static func cleanedOrganization(_ raw: String) -> String? {
        var words = raw.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let isDocWord = { (w: String) in documentWords.contains(w.lowercased().trimmingCharacters(in: .punctuationCharacters)) }
        while let first = words.first, isDocWord(first) { words.removeFirst() }
        while let last = words.last, isDocWord(last) { words.removeLast() }
        let name = words.joined(separator: " ")
        return name.count >= 2 && name.count <= 40 ? name : nil
    }

    /// "https://www.amazon.de/gp/css/..." → "Amazon". Hosting sites return nil.
    static func siteName(_ urlString: String) -> String? {
        guard let host = URL(string: urlString)?.host?.lowercased() else { return nil }
        let labels = host.split(separator: ".").map(String.init).filter { !["www", "m", "app", "secure", "billing", "invoices"].contains($0) }
        guard labels.count >= 2 else { return nil }
        // Second-level name: "amazon" in amazon.co.uk, "stripe" in pay.stripe.com
        let twoPartTLDs: Set<String> = ["co", "com", "org", "net", "gov", "ac"]
        var name = labels[labels.count - 2]
        if twoPartTLDs.contains(name), labels.count >= 3 { name = labels[labels.count - 3] }
        if labels.contains(where: hostingDomains.contains) { return nil }
        return brandNames[name] ?? name.prefix(1).uppercased() + name.dropFirst()
    }
}
