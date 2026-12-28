import SwiftUI
import AppKit
import UniformTypeIdentifiers
@preconcurrency import QuickLookThumbnailing
import KippleCore

// MARK: - Layout

/// The Tidy board, in design units (scaled as a whole to fit the window): the desk with the files on it,
/// then the oak shelf with the folders standing on it. Same proportions as the landing page's desk.
enum DeskLayout {
    /// The wide board. Narrow windows use the compact width (fewer folders on the shelf), so nothing gets tiny.
    static let size = CGSize(width: 920, height: 486)
    static let compactWidth: CGFloat = 640
    static func width(forAvailable available: CGFloat) -> CGFloat { available < 860 ? compactWidth : size.width }
    /// Room for one folder and its name on the shelf.
    static let folderSlot: CGFloat = 116
    static let deskHeight: CGFloat = 326
    static let card = CGSize(width: 92, height: 100)
    /// More than this stay off the desk (they're still in the list, and still sorted).
    static let maxCards = 48
    static let folderSize = CGSize(width: 96, height: 80)
    static let folderTop: CGFloat = 344
    static let plankY: CGFloat = 424
    static func maxFolders(width: CGFloat) -> Int { width < size.width ? 5 : 7 }
    static let lift: Double = 0.23
    static let flight: Double = 0.85
    static var liftAndFlight: Double { lift + flight }

    struct Spot {
        var x: CGFloat
        var y: CGFloat
        var r: Double
        var z: Int
        var center: CGPoint { CGPoint(x: x + card.width / 2, y: y + card.height / 2) }
    }

    /// A real mess: a few piles, overlaps, tilts. Seeded, so it's the same mess every time.
    static func spots(count: Int, width: CGFloat = size.width) -> [Spot] {
        let key = SpotKey(count: count, width: width)
        if let hit = spotCache.get(key) { return hit }
        let made = makeSpots(count: count, width: width)
        spotCache.set(key, made)
        return made
    }

    private struct SpotKey: Hashable { let count: Int; let width: CGFloat }
    /// Boards redraw every animation frame; the layout only changes with the count and width.
    private static let spotCache = LockedCache<SpotKey, [Spot]>()

    private static func makeSpots(count: Int, width: CGFloat) -> [Spot] {
        var rng = SeededRandom(seed: 21)
        let w = Double(width), h = Double(deskHeight), k = w / Double(size.width)
        let piles: [(Double, Double)] = [(150 * k, 96), (420 * k, 120), (690 * k, 92)]
        var spots: [Spot] = (0..<count).map { _ in
            var x: Double, y: Double
            if rng.next() < 0.62 {
                let p = piles[min(2, Int(rng.next() * 3))]
                x = p.0 + (rng.next() - 0.5) * 250 * k
                y = p.1 + (rng.next() - 0.5) * 150
            } else {
                x = 10 + rng.next() * (w - 114)
                y = 26 + rng.next() * 200
            }
            let r = (rng.next() - 0.5) * 46
            let z = 1 + Int(rng.next() * 60)
            return Spot(x: CGFloat(x), y: CGFloat(y), r: r, z: z)
        }
        // Piles may overlap, but no two names should print over each other: nudge cards apart until each pair is
        // either a card-width apart sideways or about half a card apart up and down (then the upper name tucks
        // under the lower card, like paper in a pile). Crowded desks get a smaller gap, since everything must fit.
        let minX = 4.0, maxX = w - 98, minY = 24.0, maxY = h - 102
        let room = (maxX - minX + 92) * (maxY - minY + 100) / Double(max(count, 1))
        let squeeze = min(1, room.squareRoot() / 100)
        let ax = 92 * squeeze, ay = 52 * squeeze
        func clamp(_ i: Int) {
            spots[i].x = CGFloat(min(maxX, max(minX, Double(spots[i].x))))
            spots[i].y = CGFloat(min(maxY, max(minY, Double(spots[i].y))))
        }
        for i in spots.indices { clamp(i) }
        for _ in 0..<60 {
            var moved = false
            for i in spots.indices {
                for j in spots.indices where j > i {
                    var dx = Double(spots[j].x - spots[i].x), dy = Double(spots[j].y - spots[i].y)
                    if dx == 0 && dy == 0 { dx = 1; dy = Double(j - i) }
                    let d = ((dx / ax) * (dx / ax) + (dy / ay) * (dy / ay)).squareRoot()
                    guard d < 1 else { continue }
                    let push = (1 - d) / d * 0.5
                    spots[i].x -= CGFloat(dx * push); spots[i].y -= CGFloat(dy * push)
                    spots[j].x += CGFloat(dx * push); spots[j].y += CGFloat(dy * push)
                    clamp(i); clamp(j)
                    moved = true
                }
            }
            if !moved { break }
        }
        return spots
    }

    /// Off the top of the piles first.
    static func flightOrder(count: Int) -> [Int] {
        let s = spots(count: count)
        return s.indices.sorted { s[$0].z > s[$1].z || (s[$0].z == s[$1].z && $0 < $1) }
    }

    /// Where each folder stands on the shelf (centres), evenly spread.
    static func folderCenters(count: Int, width: CGFloat = size.width) -> [CGFloat] {
        guard count > 0 else { return [] }
        let spacing = min(124, (width - 40) / CGFloat(count))
        let start = (width - spacing * CGFloat(count)) / 2 + spacing / 2
        return (0..<count).map { start + spacing * CGFloat($0) }
    }

    /// Filmstrips: how far one file is through lift-and-flight (0…1) when the whole sort is `progress` done,
    /// off the top of the pile first. TidyModel and the cards use the same formula, so frames agree.
    static func filmStage(progress: Double, rank: Int, count: Int) -> Double {
        let n = Double(max(count, 1))
        return min(1, max(0, (progress * (n + 5) - Double(rank)) / 5))
    }

    /// Where a flying file aims: just inside the folder's mouth.
    static func mouth(x: CGFloat) -> CGPoint { CGPoint(x: x, y: folderTop + 16) }
}

