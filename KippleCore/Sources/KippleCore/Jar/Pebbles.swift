import Foundation

/// One pebble in the Storage jar. It stands for something real on the disk.
public struct Pebble: Sendable, Identifiable, Hashable {
    public enum Kind: Sendable, Hashable {
        /// Something Kipple found (a culprit). It can be safe, review, or guide-only.
        case found(culpritID: String)
        /// Space that explains the disk but is the user's own: apps, their files.
        case context(bucketID: String)
        /// macOS itself, and private folders without Full Disk Access.
        case system
        /// A folder or an app's data in the rest of the Mac.
        case place(RestPlace.Kind)
    }

    public var id: String
    public var kind: Kind
    public var title: String
    /// Short name painted on the stone. Empty: the stone shows only its sticker.
    public var shortName: String
    public var bytes: Int64
    public var risk: RiskLevel?
    public var category: CulpritCategory?
    public var symbol: String
    /// Lets the UI put the real app icon on the sticker.
    public var bundleID: String?
    /// The scan items this pebble stands for (empty for context and system pebbles).
    public var itemIDs: [String]
    /// The size of each item, in the same order as `itemIDs`.
    public var itemBytes: [Int64]
    /// Where it is, for stones that are one folder or app.
    public var url: URL? = nil
    /// The big things in it, biggest first.
    public var contents: [SpacePart] = []
    /// One of several stones drawn for a single number. Its own size isn't the size of anything on the disk.
    public var isSlice = false

    public var culpritID: String? {
        if case .found(let id) = kind { return id }
        return nil
    }
    /// Cleaned with the tool that made it, not with one of Apple's.
    public var hasOwnTool: Bool { culpritID.map { Culprit.ownToolIDs.contains($0) } ?? false }
    public var isSafe: Bool { risk == .safe }
    public var isReview: Bool { risk == .review }
    public var isMovable: Bool { risk == .safe || risk == .review }
    /// A system stone that isn't macOS itself: private folders (or everything else, when the scan didn't look there).
    public var isPrivate: Bool { kind == .system && id.hasPrefix(PebbleBuilder.privatePrefix) }

    /// The same pebble without these items (some of it was cleaned).
    public func removing(_ ids: Set<String>) -> Pebble {
        var p = self
        let keep = itemIDs.indices.filter { !ids.contains(itemIDs[$0]) }
        p.itemIDs = keep.map { itemIDs[$0] }
        p.itemBytes = keep.map { itemBytes[$0] }
        p.bytes = p.itemBytes.reduce(0, +)
        return p
    }

    /// Put items of `original` back into this pebble (they came back from the Trash).
    public func restoring(_ ids: Set<String>, from original: Pebble) -> Pebble {
        var p = self
        var have = Set(itemIDs)
        for (n, id) in original.itemIDs.enumerated() where ids.contains(id) && !have.contains(id) {
            p.itemIDs.append(id)
            p.itemBytes.append(original.itemBytes[n])
            have.insert(id)
        }
        p.bytes = p.itemBytes.reduce(0, +)
        return p
    }
}

/// What cleaning did to the pebbles.
public struct PebbleRemoval: Sendable, Equatable {
    /// Pebbles whose items are all gone.
    public var gone: [Int] = []
    /// Pebbles that lost some items but not all.
    public var shrunk: [Int] = []
    /// Bytes of items that are gone (moved to the Trash or deleted).
    public var cleanedBytes: Int64 = 0
    /// The part of `cleanedBytes` that went to the Trash (still taking space until it's emptied).
    public var trashBytes: Int64 = 0
}

/// Turns a scan report into pebbles, and pebbles into radii that fill the jar as full as the disk really is.
public enum PebbleBuilder {
    /// At most this many pebbles per culprit; the rest of its items share the last one.
    public static let pebblesPerCulprit = 3
    /// Space known only as one number (private folders) is split into stones of about this size.
    public static let chunkBytes: Int64 = 8_000_000_000
    public static let maxChunks = 6
    /// The Trash is shown as the bin beside the jar, never as a pebble inside it.
    public static let trashCulpritID = "trash"
    /// Ids of the "macOS itself" stones, and of the private / other-app-data stones.
    public static let systemPrefix = "system#"
    public static let privatePrefix = "private#"

