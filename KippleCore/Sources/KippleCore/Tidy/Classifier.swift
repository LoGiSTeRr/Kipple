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

    /// Kinds whose total belongs in the name. A bank statement's or payslip's numbers are a balance or a salary:
    /// meaningless as a name, and private.
    var namesAmount: Bool { self == .invoice || self == .receipt }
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
    /// True when no date was written in the document and `date` is only when the file was saved.
    /// Such a date never goes into a name: it would pass the download day off as the invoice's date.
    public var dateIsGuess: Bool
    public var organization: String?
    public var amount: Money?
    public var reasons: [String]

    public init(kind: FileKind, confidence: Double, date: Date? = nil, organization: String? = nil,
                amount: Money? = nil, reasons: [String] = [], dateIsGuess: Bool = false) {
        self.kind = kind
        self.confidence = confidence
        self.date = date
        self.dateIsGuess = dateIsGuess
        self.organization = organization
        self.amount = amount
        self.reasons = reasons
    }

    /// "Invoice from Amazon · €42.10 · 14 Mar 2026"
    public var summary: String {
        var parts = [kind.label.prefix(1).uppercased() + kind.label.dropFirst()]
        if let organization { parts[0] += " from \(organization)" }
        if let amount { parts.append(amount.formatted) }
        if let date {
            let day = date.formatted(date: .abbreviated, time: .omitted)
            parts.append(dateIsGuess ? "saved " + day : day)
        }
        return parts.joined(separator: " · ")
    }
}

public enum Classifier {
    public static func insight(for facts: FileFacts, now: Date = Date()) -> Insight {
        let text = facts.text
        let lower = text.lowercased()
        let typeKind = kindFromType(facts)
        // A file Kipple can't identify is never filed away: it stays where it is, under its own name ("Not sure").
        var insight = Insight(kind: typeKind, confidence: typeKind == .other ? 0.3 : 0.9)
        if typeKind == .other { insight.reasons.append("Kipple doesn't know this kind of file") }

        // Paperwork: decide by what the text says.
        let canBePaperwork = typeKind == .document || typeKind == .image
        if canBePaperwork, !lower.isEmpty,
           let found = paperworkKind(lower, name: facts.baseName, hasTotal: totalAmount(in: text) != nil) {
            insight.kind = found.0
            insight.confidence = min(1, 0.45 + 0.2 * Double(found.1))
            insight.reasons.append("Mentions \(hitWords(lower, for: found.0).prefix(2).map { "\"\($0)\"" }.joined(separator: " and "))")
        } else if insight.kind == .document {
            insight.confidence = text.isEmpty ? 0.3 : 0.55
        }

