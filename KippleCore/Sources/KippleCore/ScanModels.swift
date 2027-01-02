import Foundation

/// One thing inside a culprit: a folder, a backup, a simulator runtime, a snapshot…
public struct ScanItem: Sendable, Identifiable, Hashable, Codable {
    public var id: String
    public var title: String
    public var subtitle: String?
    /// The file or folder. `nil` for things with no files (snapshots, runtimes).
    public var url: URL?
    /// Identifier for actions (runtime identifier, snapshot date). AI analysis: which folder was looked at
    /// (`FolderWalk.identity`), so another one with the same name is never removed in its place.
    public var token: String?
    /// Lets the UI show an app's name and icon.
    public var bundleID: String?
    public var bytes: Int64
    /// Cloud-only data (not stored on this Mac).
    public var placeholderBytes: Int64
    public var modified: Date?
    /// Pre-selected in review lists.
    public var isSuggested: Bool
    /// Longer text about this one item (AI analysis: what it is and whether it comes back). Nil for catalog items;
    /// optional in Codable, so data saved before it existed still decodes.
    public var explanation: String?
    /// AI analysis: what Kipple itself saw in this folder that the user should read before ticking it. Such an item is
    /// never ticked by "Select all". Nil when there's nothing to say; optional in Codable like `explanation`.
    public var caution: String?

    public init(
        id: String, title: String, subtitle: String? = nil, url: URL? = nil, token: String? = nil,
        bundleID: String? = nil, bytes: Int64 = 0, placeholderBytes: Int64 = 0, modified: Date? = nil,
        isSuggested: Bool = true, explanation: String? = nil, caution: String? = nil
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
        self.explanation = explanation
        self.caution = caution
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
    /// The apps, or the folders (Documents, Movies…) with what's big inside. Together they are `bytes`.
    public var parts: [SpacePart]

    public init(id: String, name: String, symbol: String, bytes: Int64, note: String? = nil, parts: [SpacePart] = []) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.bytes = bytes
        self.note = note
        self.parts = parts
    }

    func subtracting(_ explained: [(path: String, bytes: Int64)]) -> ContextBucket {
        guard !explained.isEmpty, !parts.isEmpty else { return self }
        var out = self
        out.parts = parts.map { $0.subtracting(explained) }.filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes }
        out.bytes = max(0, bytes - (parts.reduce(Int64(0)) { $0 + $1.bytes } - out.parts.reduce(Int64(0)) { $0 + $1.bytes }))
        return out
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
    /// The rest of the Mac, folder by folder. Nil when the scan didn't look (tests).
    public var rest: RestFindings?

    public init(
        results: [CulpritResult], context: [ContextBucket], disk: DiskInfo?, fullDiskAccess: Bool,
        duration: TimeInterval, finishedAt: Date = Date(), systemBytes: Int64? = nil, rest: RestFindings? = nil
    ) {
        self.results = results
        self.context = context
        self.disk = disk
        self.fullDiskAccess = fullDiskAccess
        self.duration = duration
        self.finishedAt = finishedAt
        self.systemBytes = systemBytes
        self.rest = rest
    }

    public var found: [CulpritResult] { results.filter { $0.status == .found } }

    /// Culprits we skipped because they need Full Disk Access.
    public var hiddenByFullDiskAccess: [CulpritResult] { results.filter { $0.status == .needsFullDiskAccess } }

    public var culpritBytes: Int64 { found.reduce(0) { $0 + $1.totalBytes } }
    public var contextBytes: Int64 { netContext.reduce(0) { $0 + $1.bytes } }

    /// What AI analysis explained, in its own rows or in the Trash by now. Its folders were measured as part of the
    /// user's files or the rest of the Mac, so they come off there. (Only AI analysis's items carry an explanation.)
    var explainedByAI: [(path: String, bytes: Int64)] {
        found.flatMap(\.items).compactMap { item in
            guard item.explanation != nil, let url = item.url else { return nil }
            return (path: url.path, bytes: item.bytes)
        }
    }

    /// Apps and the user's files, without what has a row of its own.
    public var netContext: [ContextBucket] {
        let explained = explainedByAI
        return explained.isEmpty ? context : context.map { $0.subtracting(explained) }
    }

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

    // MARK: The rest of the Mac

    /// Less than this that no folder accounts for is rounding.
    static let unseenMinimum: Int64 = 1_000_000_000