    public static func pebbles(from report: ScanReport) -> [Pebble] {
        var out: [Pebble] = []
        // Two culprits can list the same folder; it is shown (and counted) once, by the first.
        var seen = Set<String>()
        for result in report.found where result.sizeIsKnown && result.culprit.id != trashCulpritID {
            let c = result.culprit
            let items = result.items
                .filter { $0.bytes > 0 && !seen.contains($0.id) }
                .sorted { $0.bytes > $1.bytes }
            guard !items.isEmpty else { continue }
            seen.formUnion(items.map(\.id))
            let groups = group(items)
            for (n, group) in groups.enumerated() {
                let single = group.count == 1 ? group[0] : nil
                out.append(Pebble(
                    id: "\(c.id)#\(n)",
                    kind: .found(culpritID: c.id),
                    title: groups.count == 1 ? c.name : (single?.title ?? "\(c.name) (\(group.count) more)"),
                    shortName: shortName(for: c, item: single),
                    bytes: group.reduce(0) { $0 + $1.bytes },
                    risk: c.risk,
                    category: c.category,
                    symbol: c.symbol,
                    bundleID: group.lazy.compactMap(\.bundleID).first,
                    itemIDs: group.map(\.id),
                    itemBytes: group.map(\.bytes)
                ))
            }
        }
        for bucket in report.netContext where bucket.bytes > 0 {
            out += bucket.parts.isEmpty ? slices(of: bucket) : stones(of: bucket)
        }
        // macOS itself: one thing, one stone.
        if report.macOSBytes > 0 {
            out.append(Pebble(
                id: "\(systemPrefix)0", kind: .system, title: "macOS itself", shortName: "macOS", bytes: report.macOSBytes,
                risk: nil, category: .system, symbol: "gearshape", bundleID: nil, itemIDs: [], itemBytes: []
            ))
        }
        out += stones(of: report.places)
        // Without Full Disk Access: what macOS doesn't let Kipple look into.
        for (n, bytes) in chunks(report.hiddenBytes).enumerated() {
            out.append(Pebble(
                id: "\(privatePrefix)\(n)", kind: .system, title: report.privateTitle,
                shortName: n == 0 ? (report.fullDiskAccess ? "Other" : "Private") : "", bytes: bytes,
                risk: nil, category: .system, symbol: report.fullDiskAccess ? "square.stack.3d.up" : "lock.fill",
                bundleID: nil, itemIDs: [], itemBytes: [], isSlice: true
            ))
        }
        return out
    }

    // MARK: Real things

    /// Anything smaller shares a stone with the other small things of its kind.
    static let minimumStoneBytes: Int64 = 1_000_000_000
    /// A folder of the user's this big is opened: its stones are what's in it, not one "Projects".
    static let openedFolderBytes: Int64 = 10_000_000_000
    static let maxAppStones = 7, maxFileStones = 9, maxPlaceStones = 16

    /// A candidate for a stone.
    struct Piece {
        var part: SpacePart
        var place: RestPlace.Kind?
        /// A folder of the user's own, worth opening. (Inside an app's folder the names mean nothing to anyone.)
        var opens: Bool
    }

    /// Which things get a stone of their own, and what's left for the shared ones. Nothing is lost: both together are
    /// everything that came in.
    static func choose(_ pieces: [Piece], limit: Int) -> (own: [Piece], shared: [Piece]) {
        let sorted = pieces.sorted {
            $0.part.bytes != $1.part.bytes ? $0.part.bytes > $1.part.bytes : $0.part.id < $1.part.id
        }
        var own = Array(sorted.prefix(limit).prefix { $0.part.bytes >= minimumStoneBytes })
        var shared = Array(sorted.dropFirst(own.count))
        while own.count < limit {
            let big = own.indices.filter { own[$0].opens && own[$0].part.bytes >= openedFolderBytes && !own[$0].part.inside.isEmpty }
            guard let i = big.max(by: { own[$0].part.bytes < own[$1].part.bytes }) else { break }
            let folder = own.remove(at: i)
            // One stone became several: as many as there's room for, and one for the rest of the folder.
            let kids = folder.part.inside.prefix(limit - own.count - 1)
            guard !kids.isEmpty else {
                own.append(Piece(part: folder.part, place: folder.place, opens: false))
                continue
            }
            // A folder that is mostly one other folder ("dev" → "work") is opened once more.
            own += kids.map { Piece(part: $0, place: folder.place, opens: $0.bytes > folder.part.bytes / 2 && $0.inside.count > 1) }
            let left = folder.part.bytes - kids.reduce(Int64(0)) { $0 + $1.bytes }
            guard left > 0 else { continue }
            let rest = Piece(part: SpacePart(name: "\(folder.part.name), the rest", url: folder.part.url, bytes: left,
                                             inside: Array(folder.part.inside.dropFirst(kids.count))),
                             place: folder.place, opens: false)
            if left >= minimumStoneBytes { own.append(rest) } else { shared.append(rest) }
        }
        return (own, shared)
    }

