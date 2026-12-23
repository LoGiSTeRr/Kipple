import Foundation

/// Finds the date a document carries: the day of the invoice, the letter or the trip.
enum DateFinder {
    /// The date labelled as the document's own ("Invoice date", "Rechnungsdatum"), else the first one that isn't
    /// labelled as something else ("Due date", "Order date"), else the first. Only dates written out with a year,
    /// not before 1990 and not far in the future.
    static func date(in text: String, now: Date) -> Date? {
        let head = String(text.prefix(4_000))
        guard !head.isEmpty else { return nil }
        let earliest = Date(timeIntervalSince1970: 631_152_000) // 1990-01-01
        let latest = now.addingTimeInterval(400 * 86_400)
        let ns = head as NSString
        let whole = NSRange(location: 0, length: ns.length)

        // 14/03/2026 is read here and not by macOS: whether the day or the month comes first depends on the document,
        // and macOS goes by the Mac's own region.
        let dayFirst = dayComesFirst(head)
        var found: [(date: Date, range: NSRange)] = []
        var numeric: [NSRange] = []
        for match in numericDate.matches(in: head, range: whole) {
            numeric.append(match.range)
            func number(_ i: Int) -> Int { Int(ns.substring(with: match.range(at: i))) ?? 0 }
            let a = number(1), b = number(3)
            var year = number(4)
            if year < 100 { year += year < 70 ? 2000 : 1900 }
            let day: Int, month: Int
            if a > 12 { (day, month) = (a, b) } else if b > 12 { (day, month) = (b, a) }
            else if ns.substring(with: match.range(at: 2)) == "." || dayFirst { (day, month) = (a, b) } else { (day, month) = (b, a) }
            guard (1...12).contains(month), (1...31).contains(day),
                  let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day, hour: 12)) else { continue }
            found.append((date, match.range))
        }
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) {
            for match in detector.matches(in: head, range: whole) {
                // Only real dates: the text must show a year that matches. Phrases like "until 3" or "10:30"
                // are turned into today's date by NSDataDetector and must be ignored.
                guard let date = match.date, !numeric.contains(where: { NSIntersectionRange($0, match.range).length > 0 }),
                      Classifier.writtenYearMatches(ns.substring(with: match.range), date) else { continue }
                found.append((date, match.range))
            }
        }
        found = found.filter { $0.date > earliest && $0.date < latest }.sorted { $0.range.location < $1.range.location }
        let ranked = found.map { (date: $0.date, rank: rank(of: $0.range, in: ns)) }
        guard let best = ranked.map(\.rank).max() else { return nil }
        return ranked.first { $0.rank == best }?.date
    }

    /// 1 when the words before a date call it the document's date, -1 when they call it something else.
    private static func rank(of range: NSRange, in text: NSString) -> Int {
        let start = max(0, range.location - 60)
        var before = text.substring(with: NSRange(location: start, length: range.location - start))
        // Its own line, or the one above when the date starts its line.
        let lines = before.components(separatedBy: .newlines)
        before = lines.last { !$0.allSatisfy(\.isWhitespace) } ?? ""
        let ns = before as NSString
        guard let label = labels.matches(in: before, range: NSRange(location: 0, length: ns.length)).last else { return 0 }
        return label.range(at: 1).location != NSNotFound ? 1 : -1
    }

    nonisolated(unsafe) private static let labels = NSRegularExpression.fixed("(?<!\\w)(?:("
        + "invoice date|date of invoice|date of issue|issue date|issued|statement date|pay date|receipt date|dated|rechnungsdatum|belegdatum"
        + "|factuurdatum|factuur datum|date de facture|date de la facture|date d'émission|fecha de factura|fecha de emisión|data fattura"
        + "|data de emissão|fakturadatum|data wystawienia"
        + ")|("
        + "due|due date|due on|pay by|payable by|order date|delivery|delivery date|shipped|until|till|bis|before|expires|expiry|valid|end"
        + "|period|service|date of birth|birth|born|dob|geb|geburtsdatum|geboren|check out|check-out|fällig|fällig am|zahlbar bis|lieferdatum"
        + "|leistungsdatum|bestelldatum|vervaldatum|orderdatum|leverdatum|échéance|date d'échéance|date de naissance|vencimiento|scadenza"
        + "|förfallodatum|termin płatności"
        + "))(?!\\w)", options: [.caseInsensitive])

    nonisolated(unsafe) private static let numericDate = NSRegularExpression.fixed(
        "(?<![\\w.,/-])(\\d{1,2})([./-])(\\d{1,2})\\2((?:19|20)\\d{2}|\\d{2})(?![\\w/-]|[.,]\\d)")

    /// Whether "08/12/2026" is 8 December in this document. Another date with a number above 12 settles it, then the
    /// currency (dollars: month first), then the Mac's own region.
    static func dayComesFirst(_ text: String) -> Bool {
        let ns = text as NSString
        var day = 0, month = 0
        for match in numericDate.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            if (Int(ns.substring(with: match.range(at: 1))) ?? 0) > 12 { day += 1 }
            if (Int(ns.substring(with: match.range(at: 3))) ?? 0) > 12 { month += 1 }
        }
        if day != month { return day > month }
        if ["€", "£", "₹", "zł", "EUR", "GBP", "CHF"].contains(where: { text.contains($0) }) { return true }
        let format = DateFormatter.dateFormat(fromTemplate: "dMyyyy", options: 0, locale: .current) ?? "M/d/yyyy"
        guard let d = format.firstIndex(of: "d"), let m = format.firstIndex(of: "M") else { return false }
        return d < m
    }
}
