import Foundation

/// Finds the total of an invoice or receipt: the amount a person would write on the file.
///
/// A wrong amount in a file's name is worse than none, so an amount needs evidence: a line that calls it the total,
/// two other amounts (net and tax) that add up to it, or being the only amount there is. "The largest number on the
/// page" is not evidence: it was often a share capital, an account limit or the day of a date ("EUR 05.03.2018").
/// Checked against 125 invoices that carry their real total as data: right on 15 before, on 92 with these rules.
enum TotalFinder {
    /// An amount printed somewhere on a line.
    struct Amount: Equatable {
        var cents: Int
        /// "€", "$", "CHF"… when it stands right next to the number.
        var currency: String?
        var hasDecimals: Bool
        var isNegative: Bool

        var value: Decimal { Decimal(cents) / 100 }
    }

    struct Total: Equatable {
        var money: Money
        /// A line calls it the total, or net and tax add up to it. False when it's only the single amount in the text.
        var isStated: Bool
    }

    // MARK: Amounts on a line

    /// "€" for "EUR", "₹" for "Rs.": the sign people know, when there is one.
    static func canonicalCurrency(_ printed: String) -> String {
        switch printed.lowercased() {
        case "€", "eur", "euro", "euros": "€"
        case "$", "usd": "$"
        case "£", "gbp": "£"
        case "₹", "inr", "rs", "rs.": "₹"
        default: printed.uppercased()
        }
    }

    // Compiled once: NSRegularExpression is immutable and safe to share across threads, and compiling for every line
    // of every file was most of the time Tidy spent outside text recognition.
    private static let codes = "CHF|USD|EUR|GBP|CAD|AUD|SEK|NOK|DKK|PLN|INR"

    nonisolated(unsafe) private static let currencyPattern = regex("€|\\$|£|¥|₹|(?<![A-Za-z])(?:\(codes)|Rs\\.?|euros?)(?![A-Za-z])")

    /// Group 1 is a number, group 2 a currency.
    /// Not a number: part of a date (05.03.2018, 12/08), a time (14:22), a percentage, a code (RE-2014, 25x4).
    nonisolated(unsafe) private static let tokenPattern: NSRegularExpression = {
        let before = "(?:(?<![\\w-])(?<!\\d[.,/:])(?<!\\s[.,])(?<!^[.,])|(?<=\(codes)|Rs|Rs\\.))"
        let grouped = "\\d{1,3}(?:[.,'’]\\d{3})+(?:[.,]\\d{2})?"
        // Thousands set apart by a space only count next to a currency: otherwise two columns read as one number.
        let spaced = "\\d{1,3}(?:[\\u00a0\\u202f ]\\d{3})+[.,]\\d{2}(?=\\s?(?:€|EUR|kr|zł|PLN|SEK|NOK|DKK|CHF))"
        let after = "(?![.,/:-]?\\d)(?!\\s?%)(?!(?!\(codes)|Rs|kr)[A-Za-z])"
        return regex("(\(before)(?:\(grouped)|\(spaced)|\\d+(?:[.,]\\d{2})?)\(after))|(\(currencyPattern.pattern))")
    }()

    static func amounts(in line: String) -> [Amount] {
        struct Token { var isNumber: Bool; var text: String; var range: NSRange }
        let ns = line as NSString
        let tokens = tokenPattern.matches(in: line, range: NSRange(location: 0, length: ns.length)).map {
            Token(isNumber: $0.range(at: 1).location != NSNotFound, text: ns.substring(with: $0.range), range: $0.range)
        }
        guard tokens.contains(where: \.isNumber) else { return [] }

        func touch(_ a: Token, _ b: Token) -> Bool {
            let start = NSMaxRange(a.range), length = b.range.location - start
            return length <= 2 && ns.substring(with: NSRange(location: start, length: max(0, length))).allSatisfy(\.isWhitespace)
        }
        func hasDecimals(_ i: Int) -> Bool {
            let t = Array(tokens[i].text)
            return t.count > 3 && (t[t.count - 3] == "." || t[t.count - 3] == ",")
        }

        // Which number each currency belongs to. In "2014 $4.11" it's the one with cents; in "€10,00 €12,00" and
        // "10,00 € 12,00 €" the first or last sign, with a number on one side only, shows how the line is written.
        let signs: [(sign: Int, left: Int?, right: Int?)] = tokens.indices.filter { !tokens[$0].isNumber }.map { i in
            let left = i > 0 && tokens[i - 1].isNumber && touch(tokens[i - 1], tokens[i]) ? i - 1 : nil
            let right = i + 1 < tokens.count && tokens[i + 1].isNumber && touch(tokens[i], tokens[i + 1]) ? i + 1 : nil
            return (i, left, right)
        }
        var numberComesFirst: Bool?
        for s in signs where numberComesFirst == nil {
            switch (s.left, s.right) {
            case let (l?, r?): if hasDecimals(l) != hasDecimals(r) { numberComesFirst = hasDecimals(l) }
            case (_?, nil): numberComesFirst = true
            case (nil, _?): numberComesFirst = false
            case (nil, nil): break
            }
        }
        var signOf: [Int: Int] = [:]
        for s in signs {
            var owner = s.left != nil && (s.right == nil || numberComesFirst == true) ? s.left : s.right
            if let l = s.left, let r = s.right, hasDecimals(l) != hasDecimals(r) { owner = hasDecimals(l) ? l : r }
            if let owner { signOf[owner] = s.sign }
        }

        var out: [Amount] = []
        for i in tokens.indices where tokens[i].isNumber {
            let sign = signOf[i]
            guard sign != nil || hasDecimals(i), let value = Classifier.parseNumber(tokens[i].text),
                  value > 0, value <= 10_000_000 else { continue }
            let start = min(tokens[i].range.location, sign.map { tokens[$0].range.location } ?? .max)
            let lead = ns.substring(to: start).trimmingCharacters(in: .whitespaces)
            out.append(Amount(cents: NSDecimalNumber(decimal: value * 100).intValue,
                              currency: sign.map { canonicalCurrency(tokens[$0].text) }, hasDecimals: hasDecimals(i),
                              isNegative: ["-", "−", "–"].contains { lead.hasSuffix($0) }))
        }
        return out
    }

