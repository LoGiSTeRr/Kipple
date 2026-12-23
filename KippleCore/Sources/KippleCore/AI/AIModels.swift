import Foundation

// MARK: - Verdicts

/// What the AI says a folder is good for. Wire names as in docs/ai-analysis.md.
public enum AIVerdictKind: String, Codable, Sendable {
    case rebuildable
    case notNeeded = "not_needed"
    case keep
    case unsure
}

public enum AIConfidence: String, Codable, Sendable {
    case high, medium, low
}

/// The AI's answer about one folder (or group of folders), by digest id.
public struct AIVerdict: Codable, Sendable, Equatable, Identifiable {
    public var id, title, whatItIs: String
    public var verdict: AIVerdictKind
    public var confidence: AIConfidence
    /// How it comes back by itself; "" when it doesn't.
    public var comesBack, advice: String

    public init(id: String, title: String, whatItIs: String, verdict: AIVerdictKind, confidence: AIConfidence,
                comesBack: String, advice: String) {
        self.id = id
        self.title = title
        self.whatItIs = whatItIs
        self.verdict = verdict
        self.confidence = confidence
        self.comesBack = comesBack
        self.advice = advice
    }

    /// Only these may ever become removable (safety rule 3 in docs/ai-analysis.md).
    public var isRemovable: Bool {
        (verdict == .rebuildable || verdict == .notNeeded) && (confidence == .high || confidence == .medium)
    }
}

// MARK: - Quota

/// How many analyses this Mac has this month (calendar month, UTC).
public struct AIQuota: Codable, Sendable, Equatable {
    public var limit, used, remaining: Int
    /// When the count starts again (the first of next month, 00:00 UTC).
    public var resetsAt: Date

    public init(limit: Int, used: Int, remaining: Int, resetsAt: Date) {
        self.limit = limit
        self.used = used
        self.remaining = remaining
        self.resetsAt = resetsAt
    }

    /// What's left at `now`: the full limit again once `resetsAt` has passed (the server agrees at the next call).
    public func remaining(at now: Date) -> Int {
        now >= resetsAt ? max(0, self.limit) : max(0, self.remaining)
    }

    /// The first moment of the month after `date`, in UTC.
    static func nextMonthStart(after date: Date) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let parts = calendar.dateComponents([.year, .month], from: date)
        let start = calendar.date(from: parts) ?? date
        return calendar.date(byAdding: .month, value: 1, to: start) ?? date.addingTimeInterval(31 * 86_400)
    }
}

// MARK: - Errors

public enum AIAnalysisError: LocalizedError, Sendable, Equatable {
    /// AI analysis is part of Pro.
    case notPro
    /// The server has no AI set up (or no license server in this build).
    case notConfigured
    case unknownKey
    case inactive
    /// The key isn't bound to this Mac.
    case notThisMac
    case quotaUsedUp(AIQuota)
    /// The AI declined to answer. No analysis was used.
    case refused
    case network
    case server
    /// Everything big is already explained: nothing was sent and no analysis was used.
    case nothingToAnalyze
    /// Too many requests from this address at once.
    case tooBusy

    public var errorDescription: String? {
        switch self {
        case .notPro:
            "AI analysis is part of Kipple Pro."
        case .notConfigured:
            "AI analysis isn't available yet. Nothing was used; try again later."
        case .unknownKey:
            "Kipple's license server doesn't know this license key. Check it in Settings, then try again."
        case .inactive:
            "This license is no longer active (the purchase was refunded or has ended), so AI analysis is off."
        case .notThisMac:
            "Your license isn't active on this Mac. Activate it in Settings, then try AI analysis again."
        case .quotaUsedUp(let quota):
            "You've used this month's \(quota.limit == 1 ? "AI analysis" : "\(quota.limit) AI analyses"). The next one is ready on \(Self.day(quota.resetsAt))."
        case .refused:
            "The AI couldn't look at these folders this time. No analysis was used."
        case .network:
            "Couldn't reach Kipple's server. Check that you're online, then try again. No analysis was used."
        case .server:
            "Kipple's server is having trouble right now. Try again in a few minutes. No analysis was used."
        case .nothingToAnalyze:
            "Kipple already knows everything big on this Mac, so there's nothing for AI analysis to look at. No analysis was used."
        case .tooBusy:
            "Kipple's server is busy. Wait a minute, then try again. No analysis was used."
        }
    }

    /// "1 January" (or "January 1"), in the user's language. The month turns over at midnight UTC, so the day is
    /// the UTC one: the quota resets on the 1st, whatever the time zone.
    static func day(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(timeZone: TimeZone(secondsFromGMT: 0)!).day().month(.wide))
    }
}

// MARK: - Wire limits

/// String limits the server enforces (docs/ai-analysis.md). Counted in UTF-16 units, like JavaScript does.
enum AIWire {
    static func clamp(_ s: String, _ max: Int) -> String {
        guard s.utf16.count > max else { return s }
        var out = ""
        var used = 0
        let budget = Swift.max(0, max - 1)   // room for "…"
        for ch in s {
            let n = String(ch).utf16.count
            if used + n > budget { break }
            out.append(ch)
            used += n
        }
        return max > 0 ? out + "…" : ""
    }

    /// Like `clamp`, but keeps the end (for paths: the folder's own name matters most).
    static func clampKeepingEnd(_ s: String, _ max: Int) -> String {
        guard s.utf16.count > max else { return s }
        var out: [Character] = []
        var used = 0
        let budget = Swift.max(0, max - 1)
        for ch in s.reversed() {
            let n = String(ch).utf16.count
            if used + n > budget { break }
            out.append(ch)
            used += n
        }
        return max > 0 ? "…" + String(out.reversed()) : ""
    }
}
