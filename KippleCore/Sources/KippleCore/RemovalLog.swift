import Foundation

public struct RemovalLogEntry: Codable, Sendable, Identifiable, Hashable {
    public enum Method: String, Codable, Sendable {
        /// Moved to the Trash by Kipple. Can be put back.
        case trash
        /// Moved to the Trash by Finder (needed a password).
        case trashWithFinder
        /// Removed by a built-in action; no Trash copy.
        case permanent
    }

    public var id: UUID
    public var date: Date
    public var culpritID: String
    public var culpritName: String
    public var itemTitle: String
    public var originalPath: String?
    public var trashedPath: String?
    public var bytes: Int64
    public var method: Method
    public var restored: Bool

    public init(id: UUID = UUID(), date: Date = Date(), culpritID: String, culpritName: String, itemTitle: String,
                originalPath: String?, trashedPath: String?, bytes: Int64, method: Method, restored: Bool = false) {
        self.id = id
        self.date = date
        self.culpritID = culpritID
        self.culpritName = culpritName
        self.itemTitle = itemTitle
        self.originalPath = originalPath
        self.trashedPath = trashedPath
        self.bytes = bytes
        self.method = method
        self.restored = restored
    }

    init(_ culprit: Culprit, _ item: ScanItem, trashedPath: String?, method: Method) {
        self.init(culpritID: culprit.id, culpritName: culprit.name, itemTitle: item.title,
                  originalPath: item.url?.path, trashedPath: trashedPath, bytes: item.bytes, method: method)
    }

    /// Can we still move it back?
    public var canPutBack: Bool {
        guard !restored, method == .trash, let trashedPath, let originalPath else { return false }
        return FileManager.default.fileExists(atPath: trashedPath) && !FileManager.default.fileExists(atPath: originalPath)
    }

    /// Still in the Trash, but something new sits at its old place (an app made the folder again).
    public var isStrandedInTrash: Bool {
        guard !restored, method == .trash, let trashedPath, let originalPath else { return false }
        return FileManager.default.fileExists(atPath: trashedPath) && FileManager.default.fileExists(atPath: originalPath)
    }

    /// Only things inside a Trash folder are moved back, and never through a symlink: a link planted in the
    /// Trash must not make Put Back write somewhere else.
    static func isSafeTrashCopy(_ path: String) -> Bool {
        let url = URL(fileURLWithPath: path)
        guard let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey]), values.isSymbolicLink != true else { return false }
        let comps = url.standardizedFileURL.pathComponents
        return comps.contains(".Trash") || comps.contains(".Trashes")
    }
}

/// A local record of everything Kipple removed. Never leaves the Mac.
public actor RemovalLog {
    public let fileURL: URL
    private var cache: [RemovalLogEntry]?

    public init(fileURL: URL = AppPaths.removalLog) {
        self.fileURL = fileURL
    }

    public func entries() -> [RemovalLogEntry] {
        load().sorted { $0.date > $1.date }
    }

    public func append(_ new: [RemovalLogEntry]) throws {
        guard !new.isEmpty else { return }
        // Entries older than a year that can't be put back any more are only history: let them go.
        let yearAgo = Date().addingTimeInterval(-365 * 86_400)
        var all = load().filter { $0.date > yearAgo || $0.canPutBack }
        all.append(contentsOf: new)
        try save(all)
    }

    /// Move an item back from the Trash to where it was.
    public func putBack(_ id: UUID) throws {
        var all = load()
        guard let i = all.firstIndex(where: { $0.id == id }), all[i].canPutBack,
              let from = all[i].trashedPath, let to = all[i].originalPath else {
            throw FixError.failed("This item can't be put back anymore.")
        }
        guard RemovalLogEntry.isSafeTrashCopy(from) else {
            throw FixError.failed("Kipple only puts back what it finds in the Trash. Use Finder's Put Back for this one.")
        }
        try FileManager.default.createDirectory(at: URL(fileURLWithPath: to).deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try FileManager.default.moveItem(atPath: from, toPath: to)
        all[i].restored = true
        try save(all)
    }

    private func load() -> [RemovalLogEntry] {
        if let cache { return cache }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let loaded = LogFile.read([RemovalLogEntry].self, from: fileURL, decoder: decoder)
        cache = loaded
        return loaded
    }

    private func save(_ all: [RemovalLogEntry]) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(all).write(to: fileURL, options: .atomic)
        cache = all
    }
}

/// Reading Kipple's own JSON logs. A file that exists but can't be read is set aside (renamed, never deleted)
/// before Kipple starts a fresh one: otherwise the next save would overwrite every entry in it.
enum LogFile {
    static func read<T: Decodable & RangeReplaceableCollection>(_ type: T.Type, from url: URL, decoder: JSONDecoder) -> T {
        guard FileManager.default.fileExists(atPath: url.path) else { return T() }
        if let data = try? Data(contentsOf: url), let decoded = try? decoder.decode(T.self, from: data) {
            return decoded
        }
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let aside = url.deletingPathExtension().appendingPathExtension("unreadable-\(stamp).json")
        try? FileManager.default.moveItem(at: url, to: aside)
        return T()
    }
}
