import Foundation

/// What's new in an update, as plain lines for Kipple's update card. The update feed carries the release notes as simple
/// HTML (scripts/make-appcast.mjs): paragraphs and list items, with a few bold words and links.
public enum UpdateNotes {
    public static func lines(fromHTML html: String) -> [String] {
        guard let blocks = try? NSRegularExpression(pattern: "<(p|li)\\b[^>]*>(.*?)</\\1>", options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return []
        }
        let text = html as NSString
        return blocks.matches(in: html, range: NSRange(location: 0, length: text.length))
            .map { plain(text.substring(with: $0.range(at: 2))) }
            .filter { !$0.isEmpty && !$0.hasSuffix(":") }   // "Fixed:" says nothing without its list
    }

    /// Without tags, with the signs the feed had to escape.
    private static func plain(_ html: String) -> String {
        var out = html.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        // "&amp;" last: "&amp;lt;" is the text "&lt;".
        for (code, sign) in [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&nbsp;", " "), ("&amp;", "&")] {
            out = out.replacingOccurrences(of: code, with: sign)
        }
        return out.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
