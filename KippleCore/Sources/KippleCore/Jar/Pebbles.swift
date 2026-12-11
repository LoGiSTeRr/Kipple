import Foundation

/// One pebble in the Storage jar. It stands for something real on the disk.
public struct Pebble: Sendable, Identifiable, Hashable {
    public enum Kind: Sendable, Hashable {
        /// Something Kipple found (a culprit). It can be safe, review, or guide-only.
        case found(culpritID: String)
        /// Space that explains the disk but is the user's own: apps, their files.
        case context(bucketID: String)
        /// macOS itself and everything not listed one by one.
        case system
    }

    public var id: String
    public var kind: Kind
    public var title: String
    /// Short name painted on the stone.
    public var shortName: String
    public var bytes: Int64
    public var risk: RiskLevel?
    public var category: CulpritCategory?
    public var symbol: String
    /// Lets the UI put the real app icon on the sticker.
    public var bundleID: String?
    /// The scan items this pebble stands for (empty for context and system pebbles).
    public var itemIDs: [String]

    public var culpritID: String? {
        if case .found(let id) = kind { return id }
        return nil
    }
    public var isSafe: Bool { risk == .safe }
    public var isReview: Bool { risk == .review }
    public var isMovable: Bool { risk == .safe || risk == .review }
}

/// Turns a scan report into pebbles, and pebbles into radii that fill the jar as full as the disk really is.
public enum PebbleBuilder {
    /// At most this many pebbles per culprit; the rest of its items share the last one.
    public static let pebblesPerCulprit = 3
    /// Your own space (apps, files) and "macOS & other" are split into stones of about this size.
    public static let chunkBytes: Int64 = 8_000_000_000
    public static let maxChunks = 6

    public static func pebbles(from report: ScanReport) -> [Pebble] {
        var out: [Pebble] = []
        for result in report.found where result.sizeIsKnown && result.totalBytes > 0 {
            let c = result.culprit
            let items = result.items.filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes }
            guard !items.isEmpty else { continue }
            let groups = group(items)
            for (n, group) in groups.enumerated() {
                let bytes = group.reduce(0) { $0 + $1.bytes }
                let single = group.count == 1 ? group[0] : nil
                out.append(Pebble(
                    id: "\(c.id)#\(n)",
                    kind: .found(culpritID: c.id),
                    title: groups.count == 1 ? c.name : (single?.title ?? "\(c.name) (\(group.count) more)"),
                    shortName: shortName(for: c, item: single),
                    bytes: bytes,
                    risk: c.risk,
                    category: c.category,
                    symbol: c.symbol,
                    bundleID: group.lazy.compactMap(\.bundleID).first,
                    itemIDs: group.map(\.id)
                ))
            }
        }
        for bucket in report.context where bucket.bytes > 0 {
            for (n, bytes) in chunks(bucket.bytes).enumerated() {
                out.append(Pebble(
                    id: "\(bucket.id)#\(n)", kind: .context(bucketID: bucket.id), title: bucket.name,
                    shortName: bucket.id == "apps" ? "Apps" : "Files", bytes: bytes, risk: nil, category: nil,
                    symbol: bucket.symbol, bundleID: nil, itemIDs: []
                ))
            }
        }
        for (n, bytes) in chunks(report.unexplainedBytes).enumerated() {
            out.append(Pebble(
                id: "system#\(n)", kind: .system, title: "macOS & other", shortName: "macOS", bytes: bytes,
                risk: nil, category: .system, symbol: "gearshape", bundleID: nil, itemIDs: []
            ))
        }
        return out
    }

    /// The biggest items get a pebble each; everything else shares the last pebble.
    static func group(_ items: [ScanItem]) -> [[ScanItem]] {
        guard items.count > pebblesPerCulprit else { return items.map { [$0] } }
        let head = items.prefix(pebblesPerCulprit - 1).map { [$0] }
        return head + [Array(items.dropFirst(pebblesPerCulprit - 1))]
    }

    /// Splits a large total into a few similar stones (never more than `maxChunks`).
    static func chunks(_ total: Int64) -> [Int64] {
        guard total > 0 else { return [] }
        let n = Int(min(Int64(maxChunks), max(1, (total + chunkBytes / 2) / chunkBytes)))
        // Slightly uneven, so it looks like stones, not a grid. Deterministic.
        let weights = (0..<n).map { 1.0 + 0.35 * sin(Double($0) * 2.3 + 1) }
        let sum = weights.reduce(0, +)
        var parts = weights.map { Int64(Double(total) * $0 / sum) }
        parts[0] += total - parts.reduce(0, +)
        return parts
    }

    static func shortName(for c: Culprit, item: ScanItem?) -> String {
        if let item, c.itemsAreChildren, item.title.count <= 12 { return item.title }
        let words = c.name.split(separator: " ")
        let first = words.first.map(String.init) ?? c.name
        return first.count >= 4 || words.count == 1 ? first : words.prefix(2).joined(separator: " ")
    }

    // MARK: Sizes

    /// How much of the jar's resting area the stones cover when poured (measured on the website's calibrated jar).
    public static let packingDensity = 0.70
    public static let minRadius = 8.0
    public static let maxRadius = 64.0

    /// Stones grow a little less than their size, so small things stay visible and big ones don't swallow the jar.
    public static func radius(bytes: Int64, scale k: Double) -> Double {
        let gb = max(0.001, Double(bytes) / 1_000_000_000)
        return min(maxRadius, max(minRadius, k * pow(gb, 0.43)))
    }

    /// Radii such that the poured pile fills the same share of the jar as the disk is used (capped near the top).
    public static func radii(for pebbles: [Pebble], usedFraction: Double) -> [Double] {
        guard !pebbles.isEmpty else { return [] }
        let fill = min(0.96, max(0.08, usedFraction))
        let target = packingDensity * JarGeometry.restingArea * fill
        func area(_ k: Double) -> Double {
            pebbles.reduce(0) { let r = radius(bytes: $1.bytes, scale: k); return $0 + Double.pi * r * r }
        }
        var lo = 0.5, hi = 60.0
        for _ in 0..<40 {
            let mid = (lo + hi) / 2
            if area(mid) > target { hi = mid } else { lo = mid }
        }
        return pebbles.map { radius(bytes: $0.bytes, scale: lo) }
    }

    /// Bodies for the world, in pouring order: a stable shuffle so big and small stones mix.
    public static func bodies(for pebbles: [Pebble], radii: [Double], seed: UInt64 = 11) -> (bodies: [JarBody], order: [Int]) {
        var rng = SeededRandom(seed: seed)
        let keyed = pebbles.indices.map { i -> (Int, Double) in
            (i, Double(pebbles[i].bytes) / 1e9 * (0.35 + rng.next() * 1.3))
        }
        let order = keyed.sorted { $0.1 > $1.1 }.map(\.0)
        let bodies = order.map { i in
            JarBody(radius: radii[i], dropOffset: rng.next() * 2 - 1, dropSpeed: (rng.next() * 2 - 1) * 60)
        }
        return (bodies, order)
    }
}

/// Small deterministic random numbers (same sequence every run).
public struct SeededRandom: Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }
    /// A number in 0..<1.
    public mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
}
