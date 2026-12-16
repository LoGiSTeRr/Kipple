import Foundation

/// One thing inside a culprit: a folder, a backup, a simulator runtime, a snapshot…
public struct ScanItem: Sendable, Identifiable, Hashable, Codable {
    public var id: String
    public var title: String
    public var subtitle: String?
    /// The file or folder. `nil` for things with no files (snapshots, runtimes).
    public var url: URL?
    /// Identifier for actions (runtime identifier, snapshot date).
    public var token: String?
    /// Lets the UI show an app's name and icon.
    public var bundleID: String?
    public var bytes: Int64
    /// Cloud-only data (not stored on this Mac).
    public var placeholderBytes: Int64
    public var modified: Date?
    /// Pre-selected in review lists.
    public var isSuggested: Bool

    public init(
        id: String, title: String, subtitle: String? = nil, url: URL? = nil, token: String? = nil,
        bundleID: String? = nil, bytes: Int64 = 0, placeholderBytes: Int64 = 0, modified: Date? = nil,
        isSuggested: Bool = true
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.url = url
        self.token = token
        self.bundleID = bundleID
        self.bytes = bytes
        self.placeholderBytes = placeholderBytes
        self.modified = modified
        self.isSuggested = isSuggested
    }
}

public enum CulpritStatus: Sendable, Equatable {
    /// Found, with items.
    case found
    /// Nothing here on this Mac.
    case empty
    /// Skipped: macOS keeps it private until Full Disk Access is on.
    case needsFullDiskAccess
    /// Exists, but macOS doesn't let any app measure it.
    case unreadable
    /// Couldn't check (tool missing, command failed…).
    case unavailable(String)
}

public struct CulpritResult: Sendable, Identifiable {
    public var culprit: Culprit
    public var status: CulpritStatus
    public var items: [ScanItem]
    public var note: String?

    public init(culprit: Culprit, status: CulpritStatus, items: [ScanItem] = [], note: String? = nil) {
        self.culprit = culprit
        self.status = status
        self.items = items
        self.note = note
    }

    public var id: String { culprit.id }
    public var totalBytes: Int64 { items.reduce(0) { $0 + $1.bytes } }
    public var placeholderBytes: Int64 { items.reduce(0) { $0 + $1.placeholderBytes } }
    /// macOS doesn't report sizes for some things (Time Machine snapshots).
    public var sizeIsKnown: Bool { culprit.detector != .timeMachineSnapshots }
}

/// Space that isn't a culprit but helps explain the disk: apps, your documents.
public struct ContextBucket: Sendable, Identifiable {
    public var id: String
    public var name: String
    public var symbol: String
    public var bytes: Int64
    public var note: String?

    public init(id: String, name: String, symbol: String, bytes: Int64, note: String? = nil) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.bytes = bytes
        self.note = note
    }
}

public struct ScanReport: Sendable {
    public var results: [CulpritResult]
    public var context: [ContextBucket]
    public var disk: DiskInfo?
    public var fullDiskAccess: Bool
    public var duration: TimeInterval
    public var finishedAt: Date
    /// The size of the macOS system volume, when the scan could measure it.
    public var systemBytes: Int64?

    public init(
        results: [CulpritResult], context: [ContextBucket], disk: DiskInfo?, fullDiskAccess: Bool,
        duration: TimeInterval, finishedAt: Date = Date(), systemBytes: Int64? = nil
    ) {
        self.results = results
        self.context = context
        self.disk = disk
        self.fullDiskAccess = fullDiskAccess
        self.duration = duration
        self.finishedAt = finishedAt
        self.systemBytes = systemBytes
    }

    public var found: [CulpritResult] { results.filter { $0.status == .found } }

    /// Culprits we skipped because they need Full Disk Access.
    public var hiddenByFullDiskAccess: [CulpritResult] { results.filter { $0.status == .needsFullDiskAccess } }

    public var culpritBytes: Int64 { found.reduce(0) { $0 + $1.totalBytes } }
    public var contextBytes: Int64 { context.reduce(0) { $0 + $1.bytes } }

    /// Used space we couldn't attribute to anything.
    public var unexplainedBytes: Int64 {
        guard let disk else { return 0 }
        return max(0, disk.usedBytes - culpritBytes - contextBytes)
    }

    /// The part of the gap that is macOS itself: the system volume (measured), never more than the gap.
    public var macOSBytes: Int64 {
        min(unexplainedBytes, systemBytes ?? DiskInfo.typicalSystemBytes)
    }

    /// The rest of the gap. Without Full Disk Access it is mostly folders macOS keeps private
    /// (Desktop, Documents, Mail, Messages, backups); with it, app data spread across the Library.
    public var privateBytes: Int64 { unexplainedBytes - macOSBytes }

    /// What the jar and the list call that rest.
    public var privateTitle: String { fullDiskAccess ? "Other app data" : "Private folders" }

    /// The honest explanation of the gap.
    public var unexplainedMessage: String {
        let system = macOSBytes.byteString
        if fullDiskAccess {
            return "\(system) is macOS itself. The other \(privateBytes.byteString) is app settings and data spread across your Library that Kipple doesn't list one by one."
        }
        return "\(system) is macOS itself. Kipple can't see inside the other \(privateBytes.byteString) yet: Desktop, Documents, Mail, Messages, backups and more are folders macOS keeps private until you allow Full Disk Access."
    }

    /// What a click on the "macOS itself" pebble says.
    public var macOSMessage: String {
        "The system itself: macOS, its apps and the files it needs to start. It lives on its own locked volume that no app can change, so there's nothing here to clean."
    }

    /// What a click on the private pebble says.
    public var privateMessage: String {
        if fullDiskAccess {
            return "Settings, databases and data that apps keep across your Library. They're small one by one, so Kipple doesn't list them, and they're not safe to remove by hand."
        }
        return "Desktop, Documents, Downloads, Mail, Messages, iPhone backups and more. macOS keeps these folders private until you allow Full Disk Access, so Kipple can't tell what fills them yet."
    }
}
