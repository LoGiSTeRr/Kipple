import Foundation

// MARK: - JSON value

/// Any JSON value, kept as it was read (for the verdicts schema, which goes into the request verbatim, and for
/// reading the AI's answer as loosely as the server does).
public enum JSONValue: Codable, Sendable, Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            self = .null
        } else if let value = try? c.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? c.decode(Double.self) {
            self = .number(value)
        } else if let value = try? c.decode(String.self) {
            self = .string(value)
        } else if let value = try? c.decode([JSONValue].self) {
            self = .array(value)
        } else if let value = try? c.decode([String: JSONValue].self) {
            self = .object(value)
        } else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Not a JSON value")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let value): try c.encode(value)
        case .number(let value): try c.encode(value)
        case .string(let value): try c.encode(value)
        case .array(let value): try c.encode(value)
        case .object(let value): try c.encode(value)
        }
    }

    /// The member `key` of an object; nil for anything else.
    public subscript(key: String) -> JSONValue? {
        if case .object(let members) = self { return members[key] }
        return nil
    }
}

// MARK: - The prompt

/// Resources/AIPrompt.json: the one AI prompt, shared by the license server (a copy in server/license) and the
/// app's own-key mode. See docs/ai-analysis.md.
public struct AIPrompt: Codable, Sendable, Equatable {
    public var version: Int
    public var system: String
    /// The verdicts JSON schema (structured output).
    public var schema: JSONValue
    public var verdictLimits: VerdictLimits
    /// With {today}, {lines} and {ids} (rules in the file's userTemplateFields).
    public var userTemplate: String
    public var request: Request

    public struct VerdictLimits: Codable, Sendable, Equatable {
        public var title, whatItIs, comesBack, advice: Int
    }

    public struct Request: Codable, Sendable, Equatable {
        public var maxTokens: Int
        /// The anthropic-beta header that goes with `fallbacks: "default"`.
        public var fallbackBeta: String
        /// Models with no server-side refusal fallback (no `fallbacks` for them).
        public var noFallbackModelPrefixes: [String]
        public var levels: [Level]
    }

    public struct Level: Codable, Sendable, Equatable {
        public var id: String
        public var label: String
        public var model: String
        public var effort: String
        public var estimate: Int
        public var reserve: Int
    }

    /// The bundled prompt. Only a broken build lacks it (the tests check it loads).
    public static var bundled: AIPrompt {
        guard let prompt = loaded else { fatalError("KippleCore's Resources/AIPrompt.json is missing or unreadable") }
        return prompt
    }

    /// The bundled prompt, or nil if it can't be read (callers then fail softly).
    static let loaded: AIPrompt? = try? decode(bundledData())

    static func bundledData() throws -> Data {
        guard let url = Bundle.module.url(forResource: "AIPrompt", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }

    public static func decode(_ data: Data) throws -> AIPrompt {
        try JSONDecoder().decode(AIPrompt.self, from: data)
    }

    /// The user message for these digests, exactly as the server builds it (`userMessage` in server/license/ai.js).
    public static func userMessage(digests: [FolderDigest], today: Date) -> String {
        bundled.message(digests: digests, today: today)
    }

    /// The same, from this prompt's template.
    public func message(digests: [FolderDigest], today: Date) -> String {
        Self.fill(userTemplate, [
            ("today", DigestBuilder.day(today.timeIntervalSince1970)),
            ("lines", digests.map(AIJSON.line).joined(separator: "\n")),
            ("ids", digests.map(\.id).joined(separator: ", ")),
        ])
    }

    /// One pass over the template, like JavaScript's `replace` with a function: a value that itself contains
    /// "{ids}" (a folder name can) is never filled in again.
    static func fill(_ template: String, _ fields: [(String, String)]) -> String {
        var out = ""
        var rest = Substring(template)
        while let open = rest.firstIndex(of: "{") {
            out.append(contentsOf: rest[..<open])
            let tail = rest[open...]
            if let field = fields.first(where: { tail.hasPrefix("{" + $0.0 + "}") }) {
                out.append(contentsOf: field.1)
                rest = tail.dropFirst(field.0.count + 2)
            } else {
                out.append("{")
                rest = tail.dropFirst()
            }
        }
        out.append(contentsOf: rest)
        return out
    }

    public func level(_ id: AILevel) -> Level? {
        request.levels.first { $0.id == id.rawValue }
    }

    /// Claude Haiku 5.5 has no server-side refusal fallback (a list of fallbacks is a 400 there), so it gets none.
    public func sendsFallbacks(model: String) -> Bool {
        !request.noFallbackModelPrefixes.contains { model.hasPrefix($0) }
    }
}

// MARK: - JSON as JavaScript writes it

/// A tiny JSON writer that matches JavaScript's `JSON.stringify` byte for byte for what Kipple sends: keys in a
/// fixed order, no spaces, "/" and non-ASCII as is, numbers in JavaScript's shortest form.
enum AIJSON {
    /// One FolderDigest as the server's `cleanDigest` rebuilds it and `JSON.stringify` writes it.
    static func line(_ d: FolderDigest) -> String {
        var parts: [String] = []
        func add(_ key: String, _ value: String) { parts.append(string(key) + ":" + value) }
        add("id", string(d.id))
        add("path", string(d.path))
        add("kind", string(d.kind.rawValue))
        if d.kind == .group {
            add("groupPattern", string(d.groupPattern ?? "*"))
            add("memberCount", String(d.memberCount ?? 0))
        }
        add("bytes", String(d.bytes))
        add("fileCount", String(d.fileCount))
        add("folderCount", String(d.folderCount))
        let types: [String] = d.types.map { t in
            let ext = string(t.ext)
            let share = number(t.share)
            return "{\"ext\":\(ext),\"share\":\(share),\"count\":\(t.count)}"
        }
        add("types", "[" + types.joined(separator: ",") + "]")
        add("newest", d.newest.map(string) ?? "null")
        add("oldest", d.oldest.map(string) ?? "null")
        add("samples", "[" + d.samples.map(string).joined(separator: ",") + "]")
        add("markers", "[" + d.markers.map(string).joined(separator: ",") + "]")
        add("inCloud", d.inCloud ? "true" : "false")
        if d.partial { add("partial", "true") }
        if d.holdsLibrary { add("holdsLibrary", "true") }
        return "{" + parts.joined(separator: ",") + "}"
    }

