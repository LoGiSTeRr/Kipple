import Foundation

/// Asks the license server about the quota and for an analysis. Abstract so tests and previews can fake it.
public protocol AIAnalyzing: Sendable {
    func quota(key: String, machine: String) async throws -> AIQuota
    func analyze(key: String, machine: String, digests: [FolderDigest]) async throws -> (verdicts: [AIVerdict], quota: AIQuota)
}

/// AI analysis through Kipple's license server (`POST /v1/ai/quota`, `POST /v1/ai/analyze`). Only metadata leaves
/// the Mac (FolderDigest), and only when the user presses the button. Every failure is an `AIAnalysisError`;
/// none of them uses an analysis.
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

    public func quota(key: String, machine: String) async throws -> AIQuota {
        let body = try Self.encoder().encode(QuotaRequest(key: key, machine: machine))
        let (status, data) = try await post("v1/ai/quota", body: body)
        let reply = try? Self.decoder().decode(QuotaReply.self, from: data)
        if status == 200, reply?.ok == true, let quota = reply?.quota { return quota }
        throw Self.error(status: status, reason: reply?.reason, quota: reply?.quota)
    }

    public func analyze(key: String, machine: String, digests: [FolderDigest]) async throws -> (verdicts: [AIVerdict], quota: AIQuota) {
        guard !digests.isEmpty else { throw AIAnalysisError.nothingToAnalyze }
        let body = try Self.analyzeBody(key: key, machine: machine, appVersion: appVersion,
                                        digests: Array(digests.prefix(Self.maxDigests)))
        let (status, data) = try await post("v1/ai/analyze", body: body)
        let reply = try? Self.decoder().decode(AnalyzeReply.self, from: data)
        if status == 200, let reply, reply.ok, let quota = reply.quota {
            return ((reply.verdicts ?? []).compactMap(\.value), quota)
        }
        throw Self.error(status: status, reason: reply?.reason, quota: reply?.quota)
    }

    // MARK: - Wire

    struct QuotaRequest: Encodable {
        var key: String
        var machine: String
    }

    struct AnalyzeRequest: Encodable {
        var key: String
        var machine: String
        var appVersion: String
        var digests: [FolderDigest]
    }

    struct QuotaReply: Decodable {
        var ok: Bool
        var reason: String?
        var quota: AIQuota?
    }

    struct AnalyzeReply: Decodable {
        var ok: Bool
        var reason: String?
        /// A verdict this build can't read is skipped, not a failure of the whole answer.
        var verdicts: [Lossy<AIVerdict>]?
        var quota: AIQuota?
        var model: String?
    }

    /// The request body, trimmed to fit the server's size limit: samples first, then markers.
    static func analyzeBody(key: String, machine: String, appVersion: String, digests: [FolderDigest]) throws -> Data {
        var request = AnalyzeRequest(key: key, machine: machine, appVersion: appVersion, digests: digests)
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
            if Task.isCancelled { throw CancellationError() }
            throw AIAnalysisError.network
        }
    }

    /// Server answers → errors (docs/ai-analysis.md › Wire contract).
    static func error(status: Int, reason: String?, quota: AIQuota?, now: Date = Date()) -> AIAnalysisError {
        switch (status, reason) {
        case (429, "quota"?):
            // The server sends the quota along; if it didn't, the month still turns over on the 1st (UTC).
            return .quotaUsedUp(quota ?? AIQuota(limit: 3, used: 3, remaining: 0,
                                                 resetsAt: AIQuota.nextMonthStart(after: now)))
        case (429, _): return .tooBusy
        case (503, _): return .notConfigured
        case (422, _): return .refused
        case (404, "unknown_key"?): return .unknownKey
        case (403, "not_this_mac"?): return .notThisMac
        case (403, "inactive"?): return .inactive
        // 400 (a request this build got wrong), 502 (Whop or Anthropic failed), proxies, garbage: server trouble.
        default: return .server
        }
    }

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }

    /// ISO 8601 dates, with or without fractional seconds ("2027-01-01T00:00:00Z", "…00:00.000Z").
    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { dateDecoder in
            let container = try dateDecoder.singleValueContainer()
            let text = try container.decode(String.self)
            let plain = ISO8601DateFormatter()
            plain.formatOptions = [.withInternetDateTime]
            if let date = plain.date(from: text) { return date }
            let fractional = ISO8601DateFormatter()
            fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = fractional.date(from: text) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not an ISO 8601 date: \(text)")
        }
        return decoder
    }
}
