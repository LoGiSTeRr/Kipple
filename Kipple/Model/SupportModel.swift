import SwiftUI
import AppKit
import UserNotifications
import KippleCore

/// One message in the "Talk to Daniel" conversation.
struct SupportMessage: Identifiable, Codable, Equatable, Sendable {
    let id: String
    /// "you" or "daniel".
    let from: String
    let text: String
    let at: String

    var isMine: Bool { from == "you" }
    var date: Date? { ISO8601DateFormatter.withFractions.date(from: at) ?? ISO8601DateFormatter().date(from: at) }
}

private extension ISO8601DateFormatter {
    nonisolated(unsafe) static let withFractions: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
}

private struct ThreadResponse: Decodable {
    var ok: Bool
    var messages: [SupportMessage]?
    var email: String?
    /// Why the server said no: too_long, bad_email, slow_down, full, bad_request…
    var reason: String?
    var retryAfter: Int?
}

/// "Talk to Daniel": write to the founder from inside the app, no account, nothing to fill in but the message.
/// Replies come back into this tab (and by email, when the person left one). See server/support.
@MainActor
@Observable
final class SupportModel {
    /// Kept on this Mac too, so the conversation is there offline and at launch, before the server answers.
    var messages: [SupportMessage] = SupportModel.cached() {
        didSet { SupportModel.cache(messages) }
    }
    var draft: String = UserDefaults.standard.string(forKey: "supportDraft") ?? "" {
        didSet { UserDefaults.standard.set(draft, forKey: "supportDraft") }
    }
    var email: String = UserDefaults.standard.string(forKey: Keys.email) ?? "" {
        didSet { UserDefaults.standard.set(email, forKey: Keys.email) }
    }
    /// Kipple's version, macOS, Free/Pro, Full Disk Access: helps answer, shown to the person before sending.
    var attachDetails: Bool = UserDefaults.standard.object(forKey: "supportAttachDetails") as? Bool ?? true {
        didSet { UserDefaults.standard.set(attachDetails, forKey: "supportAttachDetails") }
    }
    private(set) var sending = false
    var error: String?
    /// Replies the person hasn't seen yet (the sidebar badge).
    private(set) var unread = 0

    @ObservationIgnored weak var app: AppModel?
    @ObservationIgnored private var lastSeenID: String? = UserDefaults.standard.string(forKey: Keys.seen)

    private enum Keys {
        static let thread = "supportThread", email = "supportEmail", seen = "supportSeen", messages = "supportMessages"
    }

    nonisolated private static func cached() -> [SupportMessage] {
        guard let data = UserDefaults.standard.data(forKey: Keys.messages) else { return [] }
        return (try? JSONDecoder().decode([SupportMessage].self, from: data)) ?? []
    }

    nonisolated private static func cache(_ messages: [SupportMessage]) {
        #if DEBUG
        // Screenshots and flow tests load made-up conversations: never into the real defaults.
        if ProcessInfo.processInfo.environment["KIPPLE_RENDER_SCREENSHOTS"] != nil { return }
        #endif
        UserDefaults.standard.set(try? JSONEncoder().encode(messages), forKey: Keys.messages)
    }

