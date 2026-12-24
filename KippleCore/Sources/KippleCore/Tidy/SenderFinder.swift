import Foundation
import NaturalLanguage

/// Finds who a document is from: the shop, company, clinic or bank whose name belongs in the file's name.
///
/// A wrong sender is worse than none. Asking macOS for "the first organization in the text" named invoices after a
/// product in the list ("Microsoft"), the city, the person it was addressed to, or a country. So every name needs
/// evidence that it's the sender: its company number or tax number beside it, a label such as "Sold by", its own web
/// address in the text, or its place at the top of the page. A name right after "Bill to" is the customer.
enum SenderFinder {
    /// - Parameter kind: an account holder is the sender of an invoice, but the reader of a bank statement.
    static func sender(in text: String, kind: FileKind) -> String? {
        let lines = String(text.prefix(12_000)).components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !lines.isEmpty else { return nil }
        let sites = webNames(in: lines)
        let heads = letterheads(lines)
        let tagged = TaggedNames(heads.map(\.name).joined(separator: "\n"))
        var candidates: [String: Candidate] = [:]

        func add(_ name: String, _ points: Int, line: Int, atTop: Bool = false) {
            let key = normalized(name)
            // "4778C" is a French trade code ("APE : 4778C - SARL au capital de ..."), "3M" and "1&1" are companies.
            guard name.count >= 2, name.count <= 45, key.count >= 2, key.contains(where: \.isLetter),
                  key.filter(\.isLetter).count > 1 || key.filter(\.isNumber).count < 3,
                  !Classifier.isPaymentProcessor(name) else { return }
            candidates[key, default: Candidate(name: name, line: line)].note(points, atTop: atTop)
        }

        // 1. Companies, recognised by their legal form: "Coolblue B.V.", "Free SAS", "Pixel & Pine Ltd".
        for (i, line) in lines.enumerated() where !has(makerLine, line) {
            let ns = line as NSString
            for match in legalForm.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let name = nameBefore(ns.substring(to: match.range.location))
                guard !name.isEmpty else { continue }
                // "Rechnungsempfänger Meier GmbH" in one line: the label was taken for a part of the name.
                let role = startsWithBuyerWord(name) ? .buyer : roleOfName(lines, line: i, before: ns.range(of: name).location)
                var points = 2
                if role == .buyer {
                    points = -3
                } else {
                    if role == .seller { points += 3 }
                    if has(registration, line) { points += 2 } else if i + 1 < lines.count, has(registration, lines[i + 1]) { points += 1 }
                    if has(contact, line) { points += 1 }
                    if let place = heads.firstIndex(where: { $0.line == i }) { points += place == 0 ? 2 : 1 }
                }
                add(name, points, line: i)
            }
        }

        // 2. "Sold by: …", or a name right before its registered office.
        let labels = kind == .invoice || kind == .receipt ? [sellerLabel, holderLabel] : [sellerLabel]
        for (i, line) in lines.enumerated() {
            for label in labels + [beforeOffice] {
                guard let found = firstGroup(label, line) else { continue }
                let name = withoutLegalForm(cut(found, at: labelledNameEnd))
                if isName(name) { add(name, 3, line: i) }
            }
        }

        // 3. The top of the page.
        for (place, head) in heads.enumerated() {
            guard isName(head.name), !has(legalForm, head.name), !tagged.people.contains(normalized(head.name)),
                  !tagged.places.contains(normalized(head.name)) else { continue }
            if place > 0, roleOfName(lines, line: head.line, before: 0) == .buyer { continue }
            var points = place == 0 ? 2 : 1
            if isInstitution(head.name) { points += 2 } else if tagged.organizations.contains(normalized(head.name)), head.name.contains(where: \.isLowercase) { points += 1 }
            add(head.name, points, line: head.line, atTop: true)
        }

        // 4. A web address whose name is also written out: "www.westernpower.com" and "Western Power".
        for site in sites where !site.isMail {
            if let written = writtenOut(site.name, in: lines) { add(written, 3, line: .max) }
        }