/// Folder colours, the landing page's for the folders it shows, calm neighbours for the rest.
enum FolderPalette {
    private static let table: [String: (UInt32, UInt32)] = [
        "Invoices": (0x86A9DA, 0x5A83BF), "Receipts": (0xE0BB73, 0xBB924A), "Travel": (0x6DBAA9, 0x3F9282),
        "Bank statements": (0x97BB93, 0x6C956D), "Pictures": (0xE8A387, 0xC4785D), "Screenshots": (0xB0A3DD, 0x8475BD),
        "Payslips": (0x9FC4A8, 0x6E9A78), "Taxes": (0xD9A6A0, 0xB0756E), "Contracts": (0xC9A27E, 0x9C7852),
        "Health": (0x93C6D6, 0x5F9AAD), "Insurance": (0xA7B6D9, 0x7584B0), "CVs": (0xC7B8E0, 0x9886BD),
        "Documents": (0xD9C49A, 0xB09A6C), "Presentations": (0xE5B08A, 0xBF8458), "Spreadsheets": (0x8FC7A0, 0x5E9C72),
        "Videos": (0xE09A9A, 0xB86B6B), "Audio": (0x9EC9E0, 0x6A9FBD), "Installers": (0xA8B4C0, 0x7B8A99),
        "Archives": (0xC4B098, 0x9A8468), "Books": (0xD4B483, 0xA98955), "Other": (0xBDB5A8, 0x958C7E),
        DeskModel.moreFolder: (0xBDB5A8, 0x958C7E),
    ]
    private static let spare: [(UInt32, UInt32)] = [(0x86A9DA, 0x5A83BF), (0x6DBAA9, 0x3F9282), (0xE0BB73, 0xBB924A),
                                                    (0xB0A3DD, 0x8475BD), (0xE8A387, 0xC4785D), (0x97BB93, 0x6C956D)]

    static func colors(for name: String) -> (light: NSColor, dark: NSColor) {
        let pair = table[name] ?? spare[abs(name.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }) % spare.count]
        return (Paper.hex(pair.0), Paper.hex(pair.1))
    }
}

// MARK: - What's on the desk

/// One file on the desk: from the plan once read, or just its name while Kipple reads.
struct DeskFile: Identifiable {
    let id: String
    let url: URL
    let oldName: String
    let newName: String
    let kind: FileKind?
    let amount: String?
    let summary: String?
    /// The shelf folder it goes to; nil when it stays (not sure, left out, or only renamed in place).
    let folder: String?
    let notSure: Bool
    let included: Bool
    var isRenamed: Bool { newName != oldName }
}

/// Turns the plan (or the files being read) into the desk and the shelf.
struct DeskModel {
    static let moreFolder = "More"

    let files: [DeskFile]
    /// The folders on the shelf, biggest first (at most 7: the last one holds the rest).
    let folders: [String]
    /// How many files each shelf folder will get.
    let planned: [String: Int]
    /// The tidied folder's path (what's landed is kept per tidied folder).
    let path: String

    @MainActor
    init(tidy: TidyModel, folder: TidyFolder, width: CGFloat = DeskLayout.size.width) {
        path = folder.path
        if let plan = tidy.plan(folder) {
            let counts = plan.folderCounts
            let most = DeskLayout.maxFolders(width: width)
            let named = counts.count > most
                ? counts.prefix(most - 1).map(\.folder) + [Self.moreFolder]
                : counts.map(\.folder)
            let onShelf = Set(named)
            func slot(_ name: String) -> String { onShelf.contains(name) ? name : Self.moreFolder }
            var planned: [String: Int] = [:]
            for c in counts { planned[slot(c.folder), default: 0] += c.count }
            folders = named
            self.planned = planned
            files = tidy.deskItems(folder).map { item in
                let moves = item.isIncluded && item.isMoved
                return DeskFile(
                    id: item.id, url: item.source, oldName: item.oldName, newName: item.newName,
                    kind: item.insight.kind, amount: item.insight.amount.map(Self.short), summary: item.insight.summary,
                    folder: moves ? slot(item.destinationFolder.lastPathComponent) : nil,
                    notSure: item.status == .notSure, included: item.isIncluded)
            }
        } else {
            folders = []
            planned = [:]
            files = (tidy.deskPreview[folder.path] ?? []).map { url in
                DeskFile(id: url.path, url: url, oldName: url.lastPathComponent, newName: url.lastPathComponent,
                         kind: nil, amount: nil, summary: nil, folder: nil, notSure: false, included: true)
            }
        }
    }

    /// "$1,511" for a paper sketch.
    static func short(_ m: Money) -> String {
        let n = NSDecimalNumber(decimal: m.amount).doubleValue
        let digits = n >= 100 ? 0 : (n.rounded() == n ? 0 : 2)
        return m.currency + n.formatted(.number.precision(.fractionLength(digits)))
    }

    /// Landed counts and items per shelf folder (files for folders past the sixth go to "More").
    @MainActor
    func landed(_ tidy: TidyModel) -> (counts: [String: Int], items: [String: [String]]) {
        let onShelf = Set(folders)
        var counts: [String: Int] = [:], items: [String: [String]] = [:]
        for (name, n) in tidy.landed[path] ?? [:] { counts[onShelf.contains(name) ? name : Self.moreFolder, default: 0] += n }
        for (name, ids) in tidy.landedItems[path] ?? [:] { items[onShelf.contains(name) ? name : Self.moreFolder, default: []] += ids }
        return (counts, items)
    }
}

/// Filmstrips: when set, the desk shows the sort at this point (0…1) instead of animating.
private struct DeskFilmKey: EnvironmentKey {
    static let defaultValue: Double? = nil
}

extension EnvironmentValues {
    var deskFilm: Double? {
        get { self[DeskFilmKey.self] }
        set { self[DeskFilmKey.self] = newValue }
    }
}

// MARK: - Thumbnails

/// Real previews from macOS (QuickLook), made on this Mac, cached for the session.
@MainActor
@Observable
final class Thumbnails {
    static let shared = Thumbnails()
    private(set) var images: [String: NSImage] = [:]
    @ObservationIgnored private var requested: Set<String> = []

    func load(_ url: URL, id: String) async {
        guard !Motion.isStatic, !requested.contains(id), FileManager.default.fileExists(atPath: url.path) else { return }
        requested.insert(id)
        // Never for iCloud files that aren't on this Mac: making a preview would download them.
        let values = try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey, .fileSizeKey])
        if values?.ubiquitousItemDownloadingStatus == .notDownloaded { return }
        // A multi-gigabyte video or disk image only needs its icon on the desk, not a decoded frame.
        if (values?.fileSize ?? 0) > 500_000_000 { return }
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 124, height: 128), scale: 2,
                                                   representationTypes: .thumbnail)
        if let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request) {
            if images.count >= 600 { images.removeAll(); requested = [id] } // made again when they show up
            images[id] = rep.nsImage
        }
    }
}

// MARK: - The board