    /// A JSON string: only `"`, `\` and control characters are escaped (\b \t \n \f \r, others as \u00xx).
    static func string(_ s: String) -> String {
        var out = "\""
        for scalar in s.unicodeScalars {
            switch scalar.value {
            case 0x22: out.append("\\\"")
            case 0x5C: out.append("\\\\")
            case 0x08: out.append("\\b")
            case 0x09: out.append("\\t")
            case 0x0A: out.append("\\n")
            case 0x0C: out.append("\\f")
            case 0x0D: out.append("\\r")
            case 0..<0x20:
                let hex = String(scalar.value, radix: 16)
                out.append("\\u" + String(repeating: "0", count: 4 - hex.count) + hex)
            default:
                out.unicodeScalars.append(scalar)
            }
        }
        out.append("\"")
        return out
    }

    /// A number as JavaScript writes it (Number::toString): the shortest digits that read back as the same
    /// double, plain between 1e-7 and 1e21, else with an exponent ("1e-7", "1.5e+21"). Not finite → null.
    static func number(_ x: Double) -> String {
        guard x.isFinite else { return "null" }
        if x == 0 { return "0" }
        let negative = x < 0
        // Swift's description is also the shortest round-trip form; only the layout differs.
        let text = (negative ? -x : x).description
        let mantissa: Substring
        var exponent = 0
        if let e = text.firstIndex(where: { $0 == "e" || $0 == "E" }) {
            mantissa = text[..<e]
            exponent = Int(text[text.index(after: e)...]) ?? 0
        } else {
            mantissa = Substring(text)
        }
        let whole: Substring
        let fraction: Substring
        if let dot = mantissa.firstIndex(of: ".") {
            whole = mantissa[..<dot]
            fraction = mantissa[mantissa.index(after: dot)...]
        } else {
            whole = mantissa
            fraction = ""
        }
        var digits = Array(whole) + Array(fraction)
        var point = whole.count + exponent   // value = 0.<digits> × 10^point
        while digits.first == "0" {
            digits.removeFirst()
            point -= 1
        }
        while digits.last == "0" { digits.removeLast() }
        guard !digits.isEmpty else { return "0" }
        let k = digits.count
        let n = point
        let all = String(digits)
        let out: String
        if k <= n && n <= 21 {
            out = all + String(repeating: "0", count: n - k)
        } else if 0 < n && n <= 21 {
            let head = String(digits[0..<n])
            let tail = String(digits[n...])
            out = "\(head).\(tail)"
        } else if -6 < n && n <= 0 {
            out = "0." + String(repeating: "0", count: -n) + all
        } else {
            let e = n - 1
            let exp = (e < 0 ? "-" : "+") + String(abs(e))
            let rest = String(digits[1...])
            out = k == 1 ? "\(all)e\(exp)" : "\(digits[0]).\(rest)e\(exp)"
        }
        return negative ? "-" + out : out
    }
}

// MARK: - Reading the answer

/// Claude's answer, checked like the server's `readVerdicts`/`cleanVerdict`: only ids that were asked about, the
/// first usable one per id, known verdicts and confidences, every text trimmed and within its limit, in the order
/// asked. Nothing usable is a failure (`.server`), not an empty analysis.
enum AIVerdictReader {
    static func read(text: String?, ids: [String], limits: AIPrompt.VerdictLimits) throws -> [AIVerdict] {
        guard let text else { throw AIAnalysisError.server }
        let asked = Set(ids)
        var byID: [String: AIVerdict] = [:]
        for raw in rawVerdicts(text) {
            guard let verdict = clean(raw, limits: limits), asked.contains(verdict.id), byID[verdict.id] == nil else {
                continue
            }
            byID[verdict.id] = verdict
        }
        let verdicts = ids.compactMap { byID[$0] }
        guard !verdicts.isEmpty else { throw AIAnalysisError.server }
        return verdicts
    }

