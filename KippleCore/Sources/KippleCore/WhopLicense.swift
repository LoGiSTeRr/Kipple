import Foundation
import Security

// MARK: - Storage

/// The key Kipple remembers, when the license server last confirmed it, and (if it last said no) why.
/// A refusal never deletes the key: a server hiccup heals at the next daily check, and the user can see why.
public struct LicenseRecord: Codable, Sendable, Equatable {
    public var key: String
    public var lastConfirmed: Date
    /// The Mac it was confirmed on (a copy restored onto another Mac checks again right away).
    public var machine: String?
    /// "invalid", "inactive" or "other_mac" when the server's last answer was no.
    public var refused: String?
    /// When that answer came (refused keys are asked about again about daily).
    public var lastAttempt: Date?

    public init(key: String, lastConfirmed: Date, machine: String? = nil, refused: String? = nil, lastAttempt: Date? = nil) {
        self.key = key
        self.lastConfirmed = lastConfirmed
        self.machine = machine
        self.refused = refused
        self.lastAttempt = lastAttempt
    }
}

public protocol LicenseStore: Sendable {
    func load() -> LicenseRecord?
    /// False if the record couldn't be stored.
    @discardableResult func save(_ record: LicenseRecord?) -> Bool
}

/// The license in the Keychain (the app's own item; nothing else is read).
public struct KeychainLicenseStore: LicenseStore {
    private let service: String
    private let account = "license"

    public init(service: String = "app.kipple.license") {
        self.service = service
    }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    public func load() -> LicenseRecord? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return try? JSONDecoder().decode(LicenseRecord.self, from: data)
    }

    /// Updates the item in place (never delete-then-add, which could lose the key in between).
    @discardableResult public func save(_ record: LicenseRecord?) -> Bool {
        guard let record else {
            let deleted = SecItemDelete(query as CFDictionary)
            return deleted == errSecSuccess || deleted == errSecItemNotFound
        }
        guard let data = try? JSONEncoder().encode(record) else { return false }
        let updated = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updated == errSecSuccess { return true }
        guard updated == errSecItemNotFound else { return false }
        var q = query
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
}

