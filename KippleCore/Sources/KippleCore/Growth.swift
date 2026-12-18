import Foundation

public struct GrowthSnapshot: Codable, Sendable, Equatable {
    public var date: Date
    public var sizes: [String: Int64]

    public init(date: Date, sizes: [String: Int64]) {
        self.date = date
        self.sizes = sizes
    }
}

public struct GrowthAlert: Sendable, Identifiable, Equatable {
    public var id: String { culpritID }
    public var culpritID: String
    public var name: String
    public var grownBytes: Int64
    public var since: Date

    public init(culpritID: String, name: String, grownBytes: Int64, since: Date) {
        self.culpritID = culpritID
        self.name = name
        self.grownBytes = grownBytes
        self.since = since
    }

    /// "WhatsApp media grew 14 GB this week"
    public var message: String {
        let days = max(1, Int((Date().timeIntervalSince(since) / 86_400).rounded()))
        let period = days >= 6 ? "this week" : "in \(days) day\(days == 1 ? "" : "s")"
        return "\(name) grew \(grownBytes.byteString) \(period)"
    }
}

/// Pure logic for the weekly growth alerts.
public enum GrowthTracker {
    public static let defaultThreshold: Int64 = 5 * 1_000_000_000

    /// Compare `current` with the snapshot closest to one week ago (but at least a day old).
    public static func alerts(
        history: [GrowthSnapshot], current: GrowthSnapshot, names: [String: String],
        threshold: Int64 = defaultThreshold, window: TimeInterval = 7 * 86_400
    ) -> [GrowthAlert] {
        let target = current.date.addingTimeInterval(-window)
        let candidates = history.filter { $0.date <= current.date.addingTimeInterval(-86_400) }
        guard let baseline = candidates.min(by: {
            abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target))
        }) else { return [] }

        return current.sizes.compactMap { id, bytes -> GrowthAlert? in
            // Something the baseline never measured (new in the catalog, readable only since Full Disk Access
            // was turned on) didn't grow: it was always there.
            guard let before = baseline.sizes[id] else { return nil }
            let grown = bytes - before
            guard grown >= threshold else { return nil }
            return GrowthAlert(culpritID: id, name: names[id] ?? id, grownBytes: grown, since: baseline.date)
        }
        .sorted { $0.grownBytes > $1.grownBytes }
    }

    /// Keep about a month of history.
    public static func pruned(_ history: [GrowthSnapshot], now: Date = Date(), keep: TimeInterval = 35 * 86_400) -> [GrowthSnapshot] {
        history.filter { now.timeIntervalSince($0.date) <= keep }.sorted { $0.date < $1.date }
    }
}

/// Stores snapshots in ~/Library/Application Support/Kipple/GrowthHistory.json.
public actor GrowthStore {
    let fileURL: URL

    public init(fileURL: URL = AppPaths.growthHistory) {
        self.fileURL = fileURL
    }

    public func history() -> [GrowthSnapshot] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? Data(contentsOf: fileURL)).flatMap { try? decoder.decode([GrowthSnapshot].self, from: $0) } ?? []
    }

    /// Record a snapshot and return alerts compared with last week.
    public func record(_ snapshot: GrowthSnapshot, names: [String: String]) -> [GrowthAlert] {
        let past = history()
        let alerts = GrowthTracker.alerts(history: past, current: snapshot, names: names)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let updated = GrowthTracker.pruned(past + [snapshot], now: snapshot.date)
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? encoder.encode(updated).write(to: fileURL, options: .atomic)
        return alerts
    }

    public func lastSnapshotDate() -> Date? { history().last?.date }
}