struct DeskBoard: View {
    let folder: TidyFolder
    var width: CGFloat = DeskLayout.size.width
    @Environment(TidyModel.self) private var tidy
    @State private var hovered: String?
    @State private var openFolder: String?

    /// Where a shelf folder really is: the destination of a file headed into it (bulky files may stay local).
    private func shelfFolderURL(_ name: String) -> URL? {
        tidy.plan(folder)?.items.first { $0.destinationFolder.lastPathComponent == name }?.destinationFolder
    }

    var body: some View {
        let desk = DeskModel(tidy: tidy, folder: folder, width: width)
        let phase = tidy.phase(folder)
        let spots = DeskLayout.spots(count: desk.files.count, width: width)
        let centers = DeskLayout.folderCenters(count: desk.folders.count, width: width)
        let x = Dictionary(uniqueKeysWithValues: zip(desk.folders, centers))
        let landed = desk.landed(tidy)
        let done = tidy.progress.completedJobs
        let leftOnDesk = desk.files.filter { !(tidy.flown.contains($0.id) && $0.folder != nil) }
        let ranks = Dictionary(uniqueKeysWithValues: DeskLayout.flightOrder(count: desk.files.count).enumerated().map { ($1, $0) })

        ZStack(alignment: .topLeading) {
            DeskSurface()
                .frame(width: width, height: DeskLayout.deskHeight)
            Label(folder.name.uppercased(), systemImage: folder.symbol)
                .font(.system(size: 11.5, weight: .semibold))
                .kerning(1.4)
                .foregroundStyle(Paper.muted)
                .offset(x: 16, y: 12)

            Group {
                switch phase {
                case .idle:
                    DeskPrompt(folder: folder)
                case .done where leftOnDesk.isEmpty && tidy.waiting(folder).isEmpty:
                    VStack(spacing: 4) {
                        Text("Nothing left lying around.").font(.serif(24)).foregroundStyle(Paper.ink)
                        Text("Every file has a clear name and a home.").font(.callout).foregroundStyle(Paper.muted)
                    }
                    .transition(.opacity.combined(with: .offset(y: 6)))
                case .ready where desk.files.isEmpty, .reading where desk.files.isEmpty:
                    Text(phase == .reading ? "Opening \(folder.name)…"
                         : tidy.plan(folder)?.isUnreadable == true ? "Kipple can't open \(folder.name)." : "Nothing to sort in \(folder.name).")
                        .font(.serif(20)).foregroundStyle(Paper.muted)
                default:
                    EmptyView()
                }
            }
            .frame(width: width, height: DeskLayout.deskHeight)
            .allowsHitTesting(phase == .idle)

            ForEach(Array(desk.files.enumerated()), id: \.element.id) { i, file in
                let target = file.folder.flatMap { x[$0] }.map(DeskLayout.mouth(x:))
                DeskCard(file: file, spot: spots[i], index: i, rank: ranks[i] ?? i, count: desk.files.count, target: target,
                         flying: tidy.flown.contains(file.id),
                         read: phase == .reading && i < done,
                         hovered: $hovered)
                    .zIndex(Double(spots[i].z) + (hovered == file.id ? 100 : 0))
            }

            // Only while the list is there (once everything is sorted, it's gone).
            if let plan = tidy.plan(folder), plan.items.count > desk.files.count,
               phase == .ready || phase == .applying || !tidy.waiting(folder).isEmpty {
                Text("+ \(plan.items.count - desk.files.count) more in the list below")
                    .font(.caption.weight(.medium)).foregroundStyle(Paper.muted)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Paper.background.opacity(0.85), in: Capsule())
                    .frame(width: width - 16, height: DeskLayout.deskHeight - 10, alignment: .bottomTrailing)
                    .allowsHitTesting(false)
            }
            DeskShelf()
                .frame(width: width, height: 24)
                .offset(y: DeskLayout.plankY)
                .zIndex(-1)
            if desk.folders.isEmpty {
                Text(phase == .idle || phase == .reading ? "Folders appear here once Kipple has read the files."
                     : phase == .ready ? "Nothing here needs a new folder." : "")
                    .font(.caption).foregroundStyle(Paper.muted)
                    .frame(width: width)
                    .offset(y: DeskLayout.plankY - 26)
            }
            ForEach(desk.folders, id: \.self) { name in
                ShelfFolder(name: name,
                            planned: desk.planned[name] ?? 0,
                            landed: landed.counts[name] ?? 0,
                            peeking: (landed.items[name] ?? []).suffix(3).compactMap { id in desk.files.first { $0.id == id } },
                            sorting: phase == .applying || phase.isDone,
                            selected: tidy.folderFilter == name,
                            open: $openFolder)
                    .offset(x: (x[name] ?? 0) - DeskLayout.folderSlot / 2, y: DeskLayout.folderTop)
                    .onTapGesture { showOnly(name, phase: phase) }
                    .accessibilityAction { showOnly(name, phase: phase) }
                    // Once the files are in it, the folder is real: open it in Finder.
                    .contextMenu {
                        if let url = shelfFolderURL(name), FileManager.default.fileExists(atPath: url.path) {
                            Button("Open in Finder") { NSWorkspace.shared.open(url) }
                        }
                    }
                    .zIndex(200)
            }

            if let id = hovered, let i = desk.files.firstIndex(where: { $0.id == id }), !tidy.flown.contains(id) {
                DeskTip(file: desk.files[i], phase: phase)
                    .offset(tipOffset(spots[i]))
                    .allowsHitTesting(false)
                    .zIndex(400)
            }
        }
        .frame(width: width, height: DeskLayout.size.height, alignment: .topLeading)
        .animation(.spring(duration: 0.5), value: phase)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(folder.name) as a desk, with folders on a shelf below")
    }

    /// Click a folder before sorting: the list below shows just the files going into it.
    private func showOnly(_ name: String, phase: TidyPhase) {
        guard phase == .ready, name != DeskModel.moreFolder else { return }
        withAnimation(.snappy) { tidy.folderFilter = tidy.folderFilter == name ? nil : name }
    }

    private func tipOffset(_ s: DeskLayout.Spot) -> CGSize {
        let w = DeskTip.width, h: CGFloat = 112
        let x = min(width - w, max(0, s.center.x - w / 2))
        let above = s.y - h - 6
        return CGSize(width: x, height: above >= 0 ? above : s.y + DeskLayout.card.height + 4)
    }
}

extension TidyPhase {
    var isDone: Bool { if case .done = self { true } else { false } }
}

