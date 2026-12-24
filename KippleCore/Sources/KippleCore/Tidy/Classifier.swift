import Foundation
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
        let canBePaperwork = typeKind == .document || typeKind == .image || typeKind == .photo
        let total = canBePaperwork ? TotalFinder.total(in: text, rows: facts.rows) : nil
        if canBePaperwork, !lower.isEmpty,
           let found = paperworkKind(lower, name: facts.baseName, hasTotal: total?.isStated == true),
           // A receipt photographed with a phone is a receipt. A holiday photo with a sign in it stays a photo.
           typeKind != .photo || (found.1 >= 3 && text.count >= 60) {
            insight.kind = found.0
            insight.confidence = min(1, 0.45 + 0.2 * Double(found.1))
            insight.reasons.append("Mentions \(hitWords(lower, for: found.0).prefix(2).map { "\"\($0)\"" }.joined(separator: " and "))")
        } else if insight.kind == .document {
            insight.confidence = text.isEmpty && facts.title == nil ? 0.3 : 0.55
        }

        if insight.kind.isPaperwork {
            switch insight.kind {
            case .invoice, .receipt: insight.amount = total?.money
            // Only a stated total: a single number on a ticket or booking is often something else.
            case .ticket, .booking: insight.amount = total?.isStated == true ? total?.money : nil
            // A statement's or payslip's numbers are balances and salaries, not a total worth showing.
            default: insight.amount = nil
            }
            insight.date = documentDate(in: facts.rows.isEmpty ? text : facts.rows, now: now)
            insight.organization = organization(facts: facts, text: text, kind: insight.kind)
            if insight.amount != nil { insight.reasons.append("Found a total") }
            if insight.organization != nil { insight.reasons.append("Found who it's from") }
        } else if insight.kind == .photo || insight.kind == .screenshot {
            insight.date = facts.photoDate ?? facts.created
        } else if insight.kind == .video || insight.kind == .audio {
            // Only the recorder's own time: a downloaded film was "created" when it was downloaded.
            insight.date = facts.photoDate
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
        case "dmg", "pkg", "mpkg", "xip": return .installer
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
        // German writes the kind of invoice as one word. They are listed, not matched by their ending: "Berechnung",
        // "Abrechnung" and "Kostenrechnung" (cost accounting) aren't invoices.
        (.invoice, ["invoice", "invoice number", "invoice no", "invoice #", "invoice date", "amount due", "bill to", "tax invoice",
                    "rechnung", "rechnungsnummer", "rechnungsnr", "rechnungs-nr", "rechnungsdatum", "rechnungsempfänger",
                    "rechnungsbetrag", "rechnungssumme", "handelsrechnung", "warenrechnung", "mietrechnung", "teilrechnung",
                    "schlussrechnung", "abschlagsrechnung", "sammelrechnung", "monatsrechnung", "stromrechnung", "gasrechnung",
                    "wasserrechnung", "telefonrechnung", "handyrechnung", "mobilfunkrechnung", "hotelrechnung", "arztrechnung",
                    "handwerkerrechnung", "beitragsrechnung", "honorarrechnung",
                    "facture", "date de facture", "numéro de facture", "n° de facture", "facture n°",
                    "factura", "número de factura", "fecha de factura", "fattura", "numero fattura", "data fattura",
                    "factuur", "factuurnummer", "factuurdatum", "faktura", "fatura"]),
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
        "invoice number", "invoice no", "invoice #", "invoice date", "tax invoice",
        "rechnungsnummer", "rechnungsnr", "rechnungs-nr", "rechnungsdatum", "date de facture", "numéro de facture", "n° de facture",
        "facture n°", "número de factura", "fecha de factura", "numero fattura", "data fattura", "factuurnummer", "factuurdatum",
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
        let joined = joiningSpacedLetters(lower)
        let flat = collapsingWhitespace(joined)
        let headings = headingLines(joined)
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
        let flat = collapsingWhitespace(joiningSpacedLetters(lower))
        return keywords.first { $0.0 == kind }?.1.filter { containsWord($0, in: flat) } ?? []
    }

    /// Whether `phrase` appears in `text` as whole words: "gate" is in "the gate", not in "navigate".
    /// Case-insensitive; letters and digits of every script count as word characters.
    static func containsWord(_ phrase: String, in text: String) -> Bool {
        guard !text.isEmpty, let last = phrase.last else { return false }
        // "invoice #" and "facture n°" are followed by their number straight away.
        let endsInSign = !isWordCharacter(last)
        var searchRange = text.startIndex..<text.endIndex
        while let found = text.range(of: phrase, options: [.caseInsensitive], range: searchRange) {
            let startsWord = found.lowerBound == text.startIndex || !isWordCharacter(text[text.index(before: found.lowerBound)])
            let endsWord = endsInSign || found.upperBound == text.endIndex || !isWordCharacter(text[found.upperBound])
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

    /// "R E C H N U N G" → "RECHNUNG": a heading set with a space between its letters. Five letters or more.
    static func joiningSpacedLetters(_ s: String) -> String {
        let text = NSMutableString(string: s)
        for match in spacedLetters.matches(in: s, range: NSRange(location: 0, length: text.length)).reversed() {
            text.replaceCharacters(in: match.range, with: text.substring(with: match.range).filter { !$0.isWhitespace })
        }
        return text as String
    }
    nonisolated(unsafe) private static let spacedLetters = NSRegularExpression.fixed(
        "(?<![\\p{L}\\p{N}])(?:\\p{L}[ \\t\\x{00A0}]){4,}\\p{L}(?![\\p{L}\\p{N}])")

    /// Short lines at the top of a document, where its heading is: "INVOICE", "Quittung", "Bank statement".
    static func headingLines(_ lower: String) -> [String] {
        let lines = lower.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.prefix(3).filter { line in line.split(whereSeparator: { $0.isWhitespace }).count <= 3 }
    }

    // MARK: Amount

    /// The document's total, or nil when nothing shows which amount that is. See `TotalFinder`.
    public static func amount(in text: String) -> Money? { TotalFinder.total(in: text)?.money }

    /// "1,234.56", "1.234,56", "1'234.56", "42,10" → Decimal.
    static func parseNumber(_ raw: String) -> Decimal? {
        var s = raw.filter { !" '’\u{00A0}\u{202F}".contains($0) }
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

    /// The day the document carries, not in the future and not before 1990. See `DateFinder`.
    static func documentDate(in text: String, now: Date) -> Date? { DateFinder.date(in: text, now: now) }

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

    static func organization(facts: FileFacts, text: String, kind: FileKind = .invoice) -> String? {
        // A seller's own site names it; a payment processor's site doesn't (siteName gives nil for those),
        // so the document's text decides. If the text only names the processor, there's no sender.
        if let fromSite = facts.downloadedFrom.lazy.compactMap(siteName).first { return fromSite }
        return SenderFinder.sender(in: text, kind: kind)
    }

    /// Words a document's heading is made of, never part of who sent it ("INVOICE", "Receipt", "Total due").
    static let documentWords: Set<String> = [
        "invoice", "invoices", "receipt", "receipts", "bill", "statement", "order", "orders", "total", "due", "tax",
        "date", "number", "no", "amount", "payment", "paid", "quote", "estimate", "ticket", "booking", "confirmation",
        "page", "subtotal", "vat", "from", "to", "the", "original", "copy", "duplicate", "retail", "commercial", "proforma",
        "customer", "account", "summary", "details", "agreement", "contract", "payslip", "salary", "letter", "form", "user", "manual",
        "guide", "policy", "certificate", "report", "e-ticket", "boarding", "welcome", "hello", "dear", "thank", "thanks",
        "name", "address", "guest", "your", "our", "my", "this", "an", "passenger", "employee", "period", "terms", "conditions",
        "rechnung", "rechnungen", "rechnungsnr", "rechnungsdatum", "quittung", "lieferschein", "angebot", "gutschrift", "mahnung", "seite",
        "kopie", "kunde", "kunden", "factuur", "factuurnummer", "factuuradres", "kwitantie", "bon", "facture", "factures", "avoir", "reçu",
        "devis", "factura", "recibo", "fattura", "ricevuta", "fatura", "faktura", "kvitto",
    ]

    /// The tagger sometimes calls a document's heading an organization: "INVOICE" or "INVOICE Northwind Hosting".
    /// Drop document words from the edges; nothing left means it wasn't a sender.
    static func cleanedOrganization(_ raw: String, maxLength: Int = 40) -> String? {
        var words = raw.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let isDocWord = { (w: String) in documentWords.contains(w.lowercased().trimmingCharacters(in: .punctuationCharacters)) }
        while let first = words.first, isDocWord(first) { words.removeFirst() }
        while let last = words.last, isDocWord(last) { words.removeLast() }
        let name = words.joined(separator: " ")
        return name.count >= 2 && name.count <= maxLength ? name : nil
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
