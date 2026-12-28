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

    /// Only these may ever become removable (safety rule 3 in docs/ai-analysis.md). "It comes back" without saying
    /// how isn't an answer.
    public var isRemovable: Bool {
        guard confidence == .high || confidence == .medium else { return false }
        switch verdict {
        case .notNeeded: return true
        case .rebuildable: return !comesBack.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .keep, .unsure: return false
        }
    }
}

extension AIVerdict {
    /// A web address, or a command that removes or downloads something.
    static let instructionPattern = #"https?://|\bwww\.|\bsudo\b|\brm\s+-|\brm\s+[~/"']|\brmdir\b|\b(?:curl|wget)\s+(?:-|["']?http)|\bdiskutil\b|\bdefaults\s+delete\b|\s-delete\b|\|\s*(?:ba|z)?sh\b"#

    /// The same answer without the sentences that send people to a website or have them delete by hand. File names are
    /// part of what AI reads, so such a sentence can come from one; and deleting by hand skips the Trash and Put Back.
    /// "Run npm install" stays. When nothing is left that says what a folder is, the answer counts as "not sure".
    public var withoutInstructions: AIVerdict {
        var v = self
        v.title = Self.harmless(title)
        v.whatItIs = Self.harmless(whatItIs)
        v.comesBack = Self.harmless(comesBack)
        v.advice = Self.harmless(advice)
        if v.title.isEmpty || v.whatItIs.isEmpty {
            if v.title.isEmpty { v.title = "Not clear" }
            if v.whatItIs.isEmpty { v.whatItIs = "AI had no clear answer for this one." }
            v.verdict = .unsure
            v.confidence = .low
        }
        return v
    }