/// Warm paper desk, like the landing page's.
struct DeskSurface: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(LinearGradient(colors: dark ? [Paper.hex(0x2C2823).swiftUIColor, Paper.hex(0x26221D).swiftUIColor]
                                              : [Paper.hex(0xF0E8D9).swiftUIColor, Paper.hex(0xEADFCC).swiftUIColor],
                                 startPoint: .top, endPoint: .bottom))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(RadialGradient(colors: [.white.opacity(dark ? 0.05 : 0.6), .white.opacity(0)],
                                         center: .top, startRadius: 0, endRadius: 520))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color(nsColor: Paper.hex(0x42301A)).opacity(dark ? 0.35 : 0.08), lineWidth: 1)
            }
            .shadow(color: Color(nsColor: Paper.hex(0x42301A)).opacity(0.06), radius: 6, y: 2)
    }
}

/// The oak shelf the folders stand on.
struct DeskShelf: View {
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Paper.oakTop).frame(height: 8)
            RoundedRectangle(cornerRadius: 3).fill(Paper.oakEdge.gradient).frame(height: 15)
                .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.55)).frame(height: 1) }
        }
        .shadow(color: .black.opacity(0.16), radius: 10, y: 10)
    }
}

/// Before reading: a little stack of papers and what's about to happen.
struct DeskPrompt: View {
    let folder: TidyFolder

    var body: some View {
        HStack(spacing: 26) {
            let kinds: [FileKind] = [.invoice, .receipt, .bankStatement]
            let accents: [UInt32] = [0x5A83BF, 0xBB924A, 0x6C956D]
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    PaperSketch(kind: kinds[i], amount: i == 0 ? "$96" : nil, accent: accents[i])
                        .rotationEffect(.degrees(Double(i - 1) * 11))
                        .offset(x: CGFloat(i - 1) * 16, y: CGFloat(abs(i - 1)) * 4)
                }
            }
            .frame(width: 110, height: 90)
            VStack(alignment: .leading, spacing: 10) {
                Text("Ready to read \(folder.name)").font(.serif(22)).foregroundStyle(Paper.ink)
                FactRow(facts: [
                    Fact("calendar", "Dates"), Fact("dollarsign.circle", "Totals"), Fact("person.crop.circle", "Who sent it"),
                    Fact("lock.fill", "On this Mac"), Fact("hand.raised.fill", "Nothing moves yet", tint: Paper.amber),
                ])
                Text("macOS may ask to let Kipple see this folder: click OK.")
                    .font(.caption).foregroundStyle(Paper.muted)
            }
            .frame(maxWidth: 420, alignment: .leading)
        }
    }
}

// MARK: - A file on the desk

struct DeskCard: View {
    let file: DeskFile
    let spot: DeskLayout.Spot
    let index: Int
    /// Its turn in the sort (off the top of the pile first), and how many are on the desk.
    let rank: Int
    let count: Int
    let target: CGPoint?
    let flying: Bool
    let read: Bool
    @Binding var hovered: String?
    @State private var lifted = false
    @State private var t: CGFloat = 0
    @Environment(\.deskFilm) private var film

    var body: some View {
        // Filmstrips draw the sort at a fixed point; otherwise the card's own animation state.
        let stage: Double? = film.map { flying ? DeskLayout.filmStage(progress: $0, rank: rank, count: count) : 0 }
        let lifted = stage.map { $0 > 0 && (target == nil || $0 < 1) } ?? self.lifted
        let t: CGFloat = stage.map { target == nil ? 0 : CGFloat(max(0, ($0 - 0.22) / 0.78)) } ?? self.t
        let start = spot.center
        let end = target ?? start
        var rng = SeededRandom(seed: UInt64(index + 7))
        let control = CGPoint(x: (start.x + end.x) / 2 + CGFloat(rng.next() * 60 - 30),
                              y: min(start.y, end.y) - CGFloat(50 + rng.next() * 60))
        let isHovered = hovered == file.id
        VStack(spacing: 5) {
            DeskThumb(file: file)
                .overlay(alignment: .topTrailing) { badge }
                .frame(width: DeskLayout.card.width, height: 64, alignment: .bottom)
                .shadow(color: lifted ? Paper.accent.opacity(0.45) : .clear, radius: lifted ? 8 : 0)
                .offset(y: lifted || isHovered ? -4 : 0)
                .scaleEffect(lifted ? 1.05 : 1, anchor: .bottom)
            nameLabel(lifted: lifted)
                .modifier(FlightOpacity(t: t, hideAfter: 0.05, active: true))
        }
        .frame(width: DeskLayout.card.width, height: DeskLayout.card.height, alignment: .top)
        .opacity(file.included || flying ? 1 : 0.6)
        .modifier(DeskFlight(t: t, from: start, to: end, control: control, startAngle: spot.r,
                             endScale: target == nil ? 1 : 0.42))
        // Follows the flight frame by frame: fully visible in the air, gone only as it lands in the folder.
        .modifier(FlightOpacity(t: t, hideAfter: 0.97, active: target != nil))
        .contentShape(Rectangle())
        // Once it has flown into its folder it's gone from the desk: no hover, no menu where it used to lie.
        .allowsHitTesting(!(target != nil && flying))
        .onHover { on in
            if on { hovered = file.id } else if hovered == file.id { hovered = nil }
        }
        .contextMenu {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }
            Button("Open") { NSWorkspace.shared.open(file.url) }
        }
        .onAppear { if flying { finish() } }
        .onChange(of: flying) { _, now in
            if now { go() } else { self.lifted = false; self.t = 0 }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(file.isRenamed ? "\(file.oldName), will be named \(file.newName)" : file.oldName)
        .accessibilityValue(file.folder.map { "Goes to \($0)" } ?? "Stays here")
        .accessibilityAction(named: "Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }
        .accessibilityAction(named: "Open") { NSWorkspace.shared.open(file.url) }
    }

    @ViewBuilder private var badge: some View {
        if read {
            Image(systemName: "checkmark").font(.system(size: 7, weight: .heavy)).foregroundStyle(.white)
                .frame(width: 14, height: 14).background(Paper.accent, in: Circle())
                .offset(x: 6, y: -6)
                .transition(.scale.combined(with: .opacity))
        } else if file.notSure {
            Text("?").font(.system(size: 9, weight: .heavy)).foregroundStyle(.white)
                .frame(width: 14, height: 14).background(Paper.amber, in: Circle())
                .offset(x: 6, y: -6)
        }
    }

    /// The old name, and the new one once it lifts (rename-on-lift). A file renamed in place keeps its new name.
    private func nameLabel(lifted: Bool) -> some View {
        let showNew = (lifted || flying) && file.isRenamed
        return Text(showNew ? file.newName : file.oldName)
            .font(.system(size: 11, weight: showNew ? .semibold : .regular))
            .foregroundStyle(lifted && file.isRenamed ? Paper.accent : Paper.ink)
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.horizontal, 4).padding(.vertical, 1)
            .background(Paper.background.opacity(0.92), in: RoundedRectangle(cornerRadius: 4))
            .frame(maxWidth: DeskLayout.card.width)
            .contentTransition(.opacity)
            .animation(.easeOut(duration: 0.3), value: showNew)
    }