    private static func stones(of bucket: ContextBucket) -> [Pebble] {
        let isApps = bucket.id == "apps"
        let kind = Pebble.Kind.context(bucketID: bucket.id)
        let (own, shared) = choose(bucket.parts.map { Piece(part: $0, opens: !isApps) }, limit: isApps ? maxAppStones : maxFileStones)
        var out = own.map { pebble($0, kind: kind, idPrefix: bucket.id, symbol: isApps ? bucket.symbol : symbol(for: $0.part)) }
        let left = bucket.bytes - own.reduce(Int64(0)) { $0 + $1.part.bytes }
        if left > 0 {
            out.append(sharedPebble(shared, bytes: left, kind: kind, id: bucket.id, symbol: bucket.symbol,
                                    title: own.isEmpty ? bucket.name : isApps ? "Smaller apps" : "Smaller files",
                                    shortName: isApps ? "Apps" : "Files"))
        }
        return out
    }

    private static func stones(of places: [RestPlace]) -> [Pebble] {
        let pieces = places.flatMap { place in
            place.parts.map { Piece(part: $0, place: place.kind, opens: place.kind == .home || place.kind == .sharedFolder) }
        }
        let (own, shared) = choose(pieces, limit: maxPlaceStones)
        var out: [Pebble] = own.compactMap { piece -> Pebble? in
            guard let place = piece.place else { return nil }
            return pebble(piece, kind: .place(place), idPrefix: place.rawValue,
                          symbol: place.group == .folders && place != .accounts && place != .leftOut ? symbol(for: piece.part) : place.symbol)
        }
        for group in RestPlace.Group.allCases {
            let small = shared.filter { $0.place?.group == group }
            let bytes = small.reduce(Int64(0)) { $0 + $1.part.bytes }
            guard bytes > 0, let place = small.max(by: { $0.part.bytes < $1.part.bytes })?.place else { continue }
            let names: (title: String, short: String, symbol: String) = switch group {
            case .folders: ("Smaller folders", "Folders", "folder.fill")
            case .appData: ("Smaller app data", "App data", "shippingbox.fill")
            case .macOS: ("macOS working files", "macOS files", "gearshape.2.fill")
            }
            out.append(sharedPebble(small, bytes: bytes, kind: .place(place), id: group.rawValue, symbol: names.symbol,
                                    title: names.title, shortName: names.short))
        }
        return out
    }

    private static func pebble(_ piece: Piece, kind: Pebble.Kind, idPrefix: String, symbol: String) -> Pebble {
        Pebble(id: "\(idPrefix):\(piece.part.id)", kind: kind, title: piece.part.name, shortName: shortName(for: piece.part.name),
               bytes: piece.part.bytes, risk: nil, category: nil, symbol: symbol, bundleID: piece.part.bundleID,
               itemIDs: [], itemBytes: [], url: piece.part.url.path == "/" ? nil : piece.part.url, contents: piece.part.biggestInside)
    }

