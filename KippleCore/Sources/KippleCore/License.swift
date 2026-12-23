import Foundation

public enum LicenseState: Sendable, Equatable {
    case free
    case pro(licensee: String)

    public var isPro: Bool {
        if case .pro = self { return true }
        return false
    }
}

public enum LicenseError: LocalizedError, Sendable, Equatable {
    case invalidKey
    case network(String)
    /// The purchase was refunded, or the membership ended.
    case inactive
    /// The key is active on another Mac.
    case inUseElsewhere
    /// This build has no license server (a release must never fall back to accepting any key).
    case notConfigured
    /// The key checked out, but this Mac's Keychain wouldn't keep it.
    case couldNotSave

    public var errorDescription: String? {
        switch self {
        case .invalidKey: "That license key doesn't look right. Check for typos and try again."
        case .network(let why) where why.hasPrefix("the license server answered"):
            "Kipple's license server is having trouble right now. Try again in a few minutes; your purchase is safe."
        case .network(let why) where why == "not confirmed for a month":
            "Kipple hasn't been able to check your license for a month. Connect to the internet and it turns Pro back on by itself."
        case .network: "Couldn't reach Kipple's license server. Check that you're online, then try again."
        case .inactive: "This license is no longer active (the purchase was refunded or has ended)."
        case .inUseElsewhere: "This key is already in use on every Mac it covers (one Mac, or three with a family license). On a Mac that no longer needs it, choose Remove License from This Mac in Settings. Old Mac gone or not at hand? Use Help › Talk to Daniel (or email hello@kippleclean.app) and he'll free it, usually within a day."
        case .notConfigured: "License checks aren't set up in this build of Kipple."
        case .couldNotSave: "Your key is valid, but macOS wouldn't let Kipple save it in the Keychain. Try again, or restart your Mac if it keeps happening."
        }
    }
}

/// Plug a payment provider in here (Paddle, Lemon Squeezy, Gumroad…).
/// The only network calls Kipple is allowed to make are license checks, update checks and AI analysis
/// (only when the user turned it on: AIAnalysisClient through the same license server, or OwnKeyAnalyzer straight
/// to Anthropic with the user's own API key).
public protocol LicenseService: Sendable {
    func currentState() async -> LicenseState
    func activate(key: String) async throws -> LicenseState
    /// Frees the key for another Mac. False when the license server couldn't be reached: the key then stays
    /// on this Mac (still bound on the server), so the user can try again online instead of being locked out.
    @discardableResult func deactivate() async -> Bool
    /// Why a remembered key isn't Pro right now (refused, or unchecked for too long). Nil otherwise.
    func problem() async -> LicenseError?
    /// The key Kipple remembers on this Mac, so a refused one can be checked again without finding the email.
    func rememberedKey() async -> String?
    /// Drop a key this Mac remembers but that no longer works (refunded, refused), without asking the server.
    func forget() async
}

public extension LicenseService {
    func problem() async -> LicenseError? { nil }
    func rememberedKey() async -> String? { nil }
    func forget() async {}
}

/// The testers' and developers' license: only the published test key unlocks Pro, stored locally, no network.
/// Release builds never use it (Services.swift). It accepts that one key and nothing else, so a public test
/// build can't be unlocked by any made-up key of the right shape.
public actor StubLicenseService: LicenseService {
    private let defaults: UserDefaults
    private let key = "kipple.license.key"

    public init(suiteName: String? = nil) {
        defaults = suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    public func currentState() -> LicenseState {
        guard let stored = defaults.string(forKey: key), Self.isWellFormed(stored) else { return .free }
        return .pro(licensee: "License \(stored.suffix(4))")
    }

    public func activate(key raw: String) throws -> LicenseState {
        let candidate = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard Self.isWellFormed(candidate) else { throw LicenseError.invalidKey }
        defaults.set(candidate, forKey: key)
        return currentState()
    }

    @discardableResult public func deactivate() -> Bool {
        defaults.removeObject(forKey: key)
        return true
    }

    public static let testKey = "KIPPLE-TEST-0000-0000-0000"

    public static func isWellFormed(_ key: String) -> Bool { key == testKey }
}