    private func go() {
        if Motion.reduced { finish(); return }
        withAnimation(.spring(duration: 0.25)) { lifted = true }
        guard target != nil else {
            // Renamed in place: it lifts, shows its new name, and settles back down.
            Task {
                try? await Task.sleep(for: .seconds(0.9))
                withAnimation(.spring(duration: 0.3)) { lifted = false }
            }
            return
        }
        Task {
            try? await Task.sleep(for: .seconds(DeskLayout.lift))
            withAnimation(.timingCurve(0.45, 0.05, 0.35, 1, duration: DeskLayout.flight)) { t = 1 }
        }
    }

    private func finish() {
        lifted = false
        t = target == nil ? 0 : 1
    }
}

/// Hides a flying file (or its label) only once the animated flight passes a point. A plain `.opacity(t > x ? 0 : 1)`
/// would read `t`'s final value and fade over the whole flight instead.
struct FlightOpacity: ViewModifier, Animatable {
    var t: CGFloat
    let hideAfter: CGFloat
    let active: Bool

    // ViewModifier makes the type main-actor; Animatable asks for a nonisolated value (a plain number here).
    nonisolated var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    func body(content: Content) -> some View {
        content.opacity(active && t > hideAfter ? 0 : 1)
    }
}

/// A file flying along an arc from its spot on the desk into its folder, straightening and shrinking on the way.
struct DeskFlight: GeometryEffect {
    var t: CGFloat
    let from: CGPoint
    let to: CGPoint
    let control: CGPoint
    let startAngle: Double
    let endScale: CGFloat

    var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let u = 1 - t
        let x = u * u * from.x + 2 * u * t * control.x + t * t * to.x
        let y = u * u * from.y + 2 * u * t * control.y + t * t * to.y
        let s = 1 + (endScale - 1) * t + sin(t * .pi) * 0.08
        let angle = startAngle * Double(u) * .pi / 180
        let m = CGAffineTransform(translationX: x, y: y)
            .rotated(by: angle)
            .scaledBy(x: s, y: s)
            .translatedBy(x: -size.width / 2, y: -size.height / 2)
        return ProjectionTransform(m)
    }
}

/// The real preview when macOS can make one; otherwise a little sketch of what the file is.
struct DeskThumb: View {
    let file: DeskFile

    var body: some View {
        let accent = file.folder.map { FolderPalette.colors(for: $0).dark } ?? Paper.hex(0x8B8377)
        Group {
            if let image = Thumbnails.shared.images[file.id] {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 66, maxHeight: 62)
                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                    .shadow(color: .black.opacity(0.22), radius: 4, y: 3)
            } else {
                PaperSketch(kind: file.kind ?? Self.guess(file.url), amount: file.amount, accent: accent.rgb, url: file.url)
            }
        }
        .task(id: file.id) { await Thumbnails.shared.load(file.url, id: file.id) }
    }

    /// While reading, before Kipple knows: a guess from the name, only for the sketch.
    static func guess(_ url: URL) -> FileKind {
        let ext = url.pathExtension.lowercased(), name = url.lastPathComponent.lowercased()
        if name.hasPrefix("screenshot") || name.hasPrefix("screen shot") { return .screenshot }
        switch ext {
        case "pdf", "doc", "docx", "pages", "txt", "rtf": return .document
        case "heic", "jpg", "jpeg", "png", "gif", "tiff", "webp": return .photo
        case "mov", "mp4", "m4v": return .video
        case "xls", "xlsx", "csv", "numbers": return .spreadsheet
        case "dmg", "pkg": return .installer
        case "zip", "gz", "tar", "rar", "7z": return .archive
        default: return .other
        }
    }
}

/// Drawn stand-ins for a file's first page, like the landing page's: a bill with its total, a ticket, a photo, a window.
struct PaperSketch: View {
    let kind: FileKind
    var amount: String? = nil
    var accent: UInt32 = 0x8B8377
    var url: URL? = nil