/// For tests (and anywhere a plain store is enough).
public struct UserDefaultsLicenseStore: LicenseStore, @unchecked Sendable {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults, key: String = "kipple.license.record") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> LicenseRecord? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(LicenseRecord.self, from: $0) }
    }

    @discardableResult public func save(_ record: LicenseRecord?) -> Bool {
        if let record, let data = try? JSONEncoder().encode(record) {
            defaults.set(data, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
        return true
    }
}

// MARK: - Transport

public protocol LicenseTransport: Sendable {
    /// POST a JSON body; returns the HTTP status and the body.
    func post(_ url: URL, body: Data) async throws -> (status: Int, data: Data)
    /// The same with extra request headers (own-key AI analysis talks to Anthropic with its own headers).
    /// Transports that only implement `post(_:body:)` get a default that drops the headers.
    func post(_ url: URL, body: Data, headers: [String: String]) async throws -> (status: Int, data: Data)
}

extension LicenseTransport {
    public func post(_ url: URL, body: Data, headers: [String: String]) async throws -> (status: Int, data: Data) {
        try await post(url, body: body)
    }
}

public struct URLSessionLicenseTransport: LicenseTransport {
    /// Seconds before a request gives up. License checks are quick; AI analysis waits for the model (150 s).
    public let timeout: TimeInterval

    public init(timeout: TimeInterval = 15) {
        self.timeout = timeout
    }

    public func post(_ url: URL, body: Data) async throws -> (status: Int, data: Data) {
        try await post(url, body: body, headers: [:])
    }

    public func post(_ url: URL, body: Data, headers: [String: String]) async throws -> (status: Int, data: Data) {
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (name, value) in headers.sorted(by: { $0.key < $1.key }) {
            request.setValue(value, forHTTPHeaderField: name)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, data)
    }
}

// MARK: - Whop

/// Pro through Whop, checked by Kipple's own license server (server/license), never by Whop's API directly:
/// Whop's API key can change every membership, so it lives on the server, not in the app.
///
/// - Activation binds the key to this Mac (a hash of its hardware ID; the ID itself never leaves the Mac).
/// - After that Kipple works offline: it re-confirms about once a week, and if the server can't be reached
///   it keeps Pro for a month before asking again. A refund or a move to another Mac turns Pro off.
public actor WhopLicenseService: LicenseService {
    public static let recheckAfter: TimeInterval = 7 * 86_400
    public static let offlineGrace: TimeInterval = 30 * 86_400

    private let endpoint: URL
    private let machine: String
    private let store: any LicenseStore
    private let transport: any LicenseTransport
    private let now: @Sendable () -> Date

    public init(endpoint: URL, machine: String, store: any LicenseStore,
                transport: any LicenseTransport = URLSessionLicenseTransport(),
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.endpoint = endpoint
        self.machine = machine
        self.store = store
        self.transport = transport
        self.now = now
    }

    public static let refusedRecheck: TimeInterval = 86_400

    public func currentState() async -> LicenseState {
        guard let record = store.load() else { return .free }
        let current = now()
        let age = current.timeIntervalSince(record.lastConfirmed)
        // A clock set back makes the age negative: that's overdue, not fresh.
        let fresh = age >= 0 && age < Self.recheckAfter
        let otherMac = record.machine != nil && record.machine != machine
        if let _ = record.refused {
            let since = current.timeIntervalSince(record.lastAttempt ?? record.lastConfirmed)
            if since >= 0 && since < Self.refusedRecheck && !otherMac { return .free }
        } else if fresh && !otherMac {
            return .pro(licensee: Self.label(record.key))
        }
        switch await check(record.key) {
        case .valid:
            keep(record, as: LicenseRecord(key: record.key, lastConfirmed: current, machine: machine))
            return .pro(licensee: Self.label(record.key))
        case .refused(let error):
            var refused = record
            refused.refused = Self.code(error)
            refused.lastAttempt = current
            keep(record, as: refused)
            return .free
        case .unreachable:
            guard record.refused == nil, !otherMac else { return .free }
            return age >= 0 && age < Self.offlineGrace ? .pro(licensee: Self.label(record.key)) : .free
        }
    }

    /// Why the remembered key isn't Pro right now, for Settings and the license sheet. Nil when it is, or
    /// when there's no key.
    public func rememberedKey() async -> String? { store.load()?.key }

    public func forget() async { store.save(nil) }

    public func problem() async -> LicenseError? {
        guard let record = store.load() else { return nil }
        if let refused = record.refused { return Self.error(refused) }
        let age = now().timeIntervalSince(record.lastConfirmed)
        return age >= Self.offlineGrace ? .network("not confirmed for a month") : nil
    }

    /// Saves `new` only if the stored key is still the one this check was about (a key activated meanwhile wins).
    private func keep(_ old: LicenseRecord, as new: LicenseRecord) {
        guard store.load()?.key == old.key else { return }
        store.save(new)
    }

    static func code(_ error: LicenseError) -> String {
        switch error {
        case .inactive: "inactive"
        case .inUseElsewhere: "other_mac"
        default: "invalid"
        }
    }

    static func error(_ code: String) -> LicenseError {
        switch code {
        case "inactive": .inactive
        case "other_mac": .inUseElsewhere
        default: .invalidKey
        }
    }

    public func activate(key raw: String) async throws -> LicenseState {
        // Keys pasted from an email can carry spaces or line breaks; none belong in a key.
        let key = raw.components(separatedBy: .whitespacesAndNewlines).joined()
        guard Self.isPlausible(key) else { throw LicenseError.invalidKey }
        switch await check(key) {
        case .valid:
            guard store.save(LicenseRecord(key: key, lastConfirmed: now(), machine: machine)) else { throw LicenseError.couldNotSave }
            return .pro(licensee: Self.label(key))
        case .refused(let error):
            throw error
        case .unreachable(let why):
            throw LicenseError.network(why)
        }
    }

    /// Frees the key on the server (so it can move to another Mac), then forgets it here. If the server can't be
    /// reached, the key stays: forgetting it here while the server still binds it to this Mac would leave the
    /// user unable to use it anywhere until support steps in.
    @discardableResult public func deactivate() async -> Bool {
        guard let record = store.load() else { return true }
        let reply = try? await transport.post(endpoint.appending(path: "v1/deactivate"), body: body(record.key))
        guard let reply, reply.status == 200 else { return false }
        store.save(nil)
        return true
    }

    // MARK: Helpers

    enum Outcome: Equatable {
        case valid
        case refused(LicenseError)
        case unreachable(String)
    }

    private struct Reply: Decodable {
        var ok: Bool
        var reason: String?
    }

    func check(_ key: String) async -> Outcome {
        do {
            let (status, data) = try await transport.post(endpoint.appending(path: "v1/activate"), body: body(key))
            let reply = try? JSONDecoder().decode(Reply.self, from: data)
            switch (status, reply?.reason) {
            case (200, _) where reply?.ok == true: return .valid
            case (404, "unknown_key"?), (400, "bad_request"?): return .refused(.invalidKey)
            case (403, "inactive"?): return .refused(.inactive)
            case (409, "other_mac"?): return .refused(.inUseElsewhere)
            // Anything else (server down, Whop trouble, a proxy page) is not proof the key is bad.
            default: return .unreachable("the license server answered \(status)")
            }
        } catch {
            return .unreachable(error.localizedDescription)
        }
    }

    private func body(_ key: String) -> Data {
        (try? JSONEncoder().encode(["key": key, "machine": machine])) ?? Data()
    }

    /// Same shape the server accepts, so typos are caught without a network call.
    public static func isPlausible(_ key: String) -> Bool {
        key.range(of: #"^[A-Za-z0-9_-]{6,128}$"#, options: .regularExpression) != nil
    }

    /// What Settings shows: never the whole key.
    public static func label(_ key: String) -> String { "key ending \(key.suffix(4))" }
}

/// For a release build without a license server: Pro can't be unlocked by any key.
public struct UnconfiguredLicenseService: LicenseService {
    public init() {}
    public func currentState() async -> LicenseState { .free }
    public func activate(key: String) async throws -> LicenseState { throw LicenseError.notConfigured }
    @discardableResult public func deactivate() async -> Bool { true }
}