    /// Everything that isn't on Kipple's list, an app, the user's files or macOS itself: where it is, biggest first.
    /// With Full Disk Access the last bit no app can measure is in here too, as what it most likely is; without it,
    /// that's `hiddenBytes`.
    public var places: [RestPlace] {
        guard let rest else { return [] }
        let explained = explainedByAI
        var out = rest.places.map { $0.subtracting(explained) }
        if fullDiskAccess && rest.unseenBytes >= Self.unseenMinimum {
            let others = rest.otherAccounts > 0
            out.append(RestPlace(kind: others ? .accounts : .unseen, parts: [
                SpacePart(name: others ? "Other accounts" : "Snapshots and system files",
                          url: URL(fileURLWithPath: others ? "/Users" : "/", isDirectory: true), bytes: rest.unseenBytes),
            ]))
        }
        return RestFindings.merged(out)
    }

    /// Space without a place: private folders, until Full Disk Access is on. (Everything, when the scan didn't look.)
    public var hiddenBytes: Int64 {
        guard let rest else { return privateBytes }
        return fullDiskAccess ? 0 : min(privateBytes, rest.unseenBytes)
    }

    /// What Kipple measured in the rest of the Mac (without the bit no app can).
    var measuredRestBytes: Int64 {
        guard let rest else { return 0 }
        let explained = explainedByAI
        return min(privateBytes, rest.places.reduce(Int64(0)) { $0 + $1.subtracting(explained).bytes })
    }

    /// Notes what's left over, once everything else in the report is final.
    mutating func noteUnseen() {
        guard let places = rest?.places else { return }
        let left = max(0, privateBytes - places.reduce(Int64(0)) { $0 + $1.bytes })
        rest?.unseenBytes = left
    }

    /// Without these culprits (the user doesn't want them suggested). Their space is still on the disk, so it keeps a
    /// place of its own. AI analysis's answers need none: their folders are measured where they are.
    public func leavingOut(_ ids: Set<String>) -> ScanReport {
        var out = self
        out.results.removeAll { ids.contains($0.culprit.id) }
        let gone = found.filter { ids.contains($0.culprit.id) && $0.culprit.category != .aiAnalysis && $0.totalBytes > 0 }
        if out.rest != nil && !gone.isEmpty { out.rest?.add(.leftOut, gone.map(SpacePart.init(found:))) }
        return out
    }

    // MARK: Explained space

    /// Used space Kipple can name: everything found (catalog culprits, and AI analysis results when they're in
    /// `results`), the context buckets (Apps, Your files), macOS itself and the folders measured in the rest of the
    /// Mac. What's left is space no app can look into. Zero without disk information.
    public var explainedBytes: Int64 {
        guard disk != nil else { return 0 }
        return culpritBytes + contextBytes + macOSBytes + measuredRestBytes
    }

    /// `explainedBytes / disk.usedBytes`, clamped to 0…1. Nil without disk information; 1 for an empty disk.
    /// Without Full Disk Access it's lower by design: Desktop, Documents and Downloads aren't looked at.
    public var explainedFraction: Double? {
        guard let disk else { return nil }
        guard disk.usedBytes > 0 else { return 1 }
        return min(1, max(0, Double(explainedBytes) / Double(disk.usedBytes)))
    }

    /// What the jar and the list call that rest.
    public var privateTitle: String { fullDiskAccess ? "Everything else" : "Private folders" }

    /// The honest explanation of the gap.
    public var unexplainedMessage: String {
        let system = macOSBytes.byteString
        if fullDiskAccess {
            // Only without `rest`: a real scan names every place.
            return "\(system) is macOS itself. The other \(privateBytes.byteString) is app data, developer tools and shared system files spread across your Library. The biggest folders in it that Kipple doesn't recognize are listed below; the rest is small pieces that aren't for removing by hand."
        }
        return "\(system) is macOS itself. Kipple can't see inside most of the other \(privateBytes.byteString) yet: Desktop, Documents, Mail, Messages, backups and more are folders macOS keeps private until you allow Full Disk Access. Big folders Kipple can see but doesn't recognize are listed below."
    }

    /// What a click on the "macOS itself" pebble says.
    public var macOSMessage: String {
        "macOS and what it needs to start. It sits on a locked volume, so there's nothing to clean here."
    }

    /// What a click on the private pebble says.
    public var privateMessage: String {
        if fullDiskAccess {
            return "App data across your Library, developer tools, and shared system files. The biggest folders Kipple doesn't recognize are listed below; the rest is small pieces that aren't for removing by hand."
        }
        return "Desktop, Documents, Mail, Messages, backups and more. macOS hides them until you allow Full Disk Access. Big folders Kipple can see but doesn't recognize are listed below."
    }
}
