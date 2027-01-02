import Foundation

/// Asks for the credit balance and for an analysis: through the license server (`AIAnalysisClient`, paid with AI
/// credits) or straight to Anthropic with the user's own key (`OwnKeyAnalyzer`). Abstract so tests and previews
/// can fake it.
public protocol AIAnalyzing: Sendable {
    /// The balance (nil when no credits are involved, as with an own key) and the levels to offer.
    func status(key: String, machine: String) async throws -> (credits: AICredits?, levels: [AILevelInfo])
    func analyze(key: String, machine: String, level: AILevel, digests: [FolderDigest]) async throws -> AIAnalysisOutcome
}

/// The one analysis a Mac without Pro gets for free (always Quick). Whether it's still there is the server's to say:
/// `.freeUsed` when it isn't.
public protocol AIFreeAnalyzing: Sendable {
    func analyzeFree(machine: String, digests: [FolderDigest]) async throws -> AIAnalysisOutcome
}

/// AI analysis through Kipple's license server (`POST /v1/ai/credits`, `/v1/ai/analyze`, `/v1/ai/redeem`,
/// `/v1/ai/cancel`, and `/v1/ai/free` without Pro). Only metadata leaves the Mac (FolderDigest), and only after the
/// user's yes: with the button, or when a scan is done. Every failure is an `AIAnalysisError`; none of them costs credits: every analysis has its
/// own number, and when its answer doesn't arrive (cancelled, offline, unreadable), the server is told so and gives
/// its credits (or the free analysis) back. If that can't be said right away, it's said the next time.
public actor AIAnalysisClient: AIAnalyzing, AIFreeAnalyzing {
    /// The server rejects bodies over 64 KB; Kipple stays under this.
    static let maxBodyBytes = 60_000
    /// The server takes at most this many digests.
    static let maxDigests = UnknownSpaceFinder.maxCandidates

    private let endpoint: URL
    private let transport: any LicenseTransport
    private let appVersion: String
    /// Analyses whose answer never arrived and whose credits the server hasn't given back yet.
    private var lost: [LostAnswer] = []
    private let lostKey: String?
    /// Analyses still waiting for their answer: not lost.
    private var waiting: Set<String> = []
    /// The last "that answer never arrived", while it's on its way.
    private var givingBack: Task<Void, Never>?

    struct LostAnswer: Codable, Equatable, Sendable {
        var request: String
        var date: Date
        /// The free one: the server knows it by this Mac alone, without a license key.
        var free: Bool?
    }

    /// The server remembers an analysis for a while, not forever.
    static let lostLifetime: TimeInterval = 7 * 86_400

    /// - Parameter lostKey: where in UserDefaults lost answers are kept until the server has heard of them, across
    ///   restarts. Nil: only while this client lives.
    public init(endpoint: URL, transport: any LicenseTransport = URLSessionLicenseTransport(timeout: 150),
                appVersion: String = "", lostKey: String? = nil) {
        self.endpoint = endpoint
        self.transport = transport
        self.appVersion = appVersion
        self.lostKey = lostKey
        if let lostKey, let data = UserDefaults.standard.data(forKey: lostKey),
           let kept = try? JSONDecoder().decode([LostAnswer].self, from: data) {
            lost = kept
        }
    }

    public func status(key: String, machine: String) async throws -> (credits: AICredits?, levels: [AILevelInfo]) {
        await giveBackLost(key: key, machine: machine)   // first, so the balance is right
        let body = try Self.encoder().encode(KeyRequest(key: key, machine: machine))
        let (status, data) = try await post("v1/ai/credits", body: body)
        let reply = try? JSONDecoder().decode(Reply.self, from: data)
        if status == 200, let reply, reply.ok, let credits = reply.credits {
            return (credits, Self.levels(reply.levels))
        }
        throw Self.error(status: status, reason: reply?.reason, credits: reply?.credits)
    }

    public func analyze(key: String, machine: String, level: AILevel, digests: [FolderDigest]) async throws -> AIAnalysisOutcome {
        try await ask(key: key, machine: machine, level: level, digests: digests)
    }

    public func analyzeFree(machine: String, digests: [FolderDigest]) async throws -> AIAnalysisOutcome {
        try await ask(key: nil, machine: machine, level: .quick, digests: digests)
    }

    /// `key`: nil for this Mac's free analysis.
    private func ask(key: String?, machine: String, level: AILevel, digests: [FolderDigest]) async throws -> AIAnalysisOutcome {
        guard !digests.isEmpty else { throw AIAnalysisError.nothingToAnalyze }
        await giveBackLost(key: key, machine: machine)
        let asked = Array(digests.prefix(Self.maxDigests))
        let request = UUID().uuidString.lowercased()
        let body = try Self.analyzeBody(key: key, machine: machine, appVersion: appVersion, level: key == nil ? nil : level,
                                        digests: asked, request: request)
        try Task.checkCancellation()
        // Noted before asking: if Kipple is quit while it waits, the credits still come back next time.
        remember(lost + [LostAnswer(request: request, date: Date(), free: key == nil ? true : nil)])
        waiting.insert(request)
        let answer: (status: Int, data: Data)
        do {
            answer = try await post(key == nil ? "v1/ai/free" : "v1/ai/analyze", body: body)
            waiting.remove(request)
        } catch {
            waiting.remove(request)
            giveBackSoon(key: key, machine: machine)
            throw error
        }
        let status = answer.status
        let reply = try? JSONDecoder().decode(Reply.self, from: answer.data)
        // A free answer comes without a balance: there are no credits.
        if status == 200, let reply, reply.ok, key == nil ? reply.verdicts != nil : reply.credits != nil {
            forget(request)
            let verdicts = (reply.verdicts ?? []).compactMap(\.value)
            let answered = Set(verdicts.map(\.id))
            let model = reply.model ?? AILevelInfo.defaults.first(where: { $0.id == level })?.model ?? ""
            return AIAnalysisOutcome(verdicts: verdicts, credits: reply.credits, charged: max(0, reply.charged ?? 0),
                                     model: model, missing: asked.map(\.id).filter { !answered.contains($0) })
        }
        // A "no" from Kipple's server: it kept nothing. Anything else (a page from a proxy, half an answer) may
        // hide an analysis that was paid for.
        if status != 200, reply?.reason != nil {
            forget(request)
        } else {
            giveBackSoon(key: key, machine: machine)
        }
        throw Self.error(status: status, reason: reply?.reason, credits: reply?.credits)
    }

    // MARK: - Answers that never arrived

    /// Tells the server without keeping anyone waiting (the analysis may have been cancelled).
    private func giveBackSoon(key: String?, machine: String) {
        givingBack = Task { await self.giveBackLost(key: key, machine: machine) }
    }

    /// Waits for that (tests).
    func waitForGivingBack() async { await givingBack?.value }

    /// Requests whose answer never arrived (tests).
    var unanswered: [String] { lost.map(\.request) }

    private func giveBackLost(key: String?, machine: String) async {
        for answer in lost where !waiting.contains(answer.request) {
            // Without a key, only a free one can come back; the others wait until there's one.
            let free = answer.free == true
            guard free || key != nil else { continue }
            guard Date().timeIntervalSince(answer.date) < Self.lostLifetime else {
                forget(answer.request)
                continue
            }
            guard let body = try? Self.encoder().encode(CancelRequest(key: free ? nil : key, machine: machine,
                                                                           request: answer.request)),
                  let (status, data) = try? await transport.post(endpoint.appending(path: "v1/ai/cancel"), body: body),
                  let reply = try? JSONDecoder().decode(Reply.self, from: data) else { return }   // next time
            // Done, or a server that will never know it (an older one, another license).
            if (status == 200 && reply.ok) || status == 404 || status == 403 || status == 400 { forget(answer.request) }
        }
    }

    private func forget(_ request: String) { remember(lost.filter { $0.request != request }) }

    private func remember(_ answers: [LostAnswer]) {
        lost = Array(answers.suffix(20))
        guard let lostKey else { return }
        if lost.isEmpty {
            UserDefaults.standard.removeObject(forKey: lostKey)
        } else if let data = try? JSONEncoder().encode(lost) {
            UserDefaults.standard.set(data, forKey: lostKey)
        }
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
        /// Neither a key nor a level goes along with the free analysis.
        var key: String?
        var machine: String
        var appVersion: String
        var level: AILevel?
        var digests: [FolderDigest]
        /// This analysis's own number, for `CancelRequest`.
        var request: String?
    }

    struct CancelRequest: Encodable {
        var key: String?
        var machine: String
        var request: String
    }

    /// Every answer of the five endpoints, errors included.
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
    static func analyzeBody(key: String?, machine: String, appVersion: String, level: AILevel?,
                            digests: [FolderDigest], request id: String? = nil) throws -> Data {
        var request = AnalyzeRequest(key: key, machine: machine, appVersion: appVersion, level: level, digests: digests,
                                     request: id)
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
        case (402, "free_used"?): return .freeUsed
        case (429, _): return .tooBusy
        case (503, "not_configured"?), (404, "not_found"?): return .notConfigured   // 404: a server from before AI analysis
        case (422, _): return .refused
        case (404, "unknown_key"?): return .unknownKey
        case (404, "unknown_code"?): return .unknownCode
        case (409, "code_used"?): return .codeUsed
        case (403, "not_this_mac"?): return .notThisMac
        case (403, "inactive"?): return .inactive
        // 400 (a request this build got wrong), 410 (an endpoint that's gone), 502 (Whop or Anthropic failed),
        // other 503s, proxies, garbage: server trouble.
        default: return .server
        }
    }

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }
}
