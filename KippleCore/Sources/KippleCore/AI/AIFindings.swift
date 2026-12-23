import Foundation

/// AI analysis answers, turned into results the jar and the list show like any other space hog.
public struct AIFindingsResult: Sendable {
    /// ai-review (risk .review, fix .trash) and ai-keep (risk .guideOnly, fix .guide), each only when not empty.
    public var results: [CulpritResult]
    /// For PathGuard: ai-review with `paths` = the exact removable member paths. Empty when nothing is removable.
    public var culprits: [Culprit]
    public var analyzedAt: Date

    public init(results: [CulpritResult], culprits: [Culprit], analyzedAt: Date) {
        self.results = results
        self.culprits = culprits
        self.analyzedAt = analyzedAt
    }
}

/// The safety rules of docs/ai-analysis.md, in one place:
///
/// - Only "rebuildable" or "not needed" with high or medium confidence become removable (ai-review). Everything
///   else (keep, unsure, low confidence) is explained in ai-keep, which can't remove anything.
/// - Nothing is ever pre-selected, and ai-review is a review culprit, never safe: it's never part of
///   "Clean up safe items" or emergency mode.
/// - ai-review's allow-list is exactly the analyzed folders, nothing above or beside them, and every item is
///   checked with PathGuard before it's offered; anything it refuses moves to ai-keep.
/// - Verdicts for ids that weren't asked about are ignored; candidates without a verdict are left out.
/// - Members that no longer exist (or have become symlinks) are dropped.
public enum AIFindings {
    public static let reviewCulpritID = "ai-review"
    public static let keepCulpritID = "ai-keep"

    public static func build(candidates: [SpaceCandidate], verdicts: [AIVerdict], analyzedAt: Date = Date(),
                             home: URL = FileManager.default.homeDirectoryForCurrentUser) -> AIFindingsResult {
        let asked = Set(candidates.map(\.id))
        var byID: [String: AIVerdict] = [:]
        for v in verdicts where asked.contains(v.id) && byID[v.id] == nil {
            byID[v.id] = clamped(v)
        }

        var removable: [ScanItem] = []
        var keep: [ScanItem] = []
        for candidate in candidates {
            guard let verdict = byID[candidate.id] else { continue }   // not analyzed is not "safe"
            for member in candidate.members {
                guard let found = item(for: member, in: candidate, verdict: verdict) else { continue }
                if verdict.isRemovable && !hasPatternCharacters(member.path) {
                    removable.append(found)
                } else {
                    keep.append(found)
                }
            }
        }

        // PathGuard decides: what it refuses can't be offered for removal.
        let guarded = PathGuard(culprits: [reviewCulprit(paths: removable.compactMap { $0.url?.path })], home: home)
        var allowed: [ScanItem] = []
        for item in removable {
            if let url = item.url, guarded.check(url, culpritID: reviewCulpritID).isAllowed {
                allowed.append(item)
            } else {
                keep.append(item)
            }
        }

        let review = reviewCulprit(paths: allowed.compactMap { $0.url?.path })
        var results: [CulpritResult] = []
        if !allowed.isEmpty {
            results.append(CulpritResult(culprit: review, status: .found, items: allowed.sorted(by: biggestFirst)))
        }
        if !keep.isEmpty {
            results.append(CulpritResult(culprit: keepCulprit, status: .found, items: keep.sorted(by: biggestFirst)))
        }
        return AIFindingsResult(results: results, culprits: allowed.isEmpty ? [] : [review], analyzedAt: analyzedAt)
    }

    // MARK: - Items

    static func item(for member: URL, in candidate: SpaceCandidate, verdict: AIVerdict) -> ScanItem? {
        // Gone, or replaced by a link since the analysis: nothing to show.
        guard let values = try? member.resourceValues(forKeys: [.isSymbolicLinkKey]),
              values.isSymbolicLink != true else { return nil }
        let title = candidate.kind == .group ? "\(verdict.title): \(member.lastPathComponent)" : verdict.title
        return ScanItem(
            id: member.path,
            title: title,
            subtitle: subtitle(for: verdict),
            url: member,
            bytes: SizeMeasurer.measure(member).allocatedBytes,
            modified: DiskScanner.modificationDate(member),
            isSuggested: false,
            explanation: [verdict.whatItIs, verdict.comesBack, verdict.advice]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
        )
    }

    static func subtitle(for verdict: AIVerdict) -> String {
        guard verdict.isRemovable else {
            switch verdict.verdict {
            case .keep: return "AI says keep"
            case .unsure, .rebuildable, .notNeeded: return "AI isn't sure"
            }
        }
        let label = verdict.verdict == .rebuildable ? "Rebuildable" : "Not needed"
        return verdict.comesBack.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? label : "\(label) · Comes back by itself"
    }

    /// Glob characters (and fnmatch's escape) in a path would let PathGuard's pattern match more than this one
    /// folder. Such folders are never removable from here.
    static func hasPatternCharacters(_ path: String) -> Bool {
        PathPattern.hasGlob(path) || path.contains("\\")
    }

    static func biggestFirst(_ a: ScanItem, _ b: ScanItem) -> Bool {
        a.bytes != b.bytes ? a.bytes > b.bytes : a.id < b.id
    }

    /// The server checks these too; the app doesn't rely on it.
    static func clamped(_ v: AIVerdict) -> AIVerdict {
        var v = v
        let title = v.title.trimmingCharacters(in: .whitespacesAndNewlines)
        v.title = AIWire.clamp(title.isEmpty ? "Big folder" : title, 60)
        v.whatItIs = AIWire.clamp(v.whatItIs, 400)
        v.comesBack = AIWire.clamp(v.comesBack, 200)
        v.advice = AIWire.clamp(v.advice, 300)
        return v
    }

    // MARK: - Culprits

    static func reviewCulprit(paths: [String]) -> Culprit {
        Culprit(
            id: reviewCulpritID,
            name: "Found by AI analysis",
            category: .aiAnalysis,
            symbol: "sparkles",
            summary: "Big folders Kipple didn't know, that AI analysis says can be rebuilt or aren't needed.",
            explanation: "Kipple's own list didn't recognise these folders, so it asked AI analysis what they are. "
                + "The AI only saw names, sizes and dates, never what's inside your files. It says each of these "
                + "can be rebuilt or isn't needed anymore, but it can be wrong: read what it says about each one. "
                + "Nothing is selected for you. Tick only what you're sure about; it goes to the Trash, and Put "
                + "Back in the Trash brings it back.",
            risk: .review,
            fix: .trash,
            detector: .paths,
            itemize: .whole,
            paths: paths
        )
    }

    static let keepCulprit = Culprit(
        id: keepCulpritID,
        name: "AI analysis: keep",
        category: .aiAnalysis,
        symbol: "sparkles",
        summary: "Big folders AI analysis says to keep, or isn't sure about.",
        explanation: "Kipple's own list didn't recognise these folders, so it asked AI analysis what they are. "
            + "The AI says to keep them, or wasn't sure enough to call them safe to remove. Kipple explains them "
            + "here and never removes them.",
        risk: .guideOnly,
        fix: .guide,
        detector: .paths,
        itemize: .whole,
        paths: [],
        guideSteps: [
            "Kipple leaves these folders alone.",
            "If you still want to free space here, click Show in Finder and look inside first.",
            "Only remove what you know you don't need. The app that made it may need it to work.",
        ]
    )
}