    // MARK: Lines that name the total

    private static func words(_ list: [String]) -> NSRegularExpression {
        regex("(?<!\\w)(?:" + list.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|") + ")(?!\\w)")
    }

    nonisolated(unsafe) private static let strongWords = words([
        "grand total", "amount due", "balance due", "total due", "amount paid", "total paid", "total payable", "to pay",
        "zu zahlen", "zahlbetrag", "rechnungsbetrag", "endbetrag", "gesamtbetrag", "bruttobetrag", "bruttosumme", "gesamtsumme",
        "brutto", "inkl", "total ttc", "net à payer", "somme à payer", "solde à payer", "te betalen", "factuur totaal",
        "total a pagar", "importe total", "att betala", "do zapłaty",
    ])
    private static let weakList = ["total", "totale", "totaal", "razem", "gesamt", "summe", "montant", "importe", "summa"]
    nonisolated(unsafe) private static let weakWords = words(weakList)
    nonisolated(unsafe) private static let startsWithWeakWord = regex("^[\\s*:-]*(?:" + weakList.joined(separator: "|") + ")(?!\\w)")
    /// Part of the sum, or an amount before or after it.
    nonisolated(unsafe) private static let notTheTotal = regex("subtotal|sub-total|sub total|subtotaal|sous-total|zwischensumme|total ht"
        + "|excl|exkl|netto|net total|tax total|total tax|zuschläge|abschläge|rabatt|discount|savings|saved|anzahlung|deposit")
    nonisolated(unsafe) private static let taxWords = regex("(?<!\\w)(?:ust|mwst|umsatzsteuer|steuer\\w*|vat|tax|taxes|btw|tva|iva|moms|gst)(?!\\w)")
    nonisolated(unsafe) private static let includingWords = regex("incl|inkl|ttc|compris|inclus|brutto")
    /// What was handed over and what came back: "Cash 40.00, change 6.51" also adds up, but isn't the price.
    nonisolated(unsafe) private static let paidWords = words([
        "cash", "tendered", "change", "bar", "gegeben", "rückgeld", "contant", "wisselgeld", "espèces", "rendu", "efectivo",
        "cambio", "contanti", "resto", "gotówka", "reszta",
    ])
    /// Money going the other way. A credit note's amount in a name would read like a bill.
    nonisolated(unsafe) private static let creditWords = regex("gutschrift|korrektur|credit note|credit memo|creditnota|(?<!\\w)avoir(?!\\w)|nota de crédito|nota di credito")

    /// How clearly a line says that its last amount is the total: 3, 2, or nil when it doesn't.
    static func claim(_ line: String, amounts count: Int) -> Int? {
        if has(taxWords, line) && !has(includingWords, line) { return nil }
        if has(notTheTotal, line) { return nil }
        if has(strongWords, line) { return 3 }
        if count == 1 && has(startsWithWeakWord, line) { return 3 }
        return has(weakWords, line) ? 2 : nil
    }

    // MARK: The total

    /// Tax rates used around the world, in percent. Rates printed in the document are added to these.
    private static let taxRates: [Double] = [2.5, 3, 4, 5, 5.5, 6, 7, 7.25, 7.5, 7.7, 8, 8.1, 8.25, 8.875, 9, 9.5, 10, 12, 13, 14,
                                             14.5, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 25.5, 27, 28]
    nonisolated(unsafe) private static let percentPattern = regex("(\\d{1,2}(?:[.,]\\d{1,3})?)\\s?%")