    var body: some View {
        let a = Color(nsColor: Paper.hex(accent))
        switch kind {
        case .ticket, .booking:
            ZStack(alignment: .leading) {
                paper
                Rectangle().fill(a).frame(width: 13)
                VStack(alignment: .leading, spacing: 4) {
                    Text("LIS › OPO").font(.system(size: 6, weight: .bold)).foregroundStyle(Paper.hex(0x2B2721).swiftUIColor)
                    HStack(spacing: 1.2) { ForEach(0..<14, id: \.self) { i in Rectangle().fill(.black.opacity(0.7)).frame(width: i % 3 == 0 ? 1.6 : 0.8, height: 8) } }
                }
                .padding(.leading, 18)
            }
            .frame(width: 62, height: 32)
        case .photo, .image:
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(LinearGradient(colors: [Paper.hex(0xF2C38B).swiftUIColor, Paper.hex(0xD98A6A).swiftUIColor, Paper.hex(0x7A6CA8).swiftUIColor],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .bottom) {
                    Path { p in p.move(to: CGPoint(x: 0, y: 30)); p.addLine(to: CGPoint(x: 20, y: 18)); p.addLine(to: CGPoint(x: 34, y: 28))
                        p.addLine(to: CGPoint(x: 46, y: 20)); p.addLine(to: CGPoint(x: 58, y: 30)); p.addLine(to: CGPoint(x: 58, y: 40)); p.addLine(to: CGPoint(x: 0, y: 40)); p.closeSubpath() }
                        .fill(Paper.hex(0x4D3C5E).swiftUIColor.opacity(0.75))
                }
                .padding(2)
                .background(.white, in: RoundedRectangle(cornerRadius: 3))
                .frame(width: 62, height: 46)
                .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
        case .screenshot:
            VStack(spacing: 0) {
                HStack(spacing: 2) { ForEach(0..<3, id: \.self) { _ in Circle().fill(.black.opacity(0.18)).frame(width: 3, height: 3) }; Spacer() }
                    .padding(.horizontal, 3).frame(height: 7).background(Paper.hex(0xE9E4DC).swiftUIColor)
                VStack(alignment: .leading, spacing: 3) {
                    RoundedRectangle(cornerRadius: 1).fill(a.opacity(0.7)).frame(width: 30, height: 4)
                    RoundedRectangle(cornerRadius: 1).fill(.black.opacity(0.12)).frame(width: 44, height: 3)
                    RoundedRectangle(cornerRadius: 1).fill(.black.opacity(0.12)).frame(width: 36, height: 3)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(4)
            }
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            .frame(width: 62, height: 42)
            .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
        case .video:
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Paper.hex(0x2B2721).swiftUIColor)
                .overlay { Image(systemName: "play.fill").font(.system(size: 12)).foregroundStyle(.white.opacity(0.85)) }
                .frame(width: 62, height: 40)
                .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
        case .installer, .archive, .audio, .other:
            Image(nsImage: Self.icon(for: url))
                .resizable()
                .frame(width: 52, height: 52)
                .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
        default:
            ZStack(alignment: .topLeading) {
                paper
                Rectangle().fill(a).frame(height: 8)
                VStack(alignment: .leading, spacing: 3) {
                    RoundedRectangle(cornerRadius: 1).fill(Paper.hex(0xD9D2C6).swiftUIColor).frame(width: 24, height: 2)
                    RoundedRectangle(cornerRadius: 1).fill(Paper.hex(0xD9D2C6).swiftUIColor).frame(width: 31, height: 2)
                    RoundedRectangle(cornerRadius: 1).fill(Paper.hex(0xD9D2C6).swiftUIColor).frame(width: 18, height: 2)
                }
                .padding(.leading, 6).padding(.top, 14)
                if let amount {
                    Text(amount).font(.system(size: 6.5, weight: .bold)).foregroundStyle(Paper.hex(0x2B2721).swiftUIColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding(4)
                }
            }
            .frame(width: 46, height: 60)
        }
    }

    private var paper: some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(.white)
            .shadow(color: .black.opacity(0.16), radius: 0.5)
            .shadow(color: .black.opacity(0.2), radius: 4, y: 3)
    }

    static func icon(for url: URL?) -> NSImage {
        guard let url else { return NSWorkspace.shared.icon(for: .data) }
        return TidyModel.icon(for: url)
    }
}

// MARK: - Small pieces shared with the list

/// The file's real preview in a list row, or its icon until macOS has made one.
struct RowThumb: View {
    let item: TidyItem

    var body: some View {
        Group {
            if let image = Thumbnails.shared.images[item.id] {
                Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                    .shadow(color: .black.opacity(0.15), radius: 1.5, y: 1)
            } else {
                Image(nsImage: TidyModel.icon(for: item.source)).resizable()
            }
        }
        .frame(width: 30, height: 30)
        .task(id: item.id) { await Thumbnails.shared.load(item.source, id: item.id) }
    }
}

/// "Invoices" with a little folder in that folder's shelf colour.
struct FolderChip: View {
    let name: String

    var body: some View {
        let c = FolderPalette.colors(for: name)
        HStack(spacing: 5) {
            ZStack {
                FolderBack().fill(Color(nsColor: c.dark))
                FolderFront().fill(Color(nsColor: c.light))
            }
            .frame(width: 96, height: 80)
            .scaleEffect(0.16)
            .frame(width: 15, height: 13)
            Text(name).lineLimit(1)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Color(nsColor: c.light).opacity(0.22), in: Capsule())
    }
}

// MARK: - Folders on the shelf

struct ShelfFolder: View {
    let name: String
    let planned: Int
    let landed: Int
    let peeking: [DeskFile]
    let sorting: Bool
    let selected: Bool
    @Binding var open: String?

    var body: some View {
        let colors = FolderPalette.colors(for: name)
        let isOpen = open == name && !peeking.isEmpty
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                FolderBack().fill(Color(nsColor: colors.dark))
                ForEach(Array(peeking.enumerated()), id: \.element.id) { n, file in
                    DeskThumb(file: file)
                        .scaleEffect(0.5, anchor: .top)
                        .frame(width: 50, height: 34, alignment: .top)
                        .rotationEffect(.degrees(Double(n % 2 == 0 ? -1 : 1) * Double(2 + (n % 3) * 2)), anchor: .bottom)
                        .offset(x: 23 + CGFloat((n % 3) - 1) * 9, y: isOpen ? -12 : 6 + CGFloat(n % 2) * 3)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                FolderFront().fill(LinearGradient(colors: [Color(nsColor: colors.light.blended(withFraction: 0.18, of: .white) ?? colors.light),
                                                           Color(nsColor: colors.light)], startPoint: .top, endPoint: .bottom))
                FolderFront().stroke(Color.black.opacity(0.06), lineWidth: 0.8)
                Path { p in p.move(to: CGPoint(x: 6, y: 27)); p.addLine(to: CGPoint(x: 90, y: 27)) }
                    .stroke(.white.opacity(0.55), lineWidth: 1.2)
                if selected {
                    FolderFront().stroke(Paper.accent, lineWidth: 2)
                }
            }
            .frame(width: DeskLayout.folderSize.width, height: DeskLayout.folderSize.height)
            .keyframeAnimator(initialValue: CGFloat(0), trigger: landed) { content, lift in
                content.offset(y: -lift).scaleEffect(1 + lift / 50, anchor: .bottom)
            } keyframes: { _ in
                KeyframeTrack {
                    SpringKeyframe(3, duration: 0.14)
                    SpringKeyframe(0, duration: 0.3, spring: .bouncy)
                }
            }
            .shadow(color: .black.opacity(0.12), radius: 5, y: 4)
            Spacer().frame(height: 30)
            VStack(spacing: 1) {
                Text(name).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Paper.ink)
                    .lineLimit(1).minimumScaleFactor(0.78)
                Text(countText).font(.system(size: 11)).monospacedDigit()
                    .foregroundStyle(landed > 0 ? Paper.accent : Paper.muted)
                    .fontWeight(landed > 0 ? .semibold : .regular)
                    .contentTransition(.numericText())
            }
            .frame(width: DeskLayout.folderSlot)
        }
        .frame(width: DeskLayout.folderSlot)
        .contentShape(Rectangle())
        .onHover { on in
            if on { open = name } else if open == name { open = nil }
        }
        .animation(Motion.spring(.spring(duration: 0.4, bounce: 0.3)), value: isOpen)
        .animation(Motion.spring(.spring(duration: 0.4)), value: peeking.count)
        .help(helpText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name) folder, \(countText)")
        .accessibilityAddTraits(.isButton)
    }

    private var countText: String {
        if sorting || landed > 0 { return landed == 0 ? "Empty" : "\(landed) file\(landed == 1 ? "" : "s")" }
        return "\(planned) to file"
    }

    private var helpText: String {
        guard !peeking.isEmpty else { return sorting ? name : "Click to see just these files below" }
        return peeking.map(\.newName).joined(separator: "\n")
    }
}