        if insight.kind.isPaperwork {
            switch insight.kind {
            case .invoice, .receipt: insight.amount = amount(in: text)
            // Only a stated total: the largest number on a ticket or booking is often something else.
            case .ticket, .booking: insight.amount = totalAmount(in: text)
            // A statement's or payslip's numbers are balances and salaries, not a total worth showing.
            default: insight.amount = nil
            }
            insight.date = documentDate(in: text, now: now)
            insight.organization = organization(facts: facts, text: text)
            if insight.amount != nil { insight.reasons.append("Found a total") }
            if insight.organization != nil { insight.reasons.append("Found who it's from") }
        } else if insight.kind == .photo || insight.kind == .screenshot {
            insight.date = facts.photoDate ?? facts.created
        }
        if insight.date == nil, insight.kind.isPaperwork {
            insight.date = facts.created
            insight.dateIsGuess = facts.created != nil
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
        // Known to macOS, but nothing Kipple has a folder for: calendar invites, contacts, Windows programs, torrents, raw data.
        case "ics", "vcs", "vcf", "exe", "msi", "torrent", "bin", "dat": return .other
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

    /// Words that point to each kind of paperwork, in a few common languages. Matched as whole words only.
    /// Very common words ("education", "skills", "premium", "platform", "train", "seat") are left out on purpose:
    /// they turned newsletters and manuals into CVs, insurance papers and tickets.
    static let keywords: [(FileKind, [String])] = [
        (.invoice, ["invoice", "invoice number", "invoice no", "invoice date", "amount due", "bill to", "tax invoice",
                    "rechnung", "rechnungsnummer", "facture", "factura", "fattura", "factuur", "faktura", "fatura"]),
        (.receipt, ["receipt", "order confirmation", "thank you for your order", "thank you for your purchase", "total paid",
                    "payment received", "quittung", "kassenbon", "reçu", "recibo", "ricevuta", "kvitto", "kwitantie"]),
        (.bankStatement, ["account statement", "bank statement", "opening balance", "closing balance", "iban", "statement period",
                          "kontoauszug", "relevé de compte", "extracto bancario", "estratto conto", "rekeningafschrift"]),
        (.payslip, ["payslip", "pay slip", "gross pay", "net pay", "salary", "earnings statement", "lohnabrechnung",
                    "gehaltsabrechnung", "bulletin de paie", "fiche de paie", "nómina", "busta paga", "loonstrook"]),
        (.tax, ["tax return", "w-2", "1099", "hmrc", "internal revenue service", "tax assessment", "vat return",
                "steuerbescheid", "steuererklärung", "avis d'imposition", "declaración de la renta", "belastingaangifte"]),
        (.contract, ["agreement", "contract", "hereinafter", "the parties", "signed by", "vertrag", "contrat", "contrato",
                     "contratto", "overeenkomst"]),
        (.ticket, ["boarding pass", "e-ticket", "ticket number", "flight", "departure", "gate", "carriage", "bordkarte",
                   "carte d'embarquement", "tarjeta de embarque"]),
        (.booking, ["booking confirmation", "reservation", "check-in", "check-out", "itinerary", "hotel", "your stay",
                    "buchungsbestätigung", "confirmation de réservation"]),
        (.medical, ["patient", "diagnosis", "prescription", "lab results", "clinic", "dr. med", "befund", "ordonnance", "receta médica"]),
        (.insurance, ["insurance", "policy number", "policyholder", "claim number", "versicherung", "versicherungsnummer",
                      "assurance", "seguro", "assicurazione"]),
        (.cv, ["curriculum vitae", "résumé", "resume", "work experience", "employment history", "lebenslauf"]),
    ]

    /// Phrases specific enough to settle the kind on their own: they count as two hits.
    static let strongKeywords: Set<String> = [
        "invoice number", "invoice no", "invoice date", "tax invoice", "rechnungsnummer",
        "order confirmation",
        "account statement", "bank statement", "kontoauszug", "relevé de compte", "extracto bancario", "estratto conto",
        "rekeningafschrift",
        "payslip", "pay slip", "earnings statement", "lohnabrechnung", "gehaltsabrechnung", "bulletin de paie", "fiche de paie",
        "busta paga", "loonstrook",
        "tax return", "tax assessment", "vat return", "steuerbescheid", "steuererklärung", "avis d'imposition",
        "declaración de la renta", "belastingaangifte",
        "hereinafter",
        "boarding pass", "e-ticket", "bordkarte", "carte d'embarquement", "tarjeta de embarque",
        "booking confirmation", "buchungsbestätigung", "confirmation de réservation",
        "lab results",
        "policy number", "policyholder", "versicherungsnummer",
        "curriculum vitae", "lebenslauf",
    ]

    /// The kind of paperwork the text points to, and how strongly (2 or more).
    ///
    /// One ordinary word is never enough: "invoice" in a newsletter doesn't make it an invoice. Kipple needs two
    /// signals: two different keywords, a phrase only that kind uses ("boarding pass", "invoice number"), or one
    /// keyword backed by the file's name, by the document's heading ("INVOICE" on a line of its own), or, for
    /// invoices and receipts, by a total.
    static func paperworkKind(_ lower: String, name: String = "", hasTotal: Bool = false) -> (FileKind, Int)? {
        guard !lower.isEmpty else { return nil }
        let flat = collapsingWhitespace(lower)
        let headings = headingLines(lower)
        let nameLower = name.lowercased()
        var best: (FileKind, Int)?
        for (kind, words) in keywords {
            let hits = words.filter { containsWord($0, in: flat) }
            guard !hits.isEmpty else { continue }
            let strongHit = hits.contains { strongKeywords.contains($0) }
            // A ticket needs two signals in the text itself: "gate" or "flight" alone appear in plenty of other text.
            if kind == .ticket && !strongHit && hits.count < 2 { continue }
            var score = hits.reduce(0) { $0 + (strongKeywords.contains($1) ? 2 : 1) }
            if !nameLower.isEmpty && words.contains(where: { containsWord($0, in: nameLower) }) { score += 1 }
            if headings.contains(where: { line in hits.contains { containsWord($0, in: line) } }) { score += 1 }
            if hasTotal && (kind == .invoice || kind == .receipt) { score += 1 }
            guard score >= 2 else { continue }
            if let current = best, current.1 >= score { continue }
            best = (kind, score)
        }
        return best
    }

    static func hitWords(_ lower: String, for kind: FileKind) -> [String] {
        let flat = collapsingWhitespace(lower)
        return keywords.first { $0.0 == kind }?.1.filter { containsWord($0, in: flat) } ?? []
    }

    /// Whether `phrase` appears in `text` as whole words: "gate" is in "the gate", not in "navigate".
    /// Case-insensitive; letters and digits of every script count as word characters.
    static func containsWord(_ phrase: String, in text: String) -> Bool {
        guard !phrase.isEmpty, !text.isEmpty else { return false }
        var searchRange = text.startIndex..<text.endIndex
        while let found = text.range(of: phrase, options: [.caseInsensitive], range: searchRange) {
            let startsWord = found.lowerBound == text.startIndex || !isWordCharacter(text[text.index(before: found.lowerBound)])
            let endsWord = found.upperBound == text.endIndex || !isWordCharacter(text[found.upperBound])
            if startsWord && endsWord { return true }
            guard found.lowerBound < text.endIndex else { break }
            searchRange = text.index(after: found.lowerBound)..<text.endIndex
        }
        return false
    }

    static func isWordCharacter(_ c: Character) -> Bool { c.isLetter || c.isNumber }

    /// Line breaks and runs of spaces become one space, so "invoice\nnumber" still reads as "invoice number".
    static func collapsingWhitespace(_ s: String) -> String {
        s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    /// Short lines at the top of a document, where its heading is: "INVOICE", "Quittung", "Bank statement".
    static func headingLines(_ lower: String) -> [String] {
        let lines = lower.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.prefix(3).filter { line in line.split(whereSeparator: { $0.isWhitespace }).count <= 3 }
    }

    // MARK: Amount

    static let currencySymbols = ["€", "$", "£", "¥", "₹", "CHF", "USD", "EUR", "GBP", "CAD", "AUD", "SEK", "NOK", "DKK", "PLN"]

    /// The total: an amount on a line that says "total"/"amount due", else the largest amount.
    public static func amount(in text: String) -> Money? {
        let candidates = amountCandidates(in: text)
        if let total = candidates.filter(\.1).map(\.0).max(by: { $0.amount < $1.amount }) { return total }
        return candidates.map(\.0).max { $0.amount < $1.amount }
    }

    /// Only an amount on a line that says it's the total. Nil when no line does.
    static func totalAmount(in text: String) -> Money? {
        amountCandidates(in: text).filter(\.1).map(\.0).max(by: { $0.amount < $1.amount })
    }

    /// Every amount in the text, and whether its line says it's the total.
    static func amountCandidates(in text: String) -> [(Money, Bool)] {
        guard !text.isEmpty else { return [] }
        let lines = text.components(separatedBy: .newlines)
        let totalWords = ["total", "amount due", "balance due", "grand total", "gesamt", "summe", "montant", "importe", "to pay", "amount paid"]
        var candidates: [(Money, Bool)] = []
        for line in lines {
            let lowered = line.lowercased()
            let isTotal = totalWords.contains { lowered.contains($0) } && !lowered.contains("subtotal")
            for money in amounts(in: line) { candidates.append((money, isTotal)) }
        }
        return candidates
    }

    /// Compiled once: amounts are looked for on every line of every file, and compiling per line was most of the
    /// time Tidy spent outside OCR. NSRegularExpression is immutable and safe to share across threads.
    nonisolated(unsafe) static let amountPatterns: [NSRegularExpression] = {
        let symbols = currencySymbols.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
        let number = #"(\d{1,3}(?:[.,' ]\d{3})*(?:[.,]\d{2})|\d+(?:[.,]\d{2})?)"#
        return [
            "(\(symbols))\\s?\(number)",   // €42.10, CHF 1'250.00
            "\(number)\\s?(\(symbols))",   // 42,10 €
        ].compactMap { try? NSRegularExpression(pattern: $0) }
    }()

    static func amounts(in line: String) -> [Money] {
        var out: [Money] = []
        for (index, regex) in amountPatterns.enumerated() {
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

    /// Payment processors and selling platforms: they take the money for thousands of different sellers, so their
    /// name says nothing about who an invoice or receipt is from. Names that are only ever the processor.
    static let distinctiveProcessors: Set<String> = [
        "stripe", "paypal", "shopify", "myshopify", "whop", "gumroad", "lemonsqueezy", "fastspring", "onfastspring",
        "squareup", "transferwise", "revolut", "chargebee", "recurly", "braintree", "braintreegateway", "klarna", "adyen", "mollie",
    ]

    /// Processor names that are also ordinary words or other businesses' names: a processor only when nothing
    /// but a company suffix follows ("Apple Inc." yes, "Apple Store" no; "Wise Payments Ltd" yes, "Wise Owl Books" no).
    static let ambiguousProcessors: Set<String> = ["apple", "square", "wise", "paddle"]

    static let companySuffixes: Set<String> = [
        "inc", "ltd", "llc", "limited", "corp", "corporation", "co", "com", "company", "gmbh", "ag", "ab", "bv", "nv", "plc",
        "sa", "sarl", "sas", "srl", "pte", "pty", "europe", "uk", "us", "usa", "eu", "ireland", "international", "distribution",
        "services", "payments", "payment", "market", "technologies", "holdings",
    ]

    /// Stripe, PayPal, Shopify, Whop, Gumroad, Paddle, Lemon Squeezy, FastSpring, Square, Apple, Google Play, Wise, Revolut…
    static func isPaymentProcessor(_ name: String) -> Bool {
        let cleaned = String(name.lowercased().map { (c: Character) -> Character in c.isLetter || c.isNumber ? c : " " })
        let words = cleaned.split(separator: " ").map(String.init)
        guard let first = words.first else { return false }
        let rest = Array(words.dropFirst())
        if distinctiveProcessors.contains(first) { return true }
        if first == "google" { return rest.first.map { ["play", "pay", "payment", "payments"].contains($0) } ?? false }
        if first == "lemon" { return rest.first == "squeezy" }
        if ambiguousProcessors.contains(first) { return rest.allSatisfy { companySuffixes.contains($0) } }
        return false
    }

    static func organization(facts: FileFacts, text: String) -> String? {
        // A seller's own site names it; a payment processor's site doesn't (siteName gives nil for those),
        // so the document's text decides. If the text only names the processor, there's no sender.
        if let fromSite = facts.downloadedFrom.lazy.compactMap(siteName).first { return fromSite }
        let head = String(text.prefix(1_500))
        guard !head.isEmpty else { return nil }
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = head
        var found: String?
        tagger.enumerateTags(in: head.startIndex..<head.endIndex, unit: .word, scheme: .nameType,
                             options: [.omitWhitespace, .omitPunctuation, .joinNames]) { tag, range in
            if tag == .organizationName, let name = cleanedOrganization(String(head[range])), !isPaymentProcessor(name) {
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

    /// "https://www.amazon.de/gp/css/..." → "Amazon". Hosting sites and payment processors
    /// (pay.stripe.com, paypal.com, play.google.com…) return nil: they say nothing about the seller.
    static func siteName(_ urlString: String) -> String? {
        guard let host = URL(string: urlString)?.host?.lowercased() else { return nil }
        let labels = host.split(separator: ".").map(String.init).filter { !["www", "m", "app", "secure", "billing", "invoices"].contains($0) }
        guard labels.count >= 2 else { return nil }
        // Second-level name: "amazon" in amazon.co.uk, "stripe" in pay.stripe.com
        let twoPartTLDs: Set<String> = ["co", "com", "org", "net", "gov", "ac"]
        var name = labels[labels.count - 2]
        if twoPartTLDs.contains(name), labels.count >= 3 { name = labels[labels.count - 3] }
        if labels.contains(where: hostingDomains.contains) { return nil }
        if distinctiveProcessors.contains(name) || ambiguousProcessors.contains(name) { return nil }
        if name == "google", labels.contains(where: { ["play", "pay", "payments"].contains($0) }) { return nil }
        return brandNames[name] ?? name.prefix(1).uppercased() + name.dropFirst()
    }
}