    /// - Parameters:
    ///   - text: the document's text in reading order.
    ///   - rows: the same text row by row as it stands on the page, so a label and its amount share a line.
    static func total(in text: String, rows: String = "") -> Total? {
        let lines = text.components(separatedBy: .newlines).filter { !$0.allSatisfy(\.isWhitespace) }
        guard !lines.isEmpty else { return nil }
        if lines.prefix(12).contains(where: { has(creditWords, $0) && $0.split(separator: " ").count <= 6 }) { return nil }

        // Every amount in reading order, and where each value stands.
        var places: [Int: [Int]] = [:], currencyOf: [Int: String] = [:], decimals: Set<Int> = [], paid: Set<Int> = []
        var position = 0
        for line in lines {
            let found = amounts(in: line)
            guard !found.isEmpty else { continue }
            if has(paidWords, line) { paid.formUnion(found.map(\.cents)) }
            for a in found {
                defer { position += 1 }
                guard !a.isNegative else { continue }
                places[a.cents, default: []].append(position)
                if a.hasDecimals { decimals.insert(a.cents) }
                if let c = a.currency, currencyOf[a.cents] == nil { currencyOf[a.cents] = c }
            }
        }
        guard !places.isEmpty else { return nil }

        var score: [Int: Int] = [:], stated: Set<Int> = []
        // 1. Lines that say it's the total. The last amount on such a line counts.
        var claims: [Int: Int] = [:]
        for line in (rows.isEmpty ? text : rows).components(separatedBy: .newlines) {
            let found = amounts(in: line).filter { !$0.isNegative }
            guard let last = found.last, places[last.cents] != nil, let claim = claim(line, amounts: found.count) else { continue }
            if !has(paidWords, line) { paid.subtract(found.map(\.cents)) }
            claims[last.cents] = max(claim, claims[last.cents] ?? 0)
            if let c = last.currency, currencyOf[last.cents] == nil { currencyOf[last.cents] = c }
        }
        for (cents, claim) in claims { score[cents, default: 0] += claim; stated.insert(cents) }

        // 2. Net plus tax: two other amounts that add up to it, at a real tax rate or printed right next to it.
        let ns = text as NSString
        let printed = percentPattern.matches(in: text, range: NSRange(location: 0, length: ns.length))
            .compactMap { Double(ns.substring(with: $0.range(at: 1)).replacingOccurrences(of: ",", with: ".")) }
        let rates = Set(taxRates + printed).filter { $0 >= 1 && $0 <= 30 }
        let values = decimals.subtracting(paid).sorted(by: >).prefix(120)
        for sum in values {
            var best = 0
            for net in values where net < sum {
                let tax = sum - net
                guard decimals.contains(tax), !paid.contains(tax), tax * 10 <= net * 3, tax * 100 >= net else { continue }
                let isRate = rates.contains { abs(Double(net) * $0 / 100 - Double(tax)) <= 2 }
                best = max(best, (isRate ? 2 : 0) + (areTogether(places[net], places[tax], places[sum]) ? 2 : 0))
            }
            if best > 0 { score[sum, default: 0] += best; stated.insert(sum) }
        }

        // 3. The only amount there is.
        if places.count == 1, let only = places.first, currencyOf[only.key] != nil,
           decimals.contains(only.key) || only.value.count > 1 {
            score[only.key, default: 0] += 3
        }
        if let largest = places.keys.filter({ !paid.contains($0) }).max(), score[largest] != nil { score[largest]! += 1 }
        for cents in score.keys where places[cents]!.count > 1 { score[cents]! += 1 }

        guard let cents = score.filter({ $0.value >= 3 }).keys.max(),
              let currency = currencyOf[cents] ?? mainCurrency(of: lines) else { return nil }
        return Total(money: Money(amount: Decimal(cents) / 100, currency: currency), isStated: stated.contains(cents))
    }

    /// Whether three amounts stand within a few numbers of each other, like the block at the end of an invoice.
    private static func areTogether(_ a: [Int]?, _ b: [Int]?, _ c: [Int]?) -> Bool {
        guard let a, let b, let c else { return false }
        for x in a { for y in b where abs(x - y) <= 6 { for z in c where max(x, y, z) - min(x, y, z) <= 6 { return true } } }
        return false
    }

    /// The document's currency, when it clearly has one: amounts in a table often stand there without it.
    private static func mainCurrency(of lines: [String]) -> String? {
        var count: [String: Int] = [:]
        for line in lines {
            let ns = line as NSString
            for m in currencyPattern.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                count[canonicalCurrency(ns.substring(with: m.range)), default: 0] += 1
            }
        }
        let sorted = count.sorted { $0.value > $1.value }
        guard let first = sorted.first else { return nil }
        return sorted.count == 1 || first.value >= 3 * sorted[1].value ? first.key : nil
    }

    // MARK: Helpers

    private static func has(_ pattern: NSRegularExpression, _ line: String) -> Bool {
        pattern.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) != nil
    }

    private static func regex(_ pattern: String) -> NSRegularExpression {
        .fixed(pattern, options: [.caseInsensitive])
    }
}
