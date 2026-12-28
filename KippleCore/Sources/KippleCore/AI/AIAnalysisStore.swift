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

    /// What this analysis said about these folders, under their new ids: only for the very same folders, not for one
    /// made again under the same name.
    public func answers(for folders: [SpaceCandidate]) -> [AIVerdict] {
        folders.compactMap { folder in
            guard !folder.memberIdentities.isEmpty,
                  let same = candidates.first(where: {
                      $0.kind == folder.kind && $0.url == folder.url && $0.members == folder.members
                          && $0.memberIdentities == folder.memberIdentities
                  }),
                  var verdict = verdicts.first(where: { $0.id == same.id }) else { return nil }
            verdict.id = folder.id
            return verdict
        }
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
