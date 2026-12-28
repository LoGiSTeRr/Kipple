import Foundation

/// AI analysis with the user's own Anthropic API key: the Mac talks to `https://api.anthropic.com/v1/messages`
/// directly (raw HTTPS; there's no official Swift SDK), with the same prompt, schema, levels and validation as the
/// license server, read from the bundled AIPrompt.json. No credits, and Kipple's server isn't contacted.
public actor OwnKeyAnalyzer: AIAnalyzing {
    public static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    /// The API version Kipple is written against (claude-api skill: raw HTTP sends `anthropic-version`).
    public static let apiVersion = "2026-10-21"
    /// The key check asks for almost nothing.
    static let checkMaxTokens = 16
    static let maxDigests = UnknownSpaceFinder.maxCandidates
    /// Folders without an answer are asked about once more, when the first answer came within this time.
    static let secondAskSeconds: TimeInterval = 100

    private let apiKey: String
    private let transport: any LicenseTransport
    private let prompt: AIPrompt?
    private let now: @Sendable () -> Date

    public init(apiKey: String, transport: any LicenseTransport = URLSessionLicenseTransport(timeout: 150)) {
        self.apiKey = apiKey.components(separatedBy: .whitespacesAndNewlines).joined()
        self.transport = transport
        self.prompt = AIPrompt.loaded
        self.now = { Date() }
    }

    /// For tests: another prompt (or none) and a fixed clock.
    init(apiKey: String, transport: any LicenseTransport, prompt: AIPrompt?, now: @escaping @Sendable () -> Date) {
        self.apiKey = apiKey.components(separatedBy: .whitespacesAndNewlines).joined()
        self.transport = transport
        self.prompt = prompt
        self.now = now
    }

    /// No credits with an own key; the levels are the bundled ones.
    public func status(key: String, machine: String) async throws -> (credits: AICredits?, levels: [AILevelInfo]) {
        (nil, AILevelInfo.defaults)
    }

    /// `key` and `machine` (the Kipple license) aren't sent anywhere in this mode.
    public func analyze(key: String, machine: String, level: AILevel, digests: [FolderDigest]) async throws -> AIAnalysisOutcome {
        guard !digests.isEmpty else { throw AIAnalysisError.nothingToAnalyze }
        guard !apiKey.isEmpty else { throw AIAnalysisError.ownKeyInvalid }
        guard let prompt = self.prompt, let settings = prompt.level(level) else { throw AIAnalysisError.server }
        let asked = Array(digests.prefix(Self.maxDigests))
        let started = Date()

        // Like the server's `consult`: what's missing is asked about once more, and when Claude declines the whole
        // list, both halves are asked on their own, so one odd name doesn't cost every answer.
        var replies = [try await ask(asked, prompt: prompt, level: settings)]
        if Date().timeIntervalSince(started) < Self.secondAskSeconds {
            if replies[0].refused {
                if asked.count > 1 {
                    let middle = (asked.count + 1) / 2
                    let front = Array(asked[..<middle])
                    let back = Array(asked[middle...])
                    async let first = try? ask(front, prompt: prompt, level: settings)
                    async let second = try? ask(back, prompt: prompt, level: settings)
                    let halves = [await first, await second]
                    replies += halves.compactMap { $0 }
                }
            } else {
                let answered = Set(replies[0].verdicts.map(\.id))
                let missing = asked.filter { !answered.contains($0.id) }
                if !missing.isEmpty, let more = try? await ask(missing, prompt: prompt, level: settings) { replies.append(more) }
            }
        }
        try Task.checkCancellation()

        var byID: [String: AIVerdict] = [:]
        for verdict in replies.flatMap(\.verdicts) where byID[verdict.id] == nil { byID[verdict.id] = verdict }
        guard !byID.isEmpty else {
            throw replies.allSatisfy(\.refused) ? AIAnalysisError.refused : AIAnalysisError.server
        }
        let model = replies.last(where: { !$0.verdicts.isEmpty })?.model ?? settings.model
        return AIAnalysisOutcome(verdicts: asked.compactMap { byID[$0.id] }, credits: nil, charged: 0, model: model,
                                 missing: asked.map(\.id).filter { byID[$0] == nil })
    }

    /// What came back from one request.
    struct Asked: Sendable {
        var verdicts: [AIVerdict] = []
        var refused = false
        var model: String
    }

    /// One request to Claude. An answer with nothing usable in it has no verdicts; only a failed request throws.
    private func ask(_ digests: [FolderDigest], prompt: AIPrompt, level: AIPrompt.Level) async throws -> Asked {
        let request = Self.request(prompt: prompt, level: level, digests: digests, today: now())
        let beta = request.fallbacks == nil ? nil : prompt.request.fallbackBeta
        let (status, data) = try await post(try Self.encoder().encode(request), beta: beta)
        guard status == 200 else { throw Self.error(status: status, data: data) }
        var asked = Asked(model: level.model)
        guard let reply = try? JSONDecoder().decode(MessagesReply.self, from: data) else { return asked }
        if let model = reply.model, !model.isEmpty { asked.model = model }
        // A decline (after the fallback model declined too, where there is one) has no answer to read, or only part.
        if reply.stopReason == "refusal" {
            asked.refused = true
            return asked
        }
        // Claude couldn't keep to the format: whatever text there is doesn't count.
        if reply.stopReason == "schema_enforcement_failed" { return asked }
        let text = reply.content?.last(where: { $0.type == "text" })?.text
        asked.verdicts = (try? AIVerdictReader.read(text: text, ids: digests.map(\.id), limits: prompt.verdictLimits)) ?? []
        return asked
    }

    /// One tiny request (Claude Haiku, a few tokens, no schema): throws `.ownKeyInvalid`, `.ownKeyNoBalance`,
    /// `.ownKeyRateLimited`, `.network` or `.server` when the key can't be used right now.
    public func check() async throws {
        guard !apiKey.isEmpty else { throw AIAnalysisError.ownKeyInvalid }
        let model = prompt?.level(.quick)?.model ?? AILevelInfo.defaults.first(where: { $0.id == .quick })?.model
            ?? "claude-haiku-5-5"
        let (status, data) = try await post(try Self.encoder().encode(Self.checkRequest(model: model)), beta: nil)
        guard status == 200 else { throw Self.error(status: status, data: data) }
    }

    // MARK: - Request

    /// The request exactly as the server's `buildRequest` makes it (server/license/ai.js).
    static func request(prompt: AIPrompt, level: AIPrompt.Level, digests: [FolderDigest], today: Date) -> MessagesRequest {
        MessagesRequest(
            model: level.model,
            maxTokens: prompt.request.maxTokens,
            fallbacks: prompt.sendsFallbacks(model: level.model) ? "default" : nil,
            system: [SystemBlock(text: prompt.system, cacheControl: CacheControl())],
            outputConfig: OutputConfig(effort: level.effort, format: OutputFormat(schema: prompt.schema)),
            messages: [Message(content: prompt.message(digests: digests, today: today))]
        )
    }

    static func checkRequest(model: String) -> MessagesRequest {
        MessagesRequest(model: model, maxTokens: checkMaxTokens, fallbacks: nil, system: nil,
                        outputConfig: OutputConfig(effort: "low", format: nil),
                        messages: [Message(content: "Reply with OK.")])
    }

    static func headers(apiKey: String, beta: String?) -> [String: String] {
        var headers = ["x-api-key": apiKey, "anthropic-version": apiVersion, "content-type": "application/json"]
        if let beta { headers["anthropic-beta"] = beta }
        return headers
    }

    struct MessagesRequest: Encodable, Equatable {
        var model: String
        var maxTokens: Int
        /// "default" (Anthropic's recommended refusal fallback), only where the model has one.
        var fallbacks: String?
        var system: [SystemBlock]?
        var outputConfig: OutputConfig?
        var messages: [Message]

        enum CodingKeys: String, CodingKey {
            case model, maxTokens = "max_tokens", fallbacks, system, outputConfig = "output_config", messages
        }
    }

    struct SystemBlock: Encodable, Equatable {
        var type = "text"
        var text: String
        var cacheControl: CacheControl?

        enum CodingKeys: String, CodingKey {
            case type, text, cacheControl = "cache_control"
        }
    }

    struct CacheControl: Encodable, Equatable {
        var type = "ephemeral"
    }

    struct OutputConfig: Encodable, Equatable {
        var effort: String
        var format: OutputFormat?
    }

    struct OutputFormat: Encodable, Equatable {
        var type = "json_schema"
        var schema: JSONValue
    }

    struct Message: Encodable, Equatable {
        var role = "user"
        var content: String
    }

    // MARK: - Response

    struct MessagesReply: Decodable {
        var model: String?
        var stopReason: String?
        /// Text, thinking and fallback blocks; only text is read.
        var content: [Block]?

        struct Block: Decodable {
            var type: String?
            var text: String?
        }

        enum CodingKeys: String, CodingKey {
            case model, stopReason = "stop_reason", content
        }
    }

    struct ErrorReply: Decodable {
        struct Detail: Decodable {
            var type: String?
            var message: String?
        }
        var error: Detail?
    }

    /// Anthropic's HTTP errors → plain-English errors (claude-api skill: shared/error-codes.md).
    static func error(status: Int, data: Data) -> AIAnalysisError {
        let detail = (try? JSONDecoder().decode(ErrorReply.self, from: data))?.error
        let type = detail?.type ?? ""
        let message = (detail?.message ?? "").lowercased()
        switch status {
        case 401, 403:
            return .ownKeyInvalid
        case 402:
            return .ownKeyNoBalance
        case 400 where type == "billing_error" || message.contains("credit balance"):
            return .ownKeyNoBalance
        case 429:
            return .ownKeyRateLimited
        // 529 (overloaded), 5xx, other 4xx (a request this build got wrong), proxies: trouble on the way.
        default:
            return .server
        }
    }

    private func post(_ body: Data, beta: String?) async throws -> (status: Int, data: Data) {
        do {
            return try await transport.post(Self.endpoint, body: body, headers: Self.headers(apiKey: apiKey, beta: beta))
        } catch {
            if Task.isCancelled || error is CancellationError { throw CancellationError() }
            throw AIAnalysisError.network
        }
    }

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }
}