    static func harmless(_ text: String) -> String {
        func instructs(_ s: String) -> Bool {
            s.range(of: instructionPattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
        guard instructs(text) else { return text }
        return sentences(text).filter { !instructs($0) }.joined(separator: " ")
    }

    /// Split after ".", "!" or "?" with a space behind it, and at line breaks.
    static func sentences(_ text: String) -> [String] {
        var out: [String] = []
        var current = ""
        let characters = Array(text)
        for (i, ch) in characters.enumerated() {
            current.append(ch)
            let last = i + 1 == characters.count
            if ch.isNewline || (".!?".contains(ch) && (last || characters[i + 1].isWhitespace)) || last {
                let sentence = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !sentence.isEmpty { out.append(sentence) }
                current = ""
            }
        }
        return out
    }
}

// MARK: - Levels and credits

/// How hard the AI looks: Quick (Claude Haiku, the default) or Deep (Claude Opus).
public enum AILevel: String, Codable, Sendable, CaseIterable {
    case quick, deep
}

/// What the app shows next to the button. `estimate` is the typical charge, `reserve` the most one analysis can
/// cost (the server needs at least this many credits left to start one).
public struct AILevelInfo: Codable, Sendable, Equatable, Identifiable {
    public var id: AILevel
    public var label: String
    public var model: String
    public var estimate: Int
    public var reserve: Int

    public init(id: AILevel, label: String, model: String, estimate: Int, reserve: Int) {
        self.id = id
        self.label = label
        self.model = model
        self.estimate = estimate
        self.reserve = reserve
    }

    /// The levels in the bundled AIPrompt.json (the server's defaults too), used until the server answers and in
    /// own-key mode. Quick ≈ 1 credit (reserve 3), Deep ≈ 13 (reserve 40).
    public static let defaults: [AILevelInfo] = {
        let levels = (AIPrompt.loaded?.request.levels ?? []).compactMap { level -> AILevelInfo? in
            guard let id = AILevel(rawValue: level.id) else { return nil }
            return AILevelInfo(id: id, label: level.label, model: level.model, estimate: level.estimate,
                               reserve: level.reserve)
        }
        guard AILevel.allCases.allSatisfy({ id in levels.contains { $0.id == id } }) else {
            return AILevelInfo.fallbackDefaults
        }
        return levels
    }()

    /// Only if the bundled prompt couldn't be read (a broken build; the tests catch that).
    static let fallbackDefaults: [AILevelInfo] = [
        AILevelInfo(id: .quick, label: "Quick", model: "claude-haiku-5-5", estimate: 1, reserve: 3),
        AILevelInfo(id: .deep, label: "Deep", model: "claude-opus-5-5", estimate: 13, reserve: 40),
    ]
}

/// A license's AI credits (1 credit = $0.01 of Anthropic list price).
public struct AICredits: Codable, Sendable, Equatable {
    public var included, purchased, spent, remaining: Int

    public init(included: Int, purchased: Int, spent: Int, remaining: Int) {
        self.included = included
        self.purchased = purchased
        self.spent = spent
        self.remaining = remaining
    }
}

/// One finished analysis.
public struct AIAnalysisOutcome: Sendable, Equatable {
    public var verdicts: [AIVerdict]
    /// The balance after this analysis; nil in own-key mode (no credits involved).
    public var credits: AICredits?
    /// Credits this analysis cost (0 in own-key mode).
    public var charged: Int
    /// The model that answered (with a refusal fallback, not always the level's model).
    public var model: String
    /// The ids the AI gave no answer for, even when asked again.
    public var missing: [String]

    public init(verdicts: [AIVerdict], credits: AICredits?, charged: Int, model: String, missing: [String] = []) {
        self.verdicts = verdicts
        self.credits = credits
        self.charged = charged
        self.model = model
        self.missing = missing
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
    /// Not enough credits left for this level (the balance comes along).
    case noCredits(AICredits)
    /// Without Pro: this Mac has had its free analysis.
    case freeUsed
    /// The AI declined to answer. Nothing was charged.
    case refused
    case network
    case server
    /// Everything big is already explained: nothing was sent and nothing was charged.
    case nothingToAnalyze
    /// Too many requests from this address, or too many analyses today.
    case tooBusy
    /// Redeeming a credits pack: the code isn't a valid credits code.
    case unknownCode
    /// Redeeming a credits pack: the code was already used for another license.
    case codeUsed
    /// Own Anthropic key: Anthropic didn't accept it.
    case ownKeyInvalid
    /// Own Anthropic key: the Anthropic account has no credit left.
    case ownKeyNoBalance
    /// Own Anthropic key: Anthropic's rate limit for that account.
    case ownKeyRateLimited

    public var errorDescription: String? {
        switch self {
        case .notPro:
            "AI analysis is part of Kipple Pro."
        case .notConfigured:
            "AI analysis isn't available yet. No credits were used; try again later, or use your own Anthropic key in Settings › AI analysis."
        case .unknownKey:
            "Kipple's license server doesn't know this license key. Check it in Settings, then try again."
        case .inactive:
            "This license is no longer active (the purchase was refunded or has ended), so AI analysis is off."
        case .notThisMac:
            "Your license isn't active on this Mac. Activate it in Settings, then try AI analysis again."
        case .noCredits(let credits):
            credits.remaining > 0
                ? "You have \(credits.remaining == 1 ? "1 AI credit" : "\(credits.remaining) AI credits") left, not enough for this analysis. Buy more, use your own Anthropic key, or keep going without AI — scans and cleaning stay free."
                : "You've used your AI credits. Buy more, use your own Anthropic key, or keep going without AI — scans and cleaning stay free."
        case .freeUsed:
            "This Mac has had its free AI analysis. Kipple Pro includes 300 AI credits for more."
        case .refused:
            "The AI couldn't look at these folders this time. No credits were used."
        case .network:
            "Couldn't connect for AI analysis. Check that you're online, then try again. No credits were used."
        case .server:
            "AI analysis is having trouble right now. Try again in a few minutes. No credits were used."
        case .nothingToAnalyze:
            "Kipple already knows everything big on this Mac, so there's nothing for AI analysis to look at. No credits were used."
        case .tooBusy:
            "AI analysis is busy, or you've run a lot of analyses today. Wait a while, then try again. No credits were used."
        case .unknownCode:
            "That isn't a Kipple AI credits code. Check the code in your email, then try again."
        case .codeUsed:
            "That credits code has already been used for another license."
        case .ownKeyInvalid:
            "Anthropic didn't accept that API key. Check it in Settings › AI analysis."
        case .ownKeyNoBalance:
            "Your Anthropic account is out of credit. Add some at console.anthropic.com, or use Kipple's AI credits."
        case .ownKeyRateLimited:
            "Anthropic is limiting requests for your API key right now. Wait a minute, then try again."
        }
    }
}

extension AIAnalysisError {
    /// What to say when the free analysis didn't work: there are no credits to talk about, only whether it's still there.
    public var freeDescription: String {
        let kept = "Your free analysis is still there."
        switch self {
        case .notConfigured: return "AI analysis isn't available right now. Try again later. \(kept)"
        case .refused: return "The AI couldn't look at these folders this time. \(kept)"
        case .network: return "Couldn't connect for AI analysis. Check that you're online, then try again. \(kept)"
        case .nothingToAnalyze: return "Kipple already knows everything big on this Mac, so there's nothing for AI analysis to look at. \(kept)"
        case .tooBusy: return "AI analysis is busy right now. Wait a while, then try again. \(kept)"
        case .freeUsed: return errorDescription ?? ""
        default: return "AI analysis is having trouble right now. Try again in a few minutes. \(kept)"
        }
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
