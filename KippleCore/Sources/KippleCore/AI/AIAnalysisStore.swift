import Foundation

/// The last analysis, kept for the next launch: what was asked and what came back.
public struct AIAnalysisRecord: Codable, Sendable, Equatable {
    /// When the oldest answer in it was given: that's what the 30 days count from.
    public var analyzedAt: Date
    public var candidates: [SpaceCandidate]
    public var verdicts: [AIVerdict]
    /// The last time AI was asked about what's new, when that was later. Nil in records from before this existed.
    public var askedAt: Date?

    public init(analyzedAt: Date, candidates: [SpaceCandidate], verdicts: [AIVerdict], askedAt: Date? = nil) {
        self.analyzedAt = analyzedAt
        self.candidates = candidates
        self.verdicts = verdicts
        self.askedAt = askedAt
    }

    // MARK: A later scan

    /// How long a folder that was deleted and made again (a build folder, say) waits before AI is asked about it by
    /// itself. Without this, the same folder could cost a credit at every scan.
    public static let remadeFoldersWait: TimeInterval = 86_400

    /// The folders a later scan found that are worth asking about: ones this analysis never heard of, and groups that
    /// have grown by at least `minimumBytes` since. A folder AI had no answer for isn't asked about again.
    public func newFolders(in folders: [SpaceCandidate], minimumBytes: Int64, now: Date = Date()) -> [SpaceCandidate] {
        var asked: [String: String] = [:]   // path → which folder it was
        for candidate in candidates {
            for (index, member) in candidate.members.enumerated() {
                asked[member.path] = index < candidate.memberIdentities.count ? candidate.memberIdentities[index] : ""
            }
        }
        let remadeCount = now.timeIntervalSince(askedAt ?? analyzedAt) >= Self.remadeFoldersWait
        return folders.filter { folder in
            var new: Int64 = 0
            for (index, member) in folder.members.enumerated() {
                let identity = index < folder.memberIdentities.count ? folder.memberIdentities[index] : ""
                if let before = asked[member.path] {
                    let remade = !before.isEmpty && !identity.isEmpty && before != identity
                    guard remade && remadeCount else { continue }
                }
                if index < folder.memberBytes.count {
                    new += folder.memberBytes[index]
                } else if folder.members.count == 1 {
                    new += folder.bytes
                }
            }
            return new >= minimumBytes
        }
    }

    /// This analysis with the answers about what's new added. Earlier answers stay, except about the folders that were
    /// just asked about; earlier folders that are gone from the disk are dropped.
    public func adding(_ folders: [SpaceCandidate], verdicts new: [AIVerdict], now: Date = Date()) -> AIAnalysisRecord {
        let asked = Set(folders.flatMap { $0.members.map(\.path) })
        var keptFolders: [SpaceCandidate] = []
        var keptVerdicts: [AIVerdict] = []
        for (index, folder) in candidates.enumerated() {
            guard !folder.members.contains(where: { asked.contains($0.path) }),
                  folder.members.contains(where: { FileManager.default.fileExists(atPath: $0.path) }) else { continue }
            // Every search numbers its folders from c1 again.
            var kept = folder
            kept.id = "earlier\(index + 1)"
            keptFolders.append(kept)
            if var verdict = verdicts.first(where: { $0.id == folder.id }) {
                verdict.id = kept.id
                keptVerdicts.append(verdict)
            }
        }
        return AIAnalysisRecord(analyzedAt: keptFolders.isEmpty ? now : analyzedAt, candidates: folders + keptFolders,
                                verdicts: new + keptVerdicts, askedAt: now)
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
