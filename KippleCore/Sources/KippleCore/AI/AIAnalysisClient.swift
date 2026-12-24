import Foundation

/// Asks for the credit balance and for an analysis: through the license server (`AIAnalysisClient`, paid with AI
/// credits) or straight to Anthropic with the user's own key (`OwnKeyAnalyzer`). Abstract so tests and previews
/// can fake it.
public protocol AIAnalyzing: Sendable {
    /// The balance (nil when no credits are involved, as with an own key) and the levels to offer.
    func status(key: String, machine: String) async throws -> (credits: AICredits?, levels: [AILevelInfo])
    func analyze(key: String, machine: String, level: AILevel, digests: [FolderDigest]) async throws -> AIAnalysisOutcome
}

/// AI analysis through Kipple's license server (`POST /v1/ai/credits`, `/v1/ai/analyze`, `/v1/ai/redeem`). Only
/// metadata leaves the Mac (FolderDigest), and only when the user presses the button. Every failure is an
/// `AIAnalysisError`; none of them costs credits.
public actor AIAnalysisClient: AIAnalyzing {
    /// The server rejects bodies over 64 KB; Kipple stays under this.
    static let maxBodyBytes = 60_000
    /// The server takes at most this many digests.
    static let maxDigests = UnknownSpaceFinder.maxCandidates

    private let endpoint: URL
    private let transport: any LicenseTransport
    private let appVersion: String

    public init(endpoint: URL, transport: any LicenseTransport = URLSessionLicenseTransport(timeout: 150),
                appVersion: String = "") {
        self.endpoint = endpoint
        self.transport = transport
        self.appVersion = appVersion
    }

    public func status(key: String, machine: String) async throws -> (credits: AICredits?, levels: [AILevelInfo]) {
        let body = try Self.encoder().encode(KeyRequest(key: key, machine: machine))
        let (status, data) = try await post("v1/ai/credits", body: body)
        let reply = try? JSONDecoder().decode(Reply.self, from: data)
        if status == 200, let reply, reply.ok, let credits = reply.credits {
            return (credits, Self.levels(reply.levels))
        }
        throw Self.error(status: status, reason: reply?.reason, credits: reply?.credits)
    }

    public func analyze(key: String, machine: String, level: AILevel, digests: [FolderDigest]) async throws -> AIAnalysisOutcome {
        guard !digests.isEmpty else { throw AIAnalysisError.nothingToAnalyze }
        let body = try Self.analyzeBody(key: key, machine: machine, appVersion: appVersion, level: level,
                                        digests: Array(digests.prefix(Self.maxDigests)))
        let (status, data) = try await post("v1/ai/analyze", body: body)
        let reply = try? JSONDecoder().decode(Reply.self, from: data)
        if status == 200, let reply, reply.ok, let credits = reply.credits {
            let model = reply.model ?? AILevelInfo.defaults.first(where: { $0.id == level })?.model ?? ""
            return AIAnalysisOutcome(verdicts: (reply.verdicts ?? []).compactMap(\.value), credits: credits,
                                     charged: max(0, reply.charged ?? 0), model: model)
        }
        throw Self.error(status: status, reason: reply?.reason, credits: reply?.credits)
    }

    /// Adds a credits pack (the code from its email) to this license. Redeeming a code again for the same license
    /// adds nothing (`added == 0`); a code used for another license is `.codeUsed`.
    public func redeem(key: String, machine: String, code: String) async throws -> (added: Int, credits: AICredits) {
        // Codes pasted from an email can carry spaces or line breaks; none belong in a code.
        let code = code.components(separatedBy: .whitespacesAndNewlines).joined()
        guard WhopLicenseService.isPlausible(code) else { throw AIAnalysisError.unknownCode }
        let body = try Self.encoder().encode(RedeemRequest(key: key, machine: machine, code: code))
        let (status, data) = try await post("v1/ai/redeem", body: body)
        let reply = try? JSONDecoder().decode(Reply.self, from: data)
        if status == 200, let reply, reply.ok, let credits = reply.credits {
            return (max(0, reply.added ?? 0), credits)
        }
        throw Self.error(status: status, reason: reply?.reason, credits: reply?.credits)
    }

    // MARK: - Wire

    struct KeyRequest: Encodable {
        var key: String
        var machine: String
    }

    struct RedeemRequest: Encodable {
        var key: String
        var machine: String
        var code: String
    }

    struct AnalyzeRequest: Encodable {
        var key: String
        var machine: String
        var appVersion: String
        var level: AILevel
        var digests: [FolderDigest]
    }

    /// Every answer of the three endpoints, errors included.
    struct Reply: Decodable {
        var ok: Bool
        var reason: String?
        var credits: AICredits?
        /// A level this build doesn't know is skipped.
        var levels: [Lossy<AILevelInfo>]?
        /// A verdict this build can't read is skipped, not a failure of the whole answer.
        var verdicts: [Lossy<AIVerdict>]?
        var charged: Int?
        var model: String?
        var added: Int?
    }

    /// The server's levels, or the bundled ones when it sent none this build can read.
    static func levels(_ lossy: [Lossy<AILevelInfo>]?) -> [AILevelInfo] {
        let levels = (lossy ?? []).compactMap(\.value)
        return levels.isEmpty ? AILevelInfo.defaults : levels
    }

    /// The request body, trimmed to fit the server's size limit: samples first, then markers.
    static func analyzeBody(key: String, machine: String, appVersion: String, level: AILevel,
                            digests: [FolderDigest]) throws -> Data {
        var request = AnalyzeRequest(key: key, machine: machine, appVersion: appVersion, level: level, digests: digests)
        var body = try encoder().encode(request)
        for keep in [4, 2, 0] where body.count > maxBodyBytes {
            request.digests = request.digests.map { d in
                var d = d
                d.samples = Array(d.samples.prefix(keep))
                d.markers = Array(d.markers.prefix(max(keep, 3)))
                return d
            }
            body = try encoder().encode(request)
        }
        return body
    }

    private func post(_ path: String, body: Data) async throws -> (status: Int, data: Data) {
        do {
            return try await transport.post(endpoint.appending(path: path), body: body)
        } catch {
            if Task.isCancelled || error is CancellationError { throw CancellationError() }
            throw AIAnalysisError.network
        }
    }

    /// Server answers → errors (docs/ai-analysis.md › Wire contract).
    static func error(status: Int, reason: String?, credits: AICredits?) -> AIAnalysisError {
        switch (status, reason) {
        case (402, "no_credits"?):
            // The server sends the balance along; without it, all that's known is that there isn't enough.
            return .noCredits(credits ?? AICredits(included: 0, purchased: 0, spent: 0, remaining: 0))
        case (429, _): return .tooBusy
        case (503, _), (404, "not_found"?): return .notConfigured   // 404: a server from before AI analysis
        case (422, _): return .refused
        case (404, "unknown_key"?): return .unknownKey
        case (404, "unknown_code"?): return .unknownCode
        case (409, "code_used"?): return .codeUsed
        case (403, "not_this_mac"?): return .notThisMac
        case (403, "inactive"?): return .inactive
        // 400 (a request this build got wrong), 410 (an endpoint that's gone), 502 (Whop or Anthropic failed),
        // proxies, garbage: server trouble.
        default: return .server
        }
    }

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }
}