    /// The support server (server/support). Empty in Info.plist: sending opens a pre-filled email instead.
    let endpoint: URL? = {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "KippleSupportServer") as? String,
              let url = URL(string: raw), url.scheme == "https" else { return nil }
        return url
    }()

    var isLive: Bool { endpoint != nil }
    var hasConversation: Bool { UserDefaults.standard.string(forKey: Keys.thread) != nil }

    /// The conversation's id: 32 random hex characters, made once. Knowing it is what lets you read it.
    private var threadID: String {
        if let id = UserDefaults.standard.string(forKey: Keys.thread) { return id }
        let id = (UUID().uuidString + UUID().uuidString).replacingOccurrences(of: "-", with: "").lowercased().prefix(32)
        UserDefaults.standard.set(String(id), forKey: Keys.thread)
        return String(id)
    }

    var emailLooksValid: Bool {
        let e = email.trimmingCharacters(in: .whitespaces)
        // The same rule as the server: no spaces, and none of <>(),;:" which only ever come from pasting "Name <a@b.c>".
        return e.isEmpty || e.range(of: #"^[^\s@<>(),;:"]+@[^\s@<>(),;:"]+\.[^\s@<>(),;:"]{2,}$"#, options: .regularExpression) != nil
    }

    /// The server takes up to 5,000 characters, counted the way it counts them.
    static let maxLength = 5000
    var draftLength: Int { draft.trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars.count }
    var tooLong: Bool { draftLength > Self.maxLength }

    var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !sending && emailLooksValid && !tooLong
    }

    /// What "Mac details" sends, so the person can see it.
    var details: [(String, String)] {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = "\(info["CFBundleShortVersionString"] as? String ?? "?") (\(info["CFBundleVersion"] as? String ?? "?"))"
        var out: [(String, String)] = [
            ("Kipple", version),
            ("macOS", ProcessInfo.processInfo.operatingSystemVersionString),
            ("Mac", Self.model),
        ]
        if let app {
            out.append(("Plan", app.isPro ? "Pro" : "Free"))
            out.append(("Full Disk Access", app.fullDiskAccess ? "on" : "off"))
            if let disk = app.disk { out.append(("Disk", "\(disk.availableBytes.byteString) free of \(disk.totalBytes.byteString)")) }
        }
        return out
    }

    private static let model: String = {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        guard size > 0 else { return "Mac" }
        var chars = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.model", &chars, &size, nil, 0)
        return String(cString: chars)
    }()

    // MARK: Talking to the server

    func refresh() async {
        guard let endpoint, hasConversation else { return }
        var request = URLRequest(url: endpoint.appendingPathComponent("v1/threads/\(threadID)"))
        request.timeoutInterval = 15
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let thread = try? JSONDecoder().decode(ThreadResponse.self, from: data), thread.ok else { return }
        let before = Set(messages.map(\.id))
        apply(thread)
        // A reply while the person is elsewhere (another app, or Kipple's window closed): tell them.
        let new = messages.filter { !$0.isMine && !before.contains($0.id) }
        if !before.isEmpty, let reply = new.last, unread > 0, !NSApp.isActive || app?.sidebarSelection != .support {
            Self.notify(reply)
        }
    }

    private static func notify(_ reply: SupportMessage) {
        let content = UNMutableNotificationContent()
        content.title = "Daniel replied"
        content.body = String(reply.text.prefix(180))
        content.sound = .default
        content.userInfo = ["support": true]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "support-\(reply.id)", content: content, trigger: nil),
                                               withCompletionHandler: nil)
    }

    /// Waiting for an answer: is the last message the person's own?
    var waitingForReply: Bool { messages.last?.isMine == true }

    func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canSend, !text.isEmpty else { return }
        guard let endpoint else {
            openMail(text)
            return
        }
        sending = true
        error = nil
        defer { sending = false }
        var request = URLRequest(url: endpoint.appendingPathComponent("v1/threads/\(threadID)/messages"))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Always sent: an empty one tells the server to stop emailing copies (the person cleared the field).
        var body: [String: Any] = ["text": text, "email": email.trimmingCharacters(in: .whitespaces)]
        if attachDetails { body["info"] = Dictionary(details, uniquingKeysWith: { a, _ in a }) }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let thread = try? JSONDecoder().decode(ThreadResponse.self, from: data)
            guard (response as? HTTPURLResponse)?.statusCode == 200, let thread, thread.ok else {
                error = Self.explain(thread?.reason)
                return
            }
            draft = ""
            apply(thread)
            markSeen()
        } catch let failure as URLError where failure.code == .timedOut {
            self.error = "Kipple's message server didn't answer in time. Your message is still here: try again in a moment, or send it by email."
        } catch {
            self.error = "You seem to be offline. Your message is still here: try again when you're back online."
        }
    }

    /// The server's reason, in words. The message itself always stays in the box.
    static func explain(_ reason: String?) -> String {
        switch reason {
        case "too_long":
            return "That's too long to send: please keep it under 5,000 characters. Pasting a log? Send the part with the error."
        case "bad_email":
            return "That email address doesn't look right. Fix it, or leave it empty: Daniel's reply will still appear here."
        case "slow_down":
            return "That's a lot of messages at once. Wait a minute, then send again. Your message is still here."
        case "full":
            return "This conversation is full. Please write to hello@kippleclean.app instead."
        default:
            return "Couldn't send it. Your message is still here: try again in a moment, or send it by email."
        }
    }

    /// The same message in the Mail app, when the server can't take it.
    func sendByEmail() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        openMail(text)
        error = nil
    }

    /// No server yet (or by choice): the same message, ready to send from the Mail app.
    private func openMail(_ text: String) {
        var body = text
        if attachDetails { body += "\n\n—\n" + details.map { "\($0.0): \($0.1)" }.joined(separator: "\n") }
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = "hello@kippleclean.app"
        parts.queryItems = [URLQueryItem(name: "subject", value: "Kipple: a message for Daniel"), URLQueryItem(name: "body", value: body)]
        if let url = parts.url, NSWorkspace.shared.open(url) { draft = "" }
    }

    private func apply(_ thread: ThreadResponse) {
        let incoming = thread.messages ?? []
        if incoming != messages { messages = incoming }
        let after = lastSeenID.flatMap { id in messages.firstIndex { $0.id == id } }.map { messages.index(after: $0) } ?? 0
        unread = messages[min(after, messages.count)...].filter { !$0.isMine }.count
    }

    /// The tab is open: everything in it has been seen.
    func markSeen() {
        lastSeenID = messages.last?.id
        UserDefaults.standard.set(lastSeenID, forKey: Keys.seen)
        unread = 0
    }

    /// From anywhere in the app ("Tell Daniel" next to an error): open the tab with a message started.
    func start(with text: String) {
        // An old draft is kept, and the new details go under it: neither is lost.
        let old = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        draft = old.isEmpty ? text : old + "\n\n" + text
        app?.sidebarSelection = .support
    }

    #if DEBUG
    /// CI screenshots: a conversation, no network.
    func loadPreview(_ preview: [SupportMessage], email: String = "") {
        messages = preview
        self.email = email
        unread = 0
    }
    #endif
}