        let addresses = sites.map(\.name).filter { $0.count >= 4 }
        let flat = lines.joined(separator: "\n")
        for (key, candidate) in candidates where candidate.best > 0 {
            if key.count >= 4, addresses.contains(where: { $0.contains(key) || key.contains($0) }) {
                candidates[key]!.bonus = 2
            } else if candidate.times == 1, !candidate.isOnlyAtTop, occurrences(of: candidate.name, in: flat) > 1 {
                candidates[key]!.bonus = 1
            }
        }
        let best = candidates.values.filter { $0.score >= 3 }.min { ($1.score, $0.line) < ($0.score, $1.line) }
        return best.map { tidied($0.name) }
    }

    private struct Candidate {
        var name: String
        var line: Int
        var best = Int.min
        /// How often it was found with some evidence.
        var times = 0
        var bonus = 0

        /// Nothing but its place speaks for it. A title is at the top too, and repeats on every page.
        var isOnlyAtTop = true

        mutating func note(_ points: Int, atTop: Bool) {
            best = max(best, points)
            if !atTop { isOnlyAtTop = false }
            if points > 0 { times += 1 }
        }

        var score: Int { best == .min ? 0 : best + min(2, max(0, times - 1)) + bonus }
    }

    // MARK: Words

    private static let buyerWords = [
        "bill to", "billed to", "billing address", "invoice to", "invoiced to", "ship to", "shipping address", "sold to", "deliver to",
        "delivery address", "delivered to", "customer", "client", "buyer", "guest name", "attn", "kunde", "kunden", "käufer",
        "leistungsempfänger", "rechnungsempfänger", "rechnungsadresse", "rechnung an", "lieferadresse", "warenempfänger", "empfänger",
        "factuuradres", "afleveradres", "klant", "adresse de livraison", "adresse de facturation", "facturé à", "destinataire",
        "acheteur", "destinatario", "cliente", "dirección de facturación", "faktureringsadress", "leveransadress", "kund", "tenant",
        "employee", "patient", "passenger", "policyholder",
    ]
    private static let sellerWords = [
        "sold by", "seller", "vendor", "supplier", "service provider", "from", "payable to", "in favor of", "in favour of", "issued by",
        "payment received by", "verkäufer", "rechnungssteller", "rechnungsersteller", "leistungserbringer", "zahlungsempfänger",
        "vendeur", "fournisseur", "émetteur", "vendedor", "proveedor", "emisor", "venditore", "fornitore", "leverancier", "verkoper", "employer", "landlord",
    ]
    private static let holderWords = [
        "account holder", "account name", "beneficiary", "kontoinhaber", "titulaire du compte", "titular de la cuenta", "intestatario",
        "t.n.v.", "tenaamstelling",
    ]

    private static func alternatives(_ list: [String]) -> String {
        list.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
    }

    nonisolated(unsafe) private static let roleWords = regex("(?<!\\w)(?:(\(alternatives(buyerWords)))|(\(alternatives(sellerWords))))(?!\\w)")
    nonisolated(unsafe) private static let sellerLabel = regex("(?<!\\w)(?:sold by|seller|vendor|supplier|service provider)\\s*:\\s*(.+)$")
    nonisolated(unsafe) private static let holderLabel = regex("(?<!\\w)(?:\(alternatives(holderWords)))\\s*:\\s*(.+)$")
    nonisolated(unsafe) private static let beforeOffice = NSRegularExpression.fixed(
        "^(\\p{Lu}[^:;,|\\d]{1,40}?)\\s*[-–—|•●·,]?\\s*(?i:siège social|registered office|registered in|sitz der gesellschaft|kvk)(?!\\w)")

    /// Numbers and words only the company that sends a paper prints about itself.
    nonisolated(unsafe) private static let registration = regex("ust\\.?-?\\s?id|steuernummer|steuer-nr|geschäftsführ|handelsregister|\\bhr\\s?[ab]\\b"
        + "|\\bh r? ?[ab] \\d|amtsgericht|\\bvat\\b|registered office|registered in|company (?:no|number|reg)|reg(?:istration)?\\.? no|\\bkvk\\b"
        + "|\\bbtw\\b|\\biban\\b|\\bsiret\\b|\\bsiren\\b|\\brcs\\b|\\btva\\b|au capital|siège social|p\\.?\\s?iva|\\bcif\\b|\\bnif\\b|\\bcvr\\b"
        + "|org\\.?\\s?nr|authori[sz]ed signatory|\\bgstin\\b|\\babn\\b|\\btax id\\b|\\bein\\b")
    nonisolated(unsafe) private static let contact = regex("www\\.|https?://|@|\\btel\\b|telefon|phone|fax|\\btél\\b")
    /// Who made the form or the software, not who sent the paper.
    nonisolated(unsafe) private static let makerLine = regex("copyright|©|powered by|created with|generated by|erstellt mit|stylesheet")

    nonisolated(unsafe) private static let legalForm = NSRegularExpression.fixed("(?<![\\w.&/-])(?:"
        + "GmbH\\s?&\\s?Co\\.?(?:\\s?KG(?:aA)?)?|gGmbH|G[Mm][Bb][Hh]|mbH|UG(?:\\s?\\(haftungsbeschränkt\\))?|KGaA|AG|KG|OHG|e\\.\\s?K\\.|e\\.\\s?V\\."
        + "|a\\.\\s?G\\.|SE|Pvt\\.?,?\\s?Ltd\\.?|Private\\sLimited|Pty\\.?\\s?Ltd\\.?|Pte\\.?\\s?Ltd\\.?|L[Tt][Dd]\\.?|Limited|LIMITED|LLP|PLC|plc|LLC"
        + "|L\\.L\\.C\\.|I[Nn][Cc]\\.?|Corp\\.?|Corporation|B\\.\\s?V\\.|BV|N\\.\\s?V\\.|NV|V\\.O\\.F\\.|VOF|S\\.A\\.S\\.?|SASU|SAS|S\\.?A\\.?R\\.?L\\.?"
        + "|S[aà]rl|EURL|SNC|S\\.A\\.|SA|S\\.?r\\.?l\\.?|S\\.p\\.A\\.|SpA|SRL|S\\.L\\.U?\\.?|SL|Lda\\.?|Ltda\\.?|AB|A/S|ApS|AS|Oyj?"
        + "|Sp\\.\\s?z\\s?o\\.\\s?o\\.|s\\.r\\.o\\.|a\\.s\\.|Kft\\.?)(?![\\w&/-])")

    /// Words that make a name at the top of a page a business or an institution.
    private static let institutions: Set<String> = [
        "bank", "sparkasse", "clinic", "clinique", "clínica", "hospital", "krankenhaus", "practice", "pharmacy", "apotheke", "pharmacie",
        "farmacia", "railway", "railways", "rail", "airlines", "airways", "university", "universität", "université", "universidad", "school",
        "college", "hotel", "insurance", "versicherungen", "assurance", "assurances", "energy", "power", "electric", "electricity",
        "telecom", "telekom", "mobile", "council", "stadtwerke", "hardware", "bakery", "bäckerei", "boulangerie", "cafe", "café", "coffee",
        "restaurant", "supermarket", "market", "store", "stores", "shop", "studio", "studios", "hosting", "services", "solutions", "group",
        "motors", "garage", "dental", "architects", "associates", "partners", "foundation", "museum", "theatre", "theater", "fitness",
        "gym", "library", "surgery", "physiotherapy", "florist", "books",
    ]
    private static let institutionEndings = ["bank", "klinik", "versicherung", "praxis", "betriebe", "vermietung"]

    /// Everyday mail providers, and tools and sites that print their own address on other people's papers.
    private static let otherSites: Set<String> = [
        "gmail", "googlemail", "outlook", "hotmail", "live", "yahoo", "icloud", "me", "gmx", "web", "mail", "aol", "proton", "protonmail",
        "t-online", "orange", "wanadoo", "laposte", "freenet", "posteo", "example", "localhost", "tcpdf", "adobe", "docusign", "fpdf", "w3",
        "microsoft", "google", "apple", "facebook", "instagram", "twitter", "linkedin", "youtube", "trustpilot", "europa",
    ]
    private static let joiners: Set<String> = ["&", "+", "and", "und", "et", "y", "e", "of", "de", "der", "des", "du", "la", "le", "les",
                                               "von", "van", "the", "for", "für", "-", "–"]

    // MARK: Reading a name

    private enum Role { case buyer, seller }

    /// The nearest label decides whose name it is: on the same line before it, else on one of the two lines above.
    private static func roleOfName(_ lines: [String], line: Int, before position: Int) -> Role? {
        func roles(_ s: String) -> [Role] {
            roleWords.matches(in: s, range: NSRange(location: 0, length: (s as NSString).length))
                .map { $0.range(at: 1).location != NSNotFound ? .buyer : .seller }
        }
        if position != NSNotFound, position > 0, let nearest = roles((lines[line] as NSString).substring(to: position)).last { return nearest }
        for above in stride(from: line - 1, through: max(0, line - 2), by: -1) {
            let found = roles(lines[above])
            if let role = lines[above].count < 90 ? found.first : found.last { return role }
        }
        return nil
    }

    private static func startsWithBuyerWord(_ name: String) -> Bool {
        let match = roleWords.firstMatch(in: name, options: .anchored, range: NSRange(location: 0, length: (name as NSString).length))
        return match.map { $0.range(at: 1).location != NSNotFound } ?? false
    }

    /// The name in front of a legal form: up to five words back, as long as they look like part of a name.
    private static func nameBefore(_ part: String) -> String {
        let words = part.split(whereSeparator: \.isWhitespace).map(String.init)
        guard let first = words.first else { return "" }
        var name: [String] = []
        let odd = CharacterSet(charactersIn: ":;()|•●·").union(.decimalDigits)
        if words.count <= 5, first.first?.isUppercase == true, !words.contains(where: { $0.rangeOfCharacter(from: odd) != nil }) {
            name = words
        } else {
            for word in words.reversed() {
                let joiner = joiners.contains(word.lowercased())
                guard name.count < 5, let start = word.first, let end = word.last, !":;()|•●·".contains(end),
                      joiner || start.isUppercase || (start.isNumber && word.contains(where: \.isLetter)) else { break }
                if end == "," && !name.isEmpty { break }
                name.insert(word, at: 0)
            }
        }
        while let word = name.first, joiners.contains(word.lowercased()) || isDocumentWord(word) { name.removeFirst() }
        while let word = name.last, joiners.contains(word.lowercased()) || isDocumentWord(word) { name.removeLast() }
        return name.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,.-–:"))
    }

    private static func isDocumentWord(_ word: String) -> Bool {
        let bare = word.lowercased().trimmingCharacters(in: .punctuationCharacters)
        return Classifier.documentWords.contains(bare) || bare.split(separator: "-").contains { Classifier.documentWords.contains(String($0)) }
    }

    /// The first three lines that aren't just a heading, a date or a number, cut before the address.
    static func letterheads(_ lines: [String]) -> [(line: Int, name: String)] {
        var out: [(line: Int, name: String)] = []
        for (i, line) in lines.prefix(8).enumerated() where out.count < 3 {
            let name = Classifier.cleanedOrganization(cut(line, at: nameEnd), maxLength: 80) ?? ""
            guard name.unicodeScalars.filter({ CharacterSet.letters.contains($0) }).count >= 2 else { continue }
            out.append((i, name))
        }
        return out
    }

    /// Up to the street, the dash or the next column.
    private static func cut(_ raw: String, at end: NSRegularExpression) -> String {
        let ns = raw as NSString
        let stop = end.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length))?.range.location ?? ns.length
        return ns.substring(to: stop).trimmingCharacters(in: CharacterSet(charactersIn: " \t.,:;-–"))
    }
    nonisolated(unsafe) private static let nameEnd = regex("\\s[-–—|•●·]\\s|,|\\s{3,}|\\s\\d")
    nonisolated(unsafe) private static let labelledNameEnd = regex("\\s[-–—|•●·]\\s|,|\\s{3,}|\\s\\d|\\s\\S+:")

    private static func withoutLegalForm(_ name: String) -> String {
        let ns = name as NSString
        guard let form = legalForm.firstMatch(in: name, range: NSRange(location: 0, length: ns.length)), form.range.location > 0 else { return name }
        return ns.substring(to: form.range.location).trimmingCharacters(in: CharacterSet(charactersIn: " .,-–"))
    }

    /// Up to five words that start with a capital, without numbers, addresses or words a document is made of.
    private static func isName(_ name: String) -> Bool {
        let words = name.split(whereSeparator: \.isWhitespace).map(String.init)
        guard let first = name.first, first.isUppercase || first.isNumber, (1...5).contains(words.count) else { return false }
        return !has(notInNames, name) && !words.contains(where: isDocumentWord) && !has(roleWords, name)
    }
    nonisolated(unsafe) private static let notInNames = regex("[\\d:@/]|\\w\\.\\w{2,}")

    /// "Harbour Bank" and "Volksbank" are, "Bank" on its own is what's left of "Bank statement".
    private static func isInstitution(_ name: String) -> Bool {
        guard name.contains(" ") || name.count > 8 else { return false }
        return name.lowercased().split(whereSeparator: { !$0.isLetter && $0 != "-" }).contains { word in
            institutions.contains(String(word)) || institutionEndings.contains { word.hasSuffix($0) }
        }
    }

    // MARK: Web addresses

    private struct Site { var name: String; var isMail: Bool }

    nonisolated(unsafe) private static let address = regex("(@)?((?:[a-z0-9-]+\\.)+(?:com|net|org|de|at|ch|fr|be|nl|es|it|pt|eu|uk|ie|io|co|in|us|ca|au|nz"
        + "|se|dk|no|fi|pl|cz|app|shop|store|info|biz|lu|dev))\\b")

    private static func webNames(in lines: [String]) -> [Site] {
        var out: [Site] = []
        for line in lines where !has(makerLine, line) {
            let ns = line as NSString
            for match in address.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let labels = ns.substring(with: match.range(at: 2)).lowercased().split(separator: ".").map(String.init).filter { $0 != "www" }
                guard labels.count >= 2 else { continue }
                var name = labels[labels.count - 2]
                if ["co", "com", "org", "net", "gov", "ac"].contains(name), labels.count >= 3 { name = labels[labels.count - 3] }
                let plain = normalized(name)
                guard plain.count >= 3, !otherSites.contains(name), !Classifier.hostingDomains.contains(name),
                      !Classifier.distinctiveProcessors.contains(name) else { continue }
                out.append(Site(name: plain, isMail: match.range(at: 1).location != NSNotFound))
            }
        }
        return out
    }

    /// "westernpower" → "Western Power", when the text has those words next to each other. Nil when it doesn't.
    private static func writtenOut(_ site: String, in lines: [String]) -> String? {
        for line in lines {
            let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
            for start in words.indices {
                guard words[start].first?.isLetter == true else { continue }
                var joined = ""
                for end in start..<min(start + 4, words.count) {
                    if words[end].contains(".") && end + 1 < words.count || words[end].contains("@") || words[end].contains("/") { break }
                    joined += normalized(words[end])
                    guard joined.count <= site.count else { break }
                    if joined == site {
                        let name = words[start...end].joined(separator: " ").trimmingCharacters(in: .punctuationCharacters)
                        return name.prefix(1).uppercased() + name.dropFirst()
                    }
                }
            }
        }
        return nil
    }

    // MARK: Helpers

    /// What macOS takes the names at the top of the page for. Only used to rule out people and places, and as a hint.
    private struct TaggedNames {
        var organizations: Set<String> = [], people: Set<String> = [], places: Set<String> = []

        init(_ text: String) {
            guard !text.isEmpty else { return }
            let tagger = NLTagger(tagSchemes: [.nameType])
            tagger.string = text
            tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .nameType,
                                 options: [.omitWhitespace, .omitPunctuation, .joinNames]) { tag, range in
                let name = normalized(String(text[range]))
                if tag == .organizationName { organizations.insert(name) }
                if tag == .personalName { people.insert(name) }
                if tag == .placeName { places.insert(name) }
                return true
            }
        }
    }

    /// Letters and digits only, without accents: "Coolblue B.V." and "coolblue bv" are one name.
    static func normalized(_ s: String) -> String {
        String(s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX")).filter { $0.isLetter || $0.isNumber })
    }

    /// "NETPRESSE" → "Netpresse"; "OYO" and "KLM" stay. Known brands get their own spelling.
    private static func tidied(_ name: String) -> String {
        if let brand = Classifier.brandNames[name.lowercased()] { return brand }
        guard !name.contains(where: \.isLowercase) else { return name }
        return name.split(separator: " ").map { word in
            word.split(separator: "-", omittingEmptySubsequences: false)
                .map { $0.count >= 5 ? String($0.prefix(1)) + $0.dropFirst().lowercased() : String($0) }.joined(separator: "-")
        }.joined(separator: " ")
    }

    private static func occurrences(of name: String, in text: String) -> Int {
        let pattern = "(?<!\\w)" + NSRegularExpression.escapedPattern(for: name) + "(?!\\w)"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return 0 }
        return regex.numberOfMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }

    private static func firstGroup(_ pattern: NSRegularExpression, _ line: String) -> String? {
        let ns = line as NSString
        guard let match = pattern.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
              match.range(at: 1).location != NSNotFound else { return nil }
        return ns.substring(with: match.range(at: 1))
    }

    private static func has(_ pattern: NSRegularExpression, _ line: String) -> Bool {
        pattern.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) != nil
    }

    private static func regex(_ pattern: String) -> NSRegularExpression { .fixed(pattern, options: [.caseInsensitive]) }
}

extension NSRegularExpression {
    /// For patterns written in the code and covered by tests: one that doesn't compile is a mistake in the code.
    static func fixed(_ pattern: String, options: Options = []) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: options)
    }
}
