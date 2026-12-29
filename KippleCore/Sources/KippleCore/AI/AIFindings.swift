import Foundation
import os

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
/// - Only "rebuildable" (saying how) or "not needed" with high or medium confidence become removable (ai-review).
///   Everything else (keep, unsure, low confidence) is explained in ai-keep, which can't remove anything.
/// - Kipple's own look inside (`FolderCheck`) can overrule the AI, never the other way round: a folder with keys, a
///   photo library, emails, a code project that exists only here or mostly the user's own files goes to ai-keep.
/// - Nothing is ever pre-selected, and ai-review is a review culprit, never safe: it's never part of
///   "Clean up safe items" or emergency mode.
/// - ai-review's allow-list is exactly the analyzed folders, nothing above or beside them, and every item is
///   checked with PathGuard before it's offered; anything it refuses moves to ai-keep.
/// - Verdicts for ids that weren't asked about are ignored; candidates without a verdict are left out.
/// - Members that no longer exist, have become symlinks, or were made again since the analysis are dropped.
public enum AIFindings {
    public static let reviewCulpritID = "ai-review"
    public static let keepCulpritID = "ai-keep"
    /// The subtitle of a folder the AI would let go, and Kipple doesn't.
    public static let keptSubtitle = "Kipple keeps this"

    /// One folder with its answer.
    private struct Job: Sendable {
        var url: URL
        var title: String
        var verdict: AIVerdict
        var identity: String?
        /// Why it can't be removed whatever is in it; nil when it may be (then Kipple looks inside).
        var refused: String?
        var mayGo: Bool { verdict.isRemovable && refused == nil }
    }

    public static func build(candidates: [SpaceCandidate], verdicts: [AIVerdict], analyzedAt: Date = Date(),
                             home: URL = FileManager.default.homeDirectoryForCurrentUser, now: Date = Date()) -> AIFindingsResult {
        let asked = Set(candidates.map(\.id))
        var byID: [String: AIVerdict] = [:]
        for v in verdicts where asked.contains(v.id) && byID[v.id] == nil {
            byID[v.id] = clamped(v)
        }

        var jobs: [Job] = []
        for candidate in candidates {
            guard let verdict = byID[candidate.id] else { continue }   // not analyzed is not "safe"
            let known = candidate.memberIdentities.count == candidate.members.count ? candidate.memberIdentities : []
            for (index, member) in candidate.members.enumerated() {
                // Gone, or replaced by a link: nothing to show. Another folder under the same name: not analyzed.
                guard let values = try? member.resourceValues(forKeys: [.isSymbolicLinkKey]),
                      values.isSymbolicLink != true else { continue }
                let identity = FolderWalk.identity(member)
                if !known.isEmpty, !known[index].isEmpty, known[index] != identity { continue }
                let title = candidate.kind == .group ? "\(verdict.title): \(member.lastPathComponent)" : verdict.title
                jobs.append(Job(url: member, title: title, verdict: verdict, identity: identity, refused: nil))
            }
        }

        // PathGuard decides first: what it refuses can't be offered for removal.
        let wanted = jobs.filter(\.mayGo).map(\.url.path).filter { !hasPatternCharacters($0) }
        let guarded = PathGuard(culprits: [reviewCulprit(paths: wanted)], home: home)
        for index in jobs.indices where jobs[index].mayGo {
            let url = jobs[index].url
            if hasPatternCharacters(url.path) {
                jobs[index].refused = "Its name has a character Kipple can't handle safely."
            } else if case .denied(let reason) = guarded.check(url, culpritID: reviewCulpritID) {
                jobs[index].refused = reason
            } else if let app = PrivatePlaces.name(for: url, home: home) {
                jobs[index].refused = "It belongs to \(app)."
            }
        }

        // Then Kipple looks inside, a few folders at a time.
        let all = jobs
        let originals = OriginalFiles(home: home, leavingOut: all.filter(\.mayGo).map(\.url.path))
        let looked = OSAllocatedUnfairLock<[Int: ScanItem]>(initialState: [:])
        let going = OSAllocatedUnfairLock<Set<Int>>(initialState: [])
        DispatchQueue.concurrentPerform(iterations: all.count) { index in
            let job = all[index]
            if job.mayGo {
                let check = FolderCheck.look(at: job.url, home: home, originals: originals, now: now)
                let found = item(for: job, bytes: check.bytes, newest: check.newest, keptBecause: check.keep,
                                 caution: check.caution)
                if check.keep == nil { going.withLock { _ = $0.insert(index) } }
                looked.withLock { $0[index] = found }
            } else {
                let size = SizeMeasurer.measure(job.url)
                let found = item(for: job, bytes: size.allocatedBytes, newest: size.newestModification,
                                 keptBecause: job.refused, caution: nil)
                looked.withLock { $0[index] = found }
            }
        }
        let items = looked.withLock { $0 }
        let removable = going.withLock { $0 }
        let allowed = all.indices.filter { removable.contains($0) }.compactMap { items[$0] }
        let keep = all.indices.filter { !removable.contains($0) }.compactMap { items[$0] }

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

    private static func item(for job: Job, bytes: Int64, newest: TimeInterval, keptBecause: String?, caution: String?) -> ScanItem {
        let verdict = job.verdict
        // Kept by Kipple: what it is, and why it stays. The AI's "comes back" and advice would say the opposite.
        let texts = keptBecause.map { [verdict.whatItIs, $0 + " Kipple leaves it alone."] }
            ?? [verdict.whatItIs, verdict.comesBack, verdict.advice]
        return ScanItem(
            id: job.url.path,
            title: job.title,
            subtitle: keptBecause == nil ? subtitle(for: verdict) : keptSubtitle,
            url: job.url,
            token: job.identity,
            bytes: bytes,
            modified: newest > 0 ? Date(timeIntervalSince1970: newest) : DiskScanner.modificationDate(job.url),
            isSuggested: false,
            explanation: texts
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: " "),
            caution: caution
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
            explanation: "Kipple's own list didn't recognize these folders, so it asked AI analysis what they are. "
                + "The AI only saw names, sizes and dates, never what's inside your files. It says each of these "
                + "can be rebuilt or isn't needed anymore, but it can be wrong: read what it says about each one. "
                + "Kipple also looked inside each folder on this Mac, and keeps the ones with your own files in them. "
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
        summary: "Big folders to keep, or that AI analysis isn't sure about.",
        explanation: "Kipple's own list didn't recognize these folders, so it asked AI analysis what they are. "
            + "The AI says to keep them, or wasn't sure enough to call them safe to remove, or Kipple found something "
            + "in them that's worth keeping. Kipple explains them here and never removes them.",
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