    private static func sharedPebble(_ pieces: [Piece], bytes: Int64, kind: Pebble.Kind, id: String, symbol: String,
                                     title: String, shortName: String) -> Pebble {
        let parts = pieces.map(\.part).sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.id < $1.id }
        return Pebble(id: "\(id):small", kind: kind, title: title, shortName: shortName, bytes: bytes, risk: nil, category: nil,
                      symbol: symbol, bundleID: nil, itemIDs: [], itemBytes: [], contents: Array(parts.prefix(20)))
    }

    /// Names whose first words say something else: a stone called "iPhone" would be someone's phone.
    private static let knownShortNames = [
        "iPhone simulators": "Simulators", "iPhone simulator caches": "Simulators", "Android emulators": "Emulators",
    ]

    /// As many words as fit on a stone: "Final Cut Pro" → "Final Cut".
    public static func shortName(for name: String) -> String {
        guard name.count > 12 else { return name }
        if let known = knownShortNames[name] { return known }
        var out = ""
        for word in name.split(separator: " ") {
            let next = out.isEmpty ? String(word) : out + " " + word
            if next.count > 12 && !out.isEmpty { break }
            out = next
        }
        return out.hasSuffix(",") ? String(out.dropLast()) : out
    }

    static func symbol(for part: SpacePart) -> String {
        switch part.url.pathExtension.lowercased() {
        case "photoslibrary", "photolibrary", "lrlibrary", "lrdata": return "photo.fill"
        case "mov", "mp4", "mkv", "m4v", "imovielibrary", "tvlibrary", "fcpbundle": return "film.fill"
        case "musiclibrary", "logicx", "band": return "music.note"
        case "zip", "dmg", "iso", "sparsebundle", "tar", "gz": return "archivebox.fill"
        default: break
        }
        return switch part.url.lastPathComponent {
        case "Movies": "film.fill"
        case "Music": "music.note"
        case "Pictures": "photo.fill"
        case "Downloads": "arrow.down.circle.fill"
        case "Documents": "doc.fill"
        default: part.url.hasDirectoryPath ? "folder.fill" : "doc.fill"
        }
    }

    // MARK: Space known only as one number

    private static func slices(of bucket: ContextBucket) -> [Pebble] {
        chunks(bucket.bytes).enumerated().map { n, bytes in
            Pebble(
                id: "\(bucket.id)#\(n)", kind: .context(bucketID: bucket.id), title: bucket.name,
                // Only the biggest stone of a kind carries the name, so the jar isn't six "Files" in a row.
                shortName: n == 0 ? (bucket.id == "apps" ? "Apps" : "Files") : "",
                bytes: bytes, risk: nil, category: nil,
                symbol: bucket.symbol, bundleID: nil, itemIDs: [], itemBytes: [], isSlice: true
            )
        }
    }

    /// What's in the Trash according to the scan. Nil when the scan couldn't look (no Full Disk Access).
    public static func trashBytes(in report: ScanReport) -> Int64? {
        guard let r = report.results.first(where: { $0.culprit.id == trashCulpritID }) else { return nil }
        switch r.status {
        case .found: return r.sizeIsKnown ? r.totalBytes : nil
        case .empty: return 0
        default: return nil
        }
    }

    /// Which pebbles lose items, and how many bytes left the disk or went to the Trash.
    /// `skipping` are pebbles that are already gone.
    public static func removal(of pebbles: [Pebble], removed: Set<String>, inTrash: Set<String>,
                               skipping: Set<Int> = []) -> PebbleRemoval {
        var out = PebbleRemoval()
        for (i, p) in pebbles.enumerated() where !skipping.contains(i) && !p.itemIDs.isEmpty {
            var goneCount = 0
            for (n, id) in p.itemIDs.enumerated() where removed.contains(id) {
                goneCount += 1
                out.cleanedBytes += p.itemBytes[n]
                if inTrash.contains(id) { out.trashBytes += p.itemBytes[n] }
            }
            if goneCount == p.itemIDs.count { out.gone.append(i) } else if goneCount > 0 { out.shrunk.append(i) }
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
        // Biggest first, so the named stone is the big one.
        return parts.sorted(by: >)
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

    /// The scale that makes the poured pile fill the same share of the jar as the disk is used (capped near the top).
    public static func scale(for pebbles: [Pebble], usedFraction: Double) -> Double {
        guard !pebbles.isEmpty else { return 1 }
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
        return lo
    }

    /// Radii such that the poured pile fills the same share of the jar as the disk is used (capped near the top).
    public static func radii(for pebbles: [Pebble], usedFraction: Double) -> [Double] {
        guard !pebbles.isEmpty else { return [] }
        let k = scale(for: pebbles, usedFraction: usedFraction)
        return pebbles.map { radius(bytes: $0.bytes, scale: k) }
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
