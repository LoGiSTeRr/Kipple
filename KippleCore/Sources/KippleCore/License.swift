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

    public var errorDescription: String? {
        switch self {
        case .invalidKey: "That license key doesn't look right. Check for typos and try again."
        case .network(let m): "Couldn't check the license: \(m)"
        case .inactive: "This license is no longer active (the purchase was refunded or has ended)."
        case .inUseElsewhere: "This key is already active on another Mac. On that Mac, choose Remove License from This Mac in Settings, or reset the key from your Whop orders page. Stuck? Email hello@kipple.app and we'll free it."
        case .notConfigured: "License checks aren't set up in this build of Kipple."
        }
    }
}

/// Plug a payment provider in here (Paddle, Lemon Squeezy, Gumroad…).
/// The only network calls Kipple is allowed to make are license checks and update checks.
public protocol LicenseService: Sendable {
    func currentState() async -> LicenseState
    func activate(key: String) async throws -> LicenseState
    func deactivate() async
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

    public func deactivate() {
        defaults.removeObject(forKey: key)
    }

    public static func isWellFormed(_ key: String) -> Bool {
        key.range(of: #"^KIPPLE(-[A-Z0-9]{4}){4}$"#, options: .regularExpression) != nil
    }
}
