import Foundation

/// The last analysis, kept for the next launch: what was asked and what came back.
public struct AIAnalysisRecord: Codable, Sendable, Equatable {
    public var analyzedAt: Date
    public var candidates: [SpaceCandidate]
    public var verdicts: [AIVerdict]

    public init(analyzedAt: Date, candidates: [SpaceCandidate], verdicts: [AIVerdict]) {
        self.analyzedAt = analyzedAt
        self.candidates = candidates
        self.verdicts = verdicts
    }
}

/// Application Support/Kipple/ai-analysis.json. Members that no longer exist are dropped by `AIFindings.build`.
public struct AIAnalysisStore: Sendable {
    public let url: URL

    public init(url: URL = AppPaths.supportDirectory.appendingPathComponent("ai-analysis.json")) {
        self.url = url
    }

    /// Nil when there's none, or it can't be read.
    public func load() -> AIAnalysisRecord? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(AIAnalysisRecord.self, from: data)
    }

    /// Saves (atomically) or, with nil, forgets. False if it couldn't.
    @discardableResult public func save(_ record: AIAnalysisRecord?) -> Bool {
        guard let record else {
            guard FileManager.default.fileExists(atPath: url.path) else { return true }
            return (try? FileManager.default.removeItem(at: url)) != nil
        }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(record).write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