    /// The verdict objects in an answer. One that was cut off in the middle still counts for the verdicts it
    /// finished (the server's `rawVerdicts`).
    static func rawVerdicts(_ text: String) -> [JSONValue] {
        if let answer = try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8)) {
            guard case .array(let list)? = answer["verdicts"] else { return [] }
            return list
        }
        guard let head = text.range(of: #""verdicts"\s*:\s*\["#, options: .regularExpression) else { return [] }
        let bytes = Array(text[head.upperBound...].utf8)
        var out: [JSONValue] = []
        var depth = 0
        var start = 0
        var quoted = false
        var i = 0
        while i < bytes.count {
            let byte = bytes[i]
            if quoted {
                if byte == 0x5C { i += 1 } else if byte == 0x22 { quoted = false }   // \ skips what follows
            } else if byte == 0x22 {
                quoted = true
            } else if byte == 0x7B {   // {
                if depth == 0 { start = i }
                depth += 1
            } else if byte == 0x7D && depth > 0 {   // }
                depth -= 1
                if depth == 0, let value = try? JSONDecoder().decode(JSONValue.self, from: Data(bytes[start...i])) {
                    out.append(value)
                }
            } else if byte == 0x5D && depth == 0 {   // ]
                break
            }
            i += 1
        }
        return out
    }

    static func clean(_ raw: JSONValue, limits: AIPrompt.VerdictLimits) -> AIVerdict? {
        guard case .object(let o) = raw,
              case .string(let id)? = o["id"],
              case .string(let verdictName)? = o["verdict"], let verdict = AIVerdictKind(rawValue: verdictName),
              case .string(let confidenceName)? = o["confidence"], let confidence = AIConfidence(rawValue: confidenceName),
              case .string(let title)? = o["title"],
              case .string(let whatItIs)? = o["whatItIs"],
              case .string(let advice)? = o["advice"] else { return nil }
        // Missing means "" (it doesn't come back); anything but a string is not a usable verdict.
        let comesBack: String
        switch o["comesBack"] {
        case nil: comesBack = ""
        case .string(let value)?: comesBack = value
        default: return nil
        }
        let clean = AIVerdict(id: id, title: clamp(title, limits.title), whatItIs: clamp(whatItIs, limits.whatItIs),
                              verdict: verdict, confidence: confidence, comesBack: clamp(comesBack, limits.comesBack),
                              advice: clamp(advice, limits.advice))
        return clean.title.isEmpty || clean.whatItIs.isEmpty ? nil : clean
    }

    /// JavaScript's `trim()` set: tab, line breaks, vertical tab, form feed, the Unicode space separators, U+FEFF.
    static let spaces: Set<UInt32> = Set<UInt32>([0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0xA0, 0x1680, 0x2028, 0x2029,
                                                  0x202F, 0x205F, 0x3000, 0xFEFF])
        .union(UInt32(0x2000)...UInt32(0x200A))

    /// Trimmed, and cut with "…" when longer than `limit` code points (like the server's `clamp`).
    static func clamp(_ text: String, _ limit: Int) -> String {
        let scalars = trimmed(Array(text.unicodeScalars)[...], start: true)
        guard scalars.count > limit else { return string(scalars) }
        let cut = trimmed(scalars.prefix(max(0, limit - 1)), start: false)
        return string(cut) + "…"
    }

    static func trimmed(_ scalars: ArraySlice<Unicode.Scalar>, start: Bool) -> ArraySlice<Unicode.Scalar> {
        var s = scalars
        if start {
            while let first = s.first, spaces.contains(first.value) { s = s.dropFirst() }
        }
        while let last = s.last, spaces.contains(last.value) { s = s.dropLast() }
        return s
    }

    static func string(_ scalars: ArraySlice<Unicode.Scalar>) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }
}
