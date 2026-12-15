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
        case .network: "Couldn't reach Kipple's license server. Check that you're online, then try again."
        case .inactive: "This license is no longer active (the purchase was refunded or has ended)."
        case .inUseElsewhere: "This key is already in use on every Mac it covers (one Mac, or three with a family license). On a Mac that no longer needs it, choose Remove License from This Mac in Settings. Stuck? Email hello@kippleclean.app and we'll free it."
        case .notConfigured: "License checks aren't set up in this build of Kipple."
        case .couldNotSave: "Your key is valid, but macOS wouldn't let Kipple save it in the Keychain. Try again, or restart your Mac if it keeps happening."
        }
    }
}

/// Plug a payment provider in here (Paddle, Lemon Squeezy, Gumroad…).
/// The only network calls Kipple is allowed to make are license checks and update checks.
public protocol LicenseService: Sendable {
    func currentState() async -> LicenseState
    func activate(key: String) async throws -> LicenseState
    /// Frees the key for another Mac. False when the license server couldn't be reached: the key then stays
    /// on this Mac (still bound on the server), so the user can try again online instead of being locked out.
    @discardableResult func deactivate() async -> Bool
}

/// Stub used until a payment provider is wired up.
/// Accepts any key shaped like `KIPPLE-XXXX-XXXX-XXXX-XXXX` and stores it locally. Makes no network calls.
/// ⚠️ Replace before shipping, or everyone gets Pro for free.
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

    public static func isWellFormed(_ key: String) -> Bool {
        key.range(of: #"^KIPPLE(-[A-Z0-9]{4}){4}$"#, options: .regularExpression) != nil
    }
}