/// Folder shapes from the landing page (96 × 80).
struct FolderBack: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 6, y: 16)); p.addQuadCurve(to: CGPoint(x: 13, y: 9), control: CGPoint(x: 6, y: 9))
        p.addLine(to: CGPoint(x: 33, y: 9)); p.addQuadCurve(to: CGPoint(x: 40, y: 12.5), control: CGPoint(x: 37.5, y: 9))
        p.addLine(to: CGPoint(x: 42.5, y: 16)); p.addLine(to: CGPoint(x: 83, y: 16))
        p.addQuadCurve(to: CGPoint(x: 90, y: 23), control: CGPoint(x: 90, y: 16))
        p.addLine(to: CGPoint(x: 90, y: 73)); p.addQuadCurve(to: CGPoint(x: 85, y: 78), control: CGPoint(x: 90, y: 78))
        p.addLine(to: CGPoint(x: 11, y: 78)); p.addQuadCurve(to: CGPoint(x: 6, y: 73), control: CGPoint(x: 6, y: 78))
        p.closeSubpath()
        return p
    }
}

struct FolderFront: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 2.5, y: 29)); p.addQuadCurve(to: CGPoint(x: 6, y: 25.5), control: CGPoint(x: 2.5, y: 25.5))
        p.addLine(to: CGPoint(x: 90, y: 25.5)); p.addQuadCurve(to: CGPoint(x: 93.5, y: 29), control: CGPoint(x: 93.5, y: 25.5))
        p.addLine(to: CGPoint(x: 90.5, y: 74.5)); p.addQuadCurve(to: CGPoint(x: 86.5, y: 78), control: CGPoint(x: 90, y: 78))
        p.addLine(to: CGPoint(x: 9.5, y: 78)); p.addQuadCurve(to: CGPoint(x: 5.5, y: 74.5), control: CGPoint(x: 6, y: 78))
        p.closeSubpath()
        return p
    }
}

// MARK: - Tip

struct DeskTip: View {
    static let width: CGFloat = 260
    let file: DeskFile
    let phase: TidyPhase

    var body: some View {
        let known = file.kind != nil
        VStack(alignment: .leading, spacing: 4) {
            Text(known && file.isRenamed ? file.newName : file.oldName)
                .font(.system(size: 12.5, weight: .semibold)).lineLimit(2)
            if known, let summary = file.summary, !summary.isEmpty {
                Text(summary).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.8)).lineLimit(2)
            }
            Text(chip).font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Paper.hex(file.folder == nil ? 0xF2C58C : 0x8FE0D2).swiftUIColor)
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(Paper.hex(file.folder == nil ? 0xC8802A : 0x2FA08F, 0.25).swiftUIColor, in: Capsule())
            Text(note).font(.system(size: 11)).foregroundStyle(Paper.hex(0x9FD8CC).swiftUIColor).lineLimit(2)
        }
        .foregroundStyle(.white)
        .padding(11)
        .frame(width: Self.width, alignment: .leading)
        .background(Paper.hex(0x221F1B, 0.95).swiftUIColor, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 14, y: 10)
    }

    private var chip: String {
        guard file.kind != nil else { return phase == .reading ? "Reading…" : "Not read yet" }
        if let folder = file.folder { return "Goes to \(folder)" }
        if file.notSure { return "Stays here: Kipple isn't sure" }
        if !file.included { return "Stays here: you left it out" }
        return file.isRenamed ? "Renamed, stays here" : "Stays as it is"
    }

    private var note: String {
        guard file.kind != nil else { return "Kipple reads it on your Mac, then names it and puts it away." }
        if file.isRenamed { return "Was \(file.oldName)" }
        if file.notSure { return "You can name it yourself in the list below." }
        return Namer.saysLittle((file.oldName as NSString).deletingPathExtension)
            ? "Nothing inside says what it is, so it keeps its name." : "Its name is already clear."
    }
}

// MARK: - Header

struct TidyHeader: View {
    let folder: TidyFolder
    @Environment(TidyModel.self) private var tidy
    @Environment(AppModel.self) private var app
    @State private var confirmingReread = false

    var body: some View {
        let phase = tidy.phase(folder)
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                title(phase).font(.serif(34)).foregroundStyle(Paper.ink).contentTransition(.opacity)
                    .lineLimit(2).minimumScaleFactor(0.8)   // narrow windows: two lines, never "ready to…"
                    .fixedSize(horizontal: false, vertical: true)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 7) {
                    Circle().fill(phase == .reading || phase == .applying ? Paper.amber : Paper.accent).frame(width: 6, height: 6)
                    Text(status(phase)).foregroundStyle(Paper.muted).lineLimit(2).contentTransition(.opacity)
                }
                .font(.callout)
            }
            Spacer(minLength: 12)
            HStack(spacing: 10) { buttons(phase) }
                .padding(.top, 4)
        }
        .animation(.easeOut(duration: 0.25), value: phase)
    }

    private func title(_ phase: TidyPhase) -> Text {
        let name = Text(folder.name).foregroundStyle(Paper.accent)
        guard tidy.settings != nil else { return Text("Tidy your ") + name }
        switch phase {
        case .idle: return Text("Your ") + name + Text(", ready to read")
        case .reading: return Text("Reading your ") + name
        case .ready:
            if tidy.plan(folder)?.isUnreadable == true { return Text("Kipple can't open your ") + name }
            return Text("Your ") + name + Text(", ready to sort")
        case .applying: return Text("Putting away your ") + name
        case .done:
            // Free's first files: the folder itself isn't put away yet.
            if !tidy.waiting(folder).isEmpty {
                let n = tidy.lastBatch(for: folder)?.changes.count
                    ?? (tidy.plan(folder)?.items ?? []).filter { tidy.flown.contains($0.id) }.count
                return Text("\(n) file\(n == 1 ? "" : "s")").foregroundStyle(Paper.accent) + Text(", put away")
            }
            return Text("Your ") + name + Text(", put away")
        }
    }

    private static let unreadable = "macOS isn't letting Kipple read this folder. Turn on Full Disk Access in Settings, or pick another folder."

    private func status(_ phase: TidyPhase) -> String {
        guard tidy.settings != nil else { return "First, choose where sorted files go. You can change it later in Settings." }
        if tidy.tidyIsOff { return "Renaming and sorting are both off in Settings › Tidy, so there's nothing to suggest." }
        // Only before reading: once there's a plan or a finished sort, its own status says more.
        if phase == .idle, !tidy.isPreview {
            if !FileManager.default.fileExists(atPath: folder.path) {
                return "This folder isn't there any more: it was moved or renamed, or its drive isn't connected."
            }
            if !FileManager.default.isReadableFile(atPath: folder.path) {
                return Self.unreadable
            }
        }
        switch phase {
        case .idle:
            return "Kipple suggests a clear name and a folder for each file. Nothing moves until you say so."
        case .reading:
            let p = tidy.progress
            guard p.totalJobs > 0 else { return "Opening \(folder.name)…" }
            return "Reading \(p.currentName.isEmpty ? "files" : p.currentName) · \(p.completedJobs) of \(p.totalJobs)"
        case .ready:
            guard let plan = tidy.plan(folder) else { return "" }
            if plan.isUnreadable { return Self.unreadable }
            let n = plan.changes.count
            guard n > 0 else { return "Everything here already has a clear name and a home." }
            let examples = plan.changes.filter(\.isRenamed).prefix(2).map(\.oldName)
            let like = examples.isEmpty ? "" : " with names like \(examples.joined(separator: " and "))"
            return "\(n) file\(n == 1 ? "" : "s")\(like) · sorted into \(destinationPhrase)"
        case .applying:
            let line = tidy.sortLine(for: folder)
            return line.isEmpty ? "Putting files away…" : line
        case .done(let message):
            let stayed = (tidy.plan(folder)?.items ?? []).filter { !tidy.flown.contains($0.id) }.count
            let waiting = tidy.waiting(folder).count
            let extra = waiting > 0 ? " · \(waiting) more \(waiting == 1 ? "is" : "are") ready to go"
                : stayed > 0 ? " · \(stayed) stayed where \(stayed == 1 ? "it was" : "they were")" : ""
            let sentence = message.hasSuffix(".") ? String(message.dropLast()) : message
            return sentence + extra + " · undo anytime in History"
        }
    }

    /// "folders in Documents" for the built-in choices; a chosen folder keeps its path exactly as written.
    private var destinationPhrase: String {
        switch tidy.settings?.destination {
        case .documents?: "folders in Documents"
        case .sameFolder?: "folders in the same place"
        case .custom(let path)?: "folders in " + (path as NSString).abbreviatingWithTildeInPath
        case nil: "folders"
        }
    }

    @ViewBuilder private func buttons(_ phase: TidyPhase) -> some View {
        if tidy.settings != nil {
            switch phase {
            case .idle:
                Button { tidy.read(folder) } label: { Label("Read the files", systemImage: "text.viewfinder") }
                    .buttonStyle(InkButtonStyle())
            case .reading:
                ProgressView().controlSize(.small)
                Button("Stop") { tidy.stopReading(folder) }
                    .buttonStyle(LineButtonStyle())
            case .applying:
                ProgressView().controlSize(.small)
            case .ready:
                let n = tidy.plan(folder)?.changes.count ?? 0
                // Without Pro, the first files are free: the button says how many go now.
                let free = !app.isPro && tidy.freeSortsLeft > 0
                let now = tidy.nextToSort(folder).count
                Button("Read Again") {
                    if tidy.editedFolders.contains(folder.path) { confirmingReread = true } else { tidy.read(folder) }
                }
                .buttonStyle(LineButtonStyle())
                .confirmationDialog("Read \(folder.name) again?", isPresented: $confirmingReread) {
                    Button("Read Again") { tidy.read(folder) }
                } message: {
                    Text("The names you changed and the files you ticked or unticked here start over.")
                }
                Button { tidy.apply(folder) } label: {
                    Label("Sort \(now) file\(now == 1 ? "" : "s")\(free ? " free" : "")",
                          systemImage: app.isPro || free ? "tray.and.arrow.down" : "lock.fill")
                }
                .buttonStyle(InkButtonStyle())
                // ⌘Return, not Return: Return belongs to the rename field, and must never sort the whole folder.
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(n == 0)
                .help(free ? "Your first \(TidyModel.freeSorts) files are free. Renames and files them (⌘Return). Every change can be undone from History."
                      : "Renames and files them (⌘Return). Every change can be undone from History.")
            case .done:
                if let batch = tidy.lastBatch(for: folder) {
                    Button { tidy.undo(batch) } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                        .buttonStyle(LineButtonStyle())
                }
                let waiting = tidy.waiting(folder).count
                if waiting > 0 {
                    Button { tidy.apply(folder) } label: {
                        Label("Sort the other \(waiting == 1 ? "one" : "\(waiting)")",
                              systemImage: app.isPro || tidy.freeSortsLeft > 0 ? "tray.and.arrow.down" : "lock.fill")
                    }
                    .buttonStyle(InkButtonStyle())
                    .help(app.isPro ? "Renames and files them. Every change can be undone from History."
                          : "Your free files are sorted. The rest is part of Kipple Pro.")
                } else {
                    Button { tidy.read(folder) } label: { Label("Read \(folder.name) Again", systemImage: "arrow.clockwise") }
                        .buttonStyle(InkButtonStyle())
                }
            }
        }
    }
}

private extension NSColor {
    var swiftUIColor: Color { Color(nsColor: self) }

    var rgb: UInt32 {
        guard let c = usingColorSpace(.sRGB) else { return 0x8B8377 }
        return (UInt32(c.redComponent * 255) << 16) | (UInt32(c.greenComponent * 255) << 8) | UInt32(c.blueComponent * 255)
    }
}

/// A tiny thread-safe memo table.
final class LockedCache<Key: Hashable, Value>: @unchecked Sendable {
    private var table: [Key: Value] = [:]
    private let lock = NSLock()
    func get(_ key: Key) -> Value? { lock.lock(); defer { lock.unlock() }; return table[key] }
    func set(_ key: Key, _ value: Value) { lock.lock(); defer { lock.unlock() }; table[key] = value }
}
