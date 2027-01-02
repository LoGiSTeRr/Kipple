import SwiftUI
import AppKit
import QuartzCore
import KippleCore

/// Where things sit on the Storage stage, in design units. The stage is scaled as a whole to fit the window.
/// Wide puts the summary panel beside the jar; compact (narrow windows) shows it above the stage instead.
struct StageLayout: Equatable {
    var size: CGSize
    /// Top-left of the 380 × 500 jar drawing.
    var jarOrigin: CGPoint
    var shelf: CGRect
    var trashFrame: CGRect
    var hasPanel: Bool

    /// Room around the jar drawing for the kraft tag (left) and the lifted cork (top).
    static let jarMargin = CGSize(width: 64, height: 44)

    static let wide = StageLayout(
        size: CGSize(width: 920, height: 548), jarOrigin: CGPoint(x: 268, y: 20),
        shelf: CGRect(x: 248, y: 500, width: 672, height: 24),
        trashFrame: CGRect(x: 768, y: 362, width: 120, height: 150), hasPanel: true)
    static let compact = StageLayout(
        size: CGSize(width: 640, height: 548), jarOrigin: CGPoint(x: 52, y: 20),
        shelf: CGRect(x: 0, y: 500, width: 640, height: 24),
        trashFrame: CGRect(x: 494, y: 362, width: 120, height: 150), hasPanel: false)

    var trashMouth: CGPoint { CGPoint(x: trashFrame.midX, y: trashFrame.minY + 44) }
    /// Generous: dropping near the bin counts.
    var trashDropZone: CGRect { trashFrame.insetBy(dx: -30, dy: -48) }

    func stagePoint(jarX: Double, jarY: Double) -> CGPoint {
        CGPoint(x: Double(jarOrigin.x) + jarX, y: Double(jarOrigin.y) + jarY)
    }
    func jarPoint(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x - jarOrigin.x, y: p.y - jarOrigin.y) }
}

/// What a click on a stone that isn't Kipple's to clean explains: an app, a folder, macOS. Or, from the legend, all
/// the stones of one kind.
struct JarInfo: Identifiable, Equatable {
    /// `system` is macOS and its working files; `hidden` is what macOS keeps private.
    enum Kind: Equatable { case apps, files, folders, appData, system, hidden }
    let id: String
    let kind: Kind
    let bytes: Int64
    /// The stone that was clicked. Nil: everything of this kind.
    var stone: Pebble? = nil
    /// What's in it, biggest first.
    var contents: [SpacePart] = []
    /// Where the popover points, relative to the stage.
    let anchor: UnitPoint
}

/// A speck of dust on its way from a dissolving pebble to the Trash.
struct Dust: Identifiable {
    let id = UUID()
    let start: Date
    let duration: TimeInterval
    let points: [CGPoint]
    let color: Color
    let size: CGFloat
    var end: Date { start.addingTimeInterval(duration) }

    func position(at date: Date) -> CGPoint? {
        let t = date.timeIntervalSince(start) / duration
        guard t >= 0, t <= 1, points.count > 1 else { return nil }
        // Ease in-out along a polyline of curve samples.
        let e = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
        let f = e * Double(points.count - 1), i = min(points.count - 2, Int(f)), k = CGFloat(f - Double(i))
        let a = points[i], b = points[i + 1]
        return CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
    }
}

/// Calls back once per display refresh, in step with the screen (and during scrolling and resizing,
/// when a plain timer on the main queue would pause). Stops when the callback returns false.
@MainActor
final class FrameTicker: NSObject {
    var onFrame: ((Date) -> Bool)?
    private var link: CADisplayLink?
    private var timer: Timer?

    var isRunning: Bool { link != nil || timer != nil }

    func start() {
        guard !isRunning else { return }
        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let l = screen.displayLink(target: self, selector: #selector(frame(_:)))
            l.add(to: .main, forMode: .common)
            link = l
        } else {
            let t = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.fire() }
            }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
    }

    func stop() {
        link?.invalidate(); link = nil
        timer?.invalidate(); timer = nil
    }

    @objc private func frame(_ link: CADisplayLink) { fire() }

    private func fire() {
        if !(onFrame?(Date()) ?? false) { stop() }
    }
}

/// The Storage jar: pebbles for what's on the Mac, real physics, and the clean-up choreography.
/// It never removes anything itself: it only shows what AppModel did, after the user confirmed.
@MainActor
@Observable
final class JarModel {
    struct Stone: Identifiable {
        /// What's still there (shrinks when some of its items are cleaned).
        var pebble: Pebble
        /// As scanned. Used to put things back.
        let original: Pebble
        var radius: Double
        let unitOutline: Path
        var outline: Path
        var id: String { original.id }
    }

    /// A pebble lifted out by the user. Its body stays in the jar, so the pile doesn't move while dragging.
    struct Held {
        var index: Int
        var center: CGPoint
        var grab: CGSize
    }

    /// A dropped pebble gliding back to its place.
    struct Returning {
        var index: Int
        var from: CGPoint
        var start: Date
        static let duration: TimeInterval = 0.32
    }

    enum Focus: Equatable { case safe, review, guide, ai, apps, files, folders, appData, system, hidden }

    private enum Change {
        case removal(removed: Set<String>, inTrash: Set<String>)
        case restore(Set<String>)
        case trashEmptied(left: Int64)
    }

    private(set) var stones: [Stone] = []
    private(set) var world = JarWorld(bodies: [])
    private(set) var revealed: Set<String> = []
    private(set) var dissolved: Set<String> = []
    private(set) var dust: [Dust] = []
    /// What's in the Trash: as scanned, plus what Kipple moved there. Takes space until the Trash is emptied.
    private(set) var trashBytes: Int64 = 0
    /// False when the scan couldn't measure the Trash (no Full Disk Access) and Kipple hasn't emptied it.
    private(set) var trashKnown = false
    /// Cleaned since the scan (moved to the Trash or deleted).
    private(set) var cleanedBytes: Int64 = 0
    /// Bytes of a clean still on their way: the numbers rise as the dust lands in the Trash, not before it leaves.
    /// Runs on the jar's clock (the display, or the pretend clock of filmstrips), stepped by `tick`.
    @ObservationIgnored private var counting: Count?

    private struct Count {
        var from: Date, to: Date
        var cleaned: Int64, trash: Int64
        var addedCleaned: Int64 = 0, addedTrash: Int64 = 0
    }
    private(set) var isScanningBand = false
    private(set) var lidOpen = false
    private(set) var returning: Returning?
    private(set) var revealStart: Date?
    private(set) var isVisible = false
    /// The pebble the tip is about: under the mouse, or chosen with the arrow keys.
    var hoverID: String?
    var focus: Focus?
    var held: Held?
    var layout: StageLayout = .wide
    /// A section of the list below to scroll to (the legend asks for it).
    var scrollRequest: String?
    /// The explanation popover for apps, files, folders and macOS.
    var info: JarInfo?

    /// The app's icon for a bundle ID (set by AppModel), so stones and dust match the app.
    @ObservationIgnored var iconFor: ((String) -> NSImage?)?
    /// The app's name for a bundle ID, when it's installed: "com.tinyspeck.slackmacgap" is Slack.
    @ObservationIgnored var nameFor: ((String) -> String?)?
    @ObservationIgnored private let ticker = FrameTicker()
    @ObservationIgnored private var queue: [Change] = []
    @ObservationIgnored private var lastTick: Date?
    @ObservationIgnored private var lastActivity = Date()
    /// CI filmstrips: a pretend clock the renderer moves forward, so frames show the real choreography.
    @ObservationIgnored private(set) var simulatedNow: Date?
    @ObservationIgnored private var filming = false
    private var clock: Date { simulatedNow ?? Date() }
    /// Skip the choreography: Reduce Motion or plain screenshots (never while filming).
    private var instantMotion: Bool { Motion.reduced && !filming }
    @ObservationIgnored private var stepDebt: Double = 0
    @ObservationIgnored private var speed: Double = 2.1
    @ObservationIgnored private var scale: Double = 1
    @ObservationIgnored private var loadedReport: Date?

    init() {
        ticker.onFrame = { [weak self] now in self?.tick(now) ?? false }
    }

    var isEmpty: Bool { stones.isEmpty }
    var hasDust: Bool { !dust.isEmpty }
    var pileTop: Double { world.pileTop }
    func isRevealed(_ i: Int) -> Bool { revealed.contains(stones[i].id) }
    func isPresent(_ i: Int) -> Bool { world.bodies[i].alive && !dissolved.contains(stones[i].id) }
    var focusedIndex: Int? { hoverID.flatMap { id in stones.firstIndex { $0.id == id } } }

    func center(of i: Int) -> CGPoint {
        layout.stagePoint(jarX: world.bodies[i].x, jarY: world.bodies[i].y)
    }

    // MARK: Looks (shared with the views, so stones and dust agree)

    func icon(for pebble: Pebble) -> NSImage? { pebble.bundleID.flatMap { iconFor?($0) } }

    /// Space known only as one number (private folders) is drawn as several stones of the same name. For one of
    /// those, the whole number: the size of a drawn stone isn't the size of anything on the disk.
    /// Nil for a stone that is something by itself.
    func wholeBytes(of pebble: Pebble) -> Int64? {
        guard pebble.isSlice, let cut = pebble.id.lastIndex(of: "#") else { return nil }
        let prefix = pebble.id[...cut]
        return stones.filter { $0.pebble.id.hasPrefix(prefix) }.reduce(0) { $0 + $1.pebble.bytes }
    }

    /// An app's folder is called what the app is called.
    private func named(_ pebble: Pebble) -> Pebble {
        guard case .place = pebble.kind, let name = pebble.bundleID.flatMap({ nameFor?($0) }) else { return pebble }
        var p = pebble
        p.title = name
        p.shortName = PebbleBuilder.shortName(for: name)
        return p
    }

    func look(for pebble: Pebble) -> StoneColors.Look {
        let tint = pebble.bundleID.flatMap { id in icon(for: pebble).flatMap { IconTint.tint(for: $0, key: id) } }
        return StoneColors.look(for: pebble, iconTint: tint)
    }

    // MARK: Visibility

    /// The jar only animates while it's on screen; a pour that finished off screen would be missed.
    func setVisible(_ visible: Bool) {
        guard isVisible != visible else { return }
        isVisible = visible
        if visible { run() } else { ticker.stop(); settleCount() }
    }

    // MARK: Scanning and loading

    /// A scan is running. The first time the jar is empty; on a rescan the pebbles stay while the band sweeps.
    func beginScan() {
        isScanningBand = true
        if stones.isEmpty {
            world = JarWorld(bodies: []); revealed = []; dissolved = []; dust = []
        }
    }

    /// The scan stopped or failed without a new report.
    func endScan() {
        isScanningBand = false
    }

    /// Fill the jar from a finished scan. First scan: pour, then reveal. Rescan: the pebbles stay where they were
    /// and only new ones drop in. Static (screenshots, Reduce Motion): settled and revealed at once.
    /// `keepCleaned`: the same results again with something left out (Don't Suggest This Again): what was cleaned
    /// this session stays shown (the "cleaned" glass, Put Back).
    func load(report: ScanReport, disk: DiskInfo?, animated: Bool, force: Bool = false, keepCleaned: Bool = false) {
        guard force || loadedReport != report.finishedAt else { return }
        settleCount()
        let cleanedBefore = cleanedBytes, trashBefore = trashBytes
        loadedReport = report.finishedAt
        var previous: [String: CGPoint] = [:]
        for i in stones.indices where world.bodies.indices.contains(i) && isPresent(i) {
            previous[stones[i].id] = CGPoint(x: world.bodies[i].x, y: world.bodies[i].y)
        }
        isScanningBand = false
        dissolved = []; dust = []; queue = []; held = nil; returning = nil; hoverID = nil; revealStart = nil
        cleanedBytes = keepCleaned ? cleanedBefore : 0
        let trash = PebbleBuilder.trashBytes(in: report)
        // Without Full Disk Access a scan can't measure the Trash: what was known a moment ago (what Kipple just
        // moved there, say) stays, rather than the bin going blank and Empty Trash disappearing.
        trashKnown = trash != nil || trashBefore > 0
        trashBytes = trash ?? trashBefore

        let pebbles = PebbleBuilder.pebbles(from: report).map { named($0) }
        // The Trash sits in the bin, so the jar holds the rest of what's used.
        let used = disk.map { Double(max(0, $0.usedBytes - trashBytes)) / Double(max(1, $0.totalBytes)) } ?? 0.8
        scale = PebbleBuilder.scale(for: pebbles, usedFraction: used)
        let radii = pebbles.map { PebbleBuilder.radius(bytes: $0.bytes, scale: scale) }
        let (bodies, order) = PebbleBuilder.bodies(for: pebbles, radii: radii)
        var rng = SeededRandom(seed: 5)
        stones = order.map { i in
            let unit = Self.stonePath(rng: &rng)
            return Stone(pebble: pebbles[i], original: pebbles[i], radius: radii[i],
                         unitOutline: unit, outline: Self.scaled(unit, radii[i]))
        }
        world = JarWorld(bodies: bodies)
        let all = Set(stones.map(\.id))
        let instant = !animated || instantMotion

        if !previous.isEmpty && !instant {
            var drops = 0
            for i in stones.indices {
                if let p = previous[stones[i].id] {
                    world.place(i, x: Double(p.x), y: Double(p.y))
                } else {
                    world.schedule(.drop(i), afterSteps: drops * 8)
                    drops += 1
                }
            }
            revealed = all
            speed = 1.45
            run()
        } else {
            world.schedulePour()
            if instant {
                world.runUntilSettled()
                revealed = all
            } else {
                revealed = Set(stones.filter { $0.pebble.culpritID == nil }.map(\.id))
                lidOpen = true   // the cork is out while pebbles pour in; tick puts it back once they've landed
                speed = 2.1
                run()
            }
        }
    }

    // MARK: Changes from AppModel, played when the jar can be seen

    /// Items that are now gone. Played later, when no sheet covers the jar.
    func enqueueRemoval(removed: Set<String>, inTrash: Set<String>) {
        guard !removed.isEmpty else { return }
        queue.append(.removal(removed: removed, inTrash: inTrash))
    }

    /// Items that came back from the Trash (Put Back).
    func enqueueRestore(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        queue.append(.restore(ids))
    }

    /// `left`: what couldn't be removed (locked, or still in use) and still takes its space.
    func enqueueTrashEmptied(left: Int64 = 0) { queue.append(.trashEmptied(left: left)) }

    var hasQueuedChanges: Bool { !queue.isEmpty }

    /// The Trash was measured again (the user may have emptied it in Finder).
    func setTrash(bytes: Int64) {
        settleCount()
        trashBytes = max(0, bytes)
        trashKnown = true
    }

    /// Play everything that happened while a sheet covered the jar or the jar was off screen.
    func playQueued() {
        guard !queue.isEmpty, isVisible || Motion.isStatic || filming else { return }
        let changes = queue
        queue = []
        for change in changes {
            switch change {
            case .removal(let removed, let inTrash): playRemoval(removed: removed, inTrash: inTrash)
            case .restore(let ids): playRestore(ids)
            case .trashEmptied(let left): settleCount(); trashBytes = max(0, left); trashKnown = true
            }
        }
    }

    private func playRemoval(removed: Set<String>, inTrash: Set<String>) {
        let skipping = Set(stones.indices.filter { dissolved.contains(stones[$0].id) })
        let r = PebbleBuilder.removal(of: stones.map(\.pebble), removed: removed, inTrash: inTrash, skipping: skipping)
        guard r.cleanedBytes > 0 || !r.gone.isEmpty else { return }
        let instant = instantMotion
        let now = clock
        settleCount()
        if instant {
            cleanedBytes += r.cleanedBytes
            trashBytes += r.trashBytes
        } else {
            // The first specks reach the Trash after about 1.3 s, the last about 2 s after the last pebble starts.
            let last = r.gone.isEmpty ? 0 : min(0.12, 1.1 / Double(r.gone.count)) * Double(r.gone.count - 1)
            countUp(cleaned: r.cleanedBytes, trash: r.trashBytes, from: 1.3, to: last + 2.1)
        }

        // Partly cleaned: the pebble shrinks and sheds a little dust.
        for i in r.shrunk {
            let before = stones[i].radius
            stones[i].pebble = stones[i].pebble.removing(removed)
            resize(i)
            if !instant { spawnDust(from: i, share: max(0.25, 1 - stones[i].radius / before), start: now) }
        }

        // All gone: top of the pile first, a beat apart; the whole thing takes at most about a second.
        let order = r.gone.sorted { world.bodies[$0].y < world.bodies[$1].y }
        let specks = order.reduce(0) { $0 + Self.speckCount(radius: world.bodies[$1].radius) }
        let thin = min(1, 700 / Double(max(1, specks)))
        let gap = order.isEmpty ? 0 : min(0.12, 1.1 / Double(order.count))
        for (n, i) in order.enumerated() {
            dissolved.insert(stones[i].id)
            if held?.index == i { held = nil }
            if returning?.index == i { returning = nil }
            if hoverID == stones[i].id { hoverID = nil }
            // Without motion too, one after the other, just not shown: with everything gone at once the rest never got
            // moving, and stones stayed hanging where the pile had been.
            let delay = Double(n) * gap
            if !instant { spawnDust(from: i, share: thin, start: now.addingTimeInterval(delay)) }
            world.schedule(.remove(i), afterSteps: Int(delay * JarWorld.stepsPerSecond * 1.45) + 1)
        }
        if instant {
            world.runUntilSettled()
            return
        }
        lidOpen = true
        speed = 1.45
        run()
    }

    /// Adds a clean to the counters bit by bit while its dust lands.
    private func countUp(cleaned: Int64, trash: Int64, from: Double, to: Double) {
        let now = clock
        counting = Count(from: now.addingTimeInterval(from), to: now.addingTimeInterval(max(from + 0.2, to)),
                         cleaned: cleaned, trash: trash)
    }

    /// One frame of a count: the counters follow the share of the dust window that has passed.
    private func stepCount(_ now: Date) {
        guard var c = counting else { return }
        let f = min(1, max(0, now.timeIntervalSince(c.from) / c.to.timeIntervalSince(c.from)))
        let eased = 1 - (1 - f) * (1 - f)
        let wantCleaned = Int64(Double(c.cleaned) * eased), wantTrash = Int64(Double(c.trash) * eased)
        if f >= 1 {
            settleCount()
            return
        }
        if wantCleaned != c.addedCleaned { cleanedBytes += wantCleaned - c.addedCleaned; c.addedCleaned = wantCleaned }
        if wantTrash != c.addedTrash { trashBytes += wantTrash - c.addedTrash; c.addedTrash = wantTrash }
        counting = c
    }

    /// Finishes a count in progress at once (a new clean, a Put Back, a fresh scan, the Trash measured again).
    private func settleCount() {
        guard let c = counting else { return }
        counting = nil
        cleanedBytes += c.cleaned - c.addedCleaned
        trashBytes += c.trash - c.addedTrash
    }

    private func playRestore(_ ids: Set<String>) {
        settleCount()
        var drops = 0
        for i in stones.indices {
            let original = stones[i].original
            let back = Set(original.itemIDs).intersection(ids)
            guard !back.isEmpty else { continue }
            let wasGone = dissolved.contains(stones[i].id)
            let base = wasGone ? original.removing(Set(original.itemIDs)) : stones[i].pebble
            let next = base.restoring(back, from: original)
            let added = next.bytes - base.bytes
            guard added > 0 else { continue }
            stones[i].pebble = next
            cleanedBytes = max(0, cleanedBytes - added)
            trashBytes = max(0, trashBytes - added)
            resize(i)
            if wasGone {
                dissolved.remove(stones[i].id)
                world.schedule(.drop(i), afterSteps: drops * 10)
                drops += 1
            }
        }
        if instantMotion {
            world.runUntilSettled()
        } else {
            speed = 1.45
            run()
        }
    }

    private func resize(_ i: Int) {
        let r = PebbleBuilder.radius(bytes: stones[i].pebble.bytes, scale: scale)
        stones[i].radius = r
        stones[i].outline = Self.scaled(stones[i].unitOutline, r)
        world.resize(i, radius: r)
    }

    // MARK: Pointer and keyboard (stage coordinates)

    /// The pebble under a point. Small pebbles get a little extra reach so they're easy to hit.
    func stoneIndex(at point: CGPoint) -> Int? {
        let p = layout.jarPoint(point)
        var best: (index: Int, score: Double)?
        for i in stones.indices where isPresent(i) {
            let b = world.bodies[i]
            let d = hypot(Double(p.x) - b.x, Double(p.y) - b.y)
            guard d <= max(b.radius, 12) else { continue }
            let score = d - b.radius
            if best == nil || score < best!.score { best = (i, score) }
        }
        return best?.index
    }

    func canPickUp(_ i: Int) -> Bool {
        stones[i].pebble.isMovable && isRevealed(i) && isPresent(i)
    }

    func pickUp(_ i: Int, at point: CGPoint) {
        guard canPickUp(i) else { return }
        let c = center(of: i)
        held = Held(index: i, center: c, grab: CGSize(width: point.x - c.x, height: point.y - c.y))
        returning = nil
        hoverID = nil
    }

    func moveHeld(to point: CGPoint) {
        guard var h = held else { return }
        let r = CGFloat(stones[h.index].radius)
        h.center = CGPoint(x: min(layout.size.width - r, max(r, point.x - h.grab.width)),
                           y: min(layout.size.height - r, max(r, point.y - h.grab.height)))
        held = h
    }

    var heldOverTrash: Bool { held.map { layout.trashDropZone.contains($0.center) } ?? false }

    /// Let go. The pebble glides back to its place; if it was over the Trash, the caller asks the user
    /// to confirm, and it only crumbles once its items are really gone.
    func release() -> (pebble: Pebble, overTrash: Bool)? {
        guard let h = held else { return nil }
        let over = heldOverTrash
        held = nil
        glideBack(h)
        return (stones[h.index].pebble, over)
    }

    func cancelHeld() {
        guard let h = held else { return }
        held = nil
        glideBack(h)
    }

    private func glideBack(_ h: Held) {
        guard !instantMotion else { return }
        returning = Returning(index: h.index, from: h.center, start: clock)
        run()
    }

    /// Where a returning pebble is drawn right now.
    func returningCenter(at date: Date) -> CGPoint? {
        guard let r = returning else { return nil }
        let t = min(1, max(0, date.timeIntervalSince(r.start) / Returning.duration))
        let e = 1 - pow(1 - t, 3)
        let to = center(of: r.index)
        return CGPoint(x: r.from.x + (to.x - r.from.x) * e, y: r.from.y + (to.y - r.from.y) * e)
    }

    /// Arrow keys: move to the nearest pebble in that direction (the biggest one first).
    func moveKeyFocus(dx: Double, dy: Double) {
        let candidates = stones.indices.filter(isPresent)
        guard !candidates.isEmpty else { return }
        guard let cur = focusedIndex, candidates.contains(cur) else {
            hoverID = candidates.max { stones[$0].pebble.bytes < stones[$1].pebble.bytes }.map { stones[$0].id }
            return
        }
        let a = world.bodies[cur]
        var best: (index: Int, score: Double)?
        for i in candidates where i != cur {
            let b = world.bodies[i]
            let vx = b.x - a.x, vy = b.y - a.y
            let along = vx * dx + vy * dy
            guard along > 1 else { continue }
            let score = along + abs(vx * dy - vy * dx) * 2
            if best == nil || score < best!.score { best = (i, score) }
        }
        if let best { hoverID = stones[best.index].id }
    }

    // MARK: Explanations

    func infoKind(of pebble: Pebble) -> JarInfo.Kind? {
        switch pebble.kind {
        case .context(let id): return id == "apps" ? JarInfo.Kind.apps : JarInfo.Kind.files
        case .system: return pebble.isPrivate ? JarInfo.Kind.hidden : JarInfo.Kind.system
        case .place(let kind):
            switch kind.group {
            case .folders: return JarInfo.Kind.folders
            case .appData: return JarInfo.Kind.appData
            case .macOS: return JarInfo.Kind.system
            }
        case .found: return nil
        }
    }

    private func anchor(at i: Int) -> UnitPoint {
        let c = center(of: i)
        return UnitPoint(x: c.x / layout.size.width, y: c.y / layout.size.height)
    }

    /// Explain a pebble that isn't Kipple's to clean: that one app or folder, with its own size.
    func showInfo(for i: Int) {
        if let found = describe(i) { info = found }
    }

    /// Explain everything of a kind, pointing at its biggest pebble (the legend asks for it).
    func showInfo(kind: JarInfo.Kind) {
        if let found = describe(kind, at: nil) { info = found }
    }

    private func describe(_ i: Int) -> JarInfo? {
        let pebble = stones[i].pebble
        guard let kind = infoKind(of: pebble) else { return nil }
        // A drawn slice of one number has nothing of its own to say: explain the whole.
        guard !pebble.isSlice else { return describe(kind, at: i) }
        return JarInfo(id: stones[i].id, kind: kind, bytes: pebble.bytes, stone: pebble, contents: pebble.contents,
                       anchor: anchor(at: i))
    }

    private func describe(_ kind: JarInfo.Kind, at index: Int?) -> JarInfo? {
        let match = stones.indices.filter { isPresent($0) && infoKind(of: stones[$0].pebble) == kind }
            .sorted { stones[$0].pebble.bytes > stones[$1].pebble.bytes }
        guard let i = index ?? match.first else { return nil }
        let biggest = match.map { stones[$0].pebble }.filter { !$0.isSlice }.map { p in
            SpacePart(name: p.title, url: p.url ?? URL(fileURLWithPath: "/", isDirectory: true), bytes: p.bytes, bundleID: p.bundleID)
        }
        return JarInfo(id: stones[i].id, kind: kind, bytes: match.reduce(Int64(0)) { $0 + stones[$1].pebble.bytes },
                       contents: biggest.count > 1 ? biggest : [], anchor: anchor(at: i))
    }

    // MARK: Focus

    func matchesFocus(_ stone: Stone) -> Bool {
        guard let focus else { return true }
        switch (focus, stone.pebble.kind) {
        case (.safe, .found): return stone.pebble.risk == .safe
        case (.review, .found): return stone.pebble.risk == .review && stone.pebble.category != .aiAnalysis
        case (.guide, .found): return stone.pebble.risk == .guideOnly && stone.pebble.category != .aiAnalysis
        case (.ai, .found): return stone.pebble.category == .aiAnalysis
        case (.apps, .context(let id)): return id == "apps"
        case (.files, .context(let id)): return id != "apps"
        case (.system, .system): return !stone.pebble.isPrivate
        case (.hidden, .system): return stone.pebble.isPrivate
        case (.folders, .place(let kind)): return kind.group == .folders
        case (.appData, .place(let kind)): return kind.group == .appData
        case (.system, .place(let kind)): return kind.group == .macOS
        default: return false
        }
    }

    // MARK: Loop

    private func run() {
        lastActivity = clock
        guard isVisible, !Motion.isStatic, !filming, !ticker.isRunning else { return }
        lastTick = nil
        ticker.start()
    }

    /// Advance by real time (a slow frame never slows the story). Returns false when there's nothing left to animate.
    private func tick(_ now: Date) -> Bool {
        guard isVisible || filming else {
            settleCount() // off screen: the numbers elsewhere (banner, Trash) must not wait for an animation
            return false
        }
        // After a stall, skip ahead instead of running hundreds of steps in one frame.
        let elapsed = min(0.1, now.timeIntervalSince(lastTick ?? now))
        lastTick = now
        stepDebt += elapsed * JarWorld.stepsPerSecond * speed
        if stepDebt >= 1 {
            var w = world
            var steps = 0
            while stepDebt >= 1 && steps < 120 {
                w.step()
                stepDebt -= 1
                steps += 1
            }
            if steps == 120 { stepDebt = 0 }
            world = w
        }
        let idle = now.timeIntervalSince(lastActivity)
        // Reveal once the pour is quiet, or after a few seconds whatever the pile is doing.
        if revealStart == nil && revealed.count < stones.count && (world.isQuiet || (idle > 3 && !world.hasPendingEvents)) {
            revealStart = now
        }
        if let revealStart {
            revealBand(progress: now.timeIntervalSince(revealStart) / 1.6)
        }
        stepCount(now)
        if dust.contains(where: { $0.end < now }) { dust.removeAll { $0.end < now } }
        if let r = returning, now.timeIntervalSince(r.start) > Returning.duration { returning = nil }
        if lidOpen && dust.isEmpty && !world.hasPendingEvents { lidOpen = false }
        let moving = !world.isSettled && (idle < 8 || world.hasPendingEvents)
        return moving || !dust.isEmpty || returning != nil || revealStart != nil || counting != nil
    }

    /// The scan band rises through the jar and each stone it passes shows what it really is.
    private func revealBand(progress: Double) {
        let bandY = JarGeometry.floor - (JarGeometry.floor - JarGeometry.shoulder + 30) * min(1, progress)
        var next = revealed
        for i in stones.indices where world.bodies[i].alive && world.bodies[i].y >= bandY {
            next.insert(stones[i].id)
        }
        if progress >= 1 { next = Set(stones.map(\.id)) }
        if next != revealed { revealed = next }
        if progress >= 1 { revealStart = nil }
    }

    /// Where the reveal band is (jar units), while it runs.
    var bandY: Double? {
        guard let revealStart else { return nil }
        let p = clock.timeIntervalSince(revealStart) / 1.6
        return p < 1 ? JarGeometry.floor - (JarGeometry.floor - JarGeometry.shoulder + 30) * p : nil
    }

    // MARK: Dust

    private static func speckCount(radius: Double) -> Int { min(44, Int(12 + radius * 1.15)) }

    private func spawnDust(from i: Int, share: Double, start: Date) {
        let b = world.bodies[i]
        let from = center(of: i)
        let look = look(for: stones[i].pebble)
        let colors = [Color(nsColor: look.base), Color(nsColor: look.dark), Color(nsColor: look.light)]
        let mouth = layout.trashMouth
        let neckX = Double(layout.jarOrigin.x) + JarGeometry.middle, neckY = Double(layout.jarOrigin.y)
        let count = max(4, Int(Double(Self.speckCount(radius: b.radius)) * share))
        for _ in 0..<count {
            let a = Double.random(in: 0..<(2 * .pi)), rr = sqrt(Double.random(in: 0...1)) * b.radius * 0.85
            let s0 = CGPoint(x: Double(from.x) + cos(a) * rr, y: Double(from.y) + sin(a) * rr)
            let neck = CGPoint(x: neckX + .random(in: -44...44), y: neckY + .random(in: 16...36))
            let end = CGPoint(x: Double(mouth.x) + .random(in: -22...22), y: Double(mouth.y) + .random(in: -2...8))
            let c1 = CGPoint(x: s0.x + (neck.x - s0.x) * 0.3, y: neck.y + 40)
            let c2 = CGPoint(x: (neck.x + end.x) / 2 + .random(in: -24...24), y: min(neck.y, end.y) - .random(in: 10...44))
            var pts: [CGPoint] = []
            for j in 0...5 { pts.append(Self.quad(s0, c1, neck, Double(j) / 5)) }
            for j in 1...6 { pts.append(Self.quad(neck, c2, end, Double(j) / 6)) }
            dust.append(Dust(start: start.addingTimeInterval(.random(in: 0...0.3)), duration: .random(in: 1.45...1.85),
                             points: pts, color: colors.randomElement()!, size: .random(in: 2...4.6)))
        }
    }

    private static func quad(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
        let u = 1 - t
        let w0 = u * u, w1 = 2 * u * t, w2 = t * t
        let x: Double = w0 * Double(a.x) + w1 * Double(c.x) + w2 * Double(b.x)
        let y: Double = w0 * Double(a.y) + w1 * Double(c.y) + w2 * Double(b.y)
        return CGPoint(x: x, y: y)
    }

    // MARK: Shapes

    /// A smooth, slightly irregular pebble outline of radius 1 centred on 0,0 (same recipe as the website).
    static func stonePath(rng: inout SeededRandom, amount: Double = 0.13, points n: Int = 9) -> Path {
        let rot = rng.next() * 2 * .pi, squash = 0.86 + rng.next() * 0.12
        let pts: [CGPoint] = (0..<n).map { i in
            let a = rot + Double(i) / Double(n) * 2 * .pi, rr = 1 - amount / 2 + rng.next() * amount
            return CGPoint(x: cos(a) * rr, y: sin(a) * rr * squash)
        }
        func mid(_ p: CGPoint, _ q: CGPoint) -> CGPoint { CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2) }
        var path = Path()
        path.move(to: mid(pts[n - 1], pts[0]))
        for i in 0..<n { path.addQuadCurve(to: mid(pts[i], pts[(i + 1) % n]), control: pts[i]) }
        path.closeSubpath()
        return path
    }

    static func scaled(_ unit: Path, _ r: Double) -> Path {
        unit.applying(CGAffineTransform(scaleX: r, y: r))
    }

    // MARK: Screenshots

    #if DEBUG
    private var biggestSafe: Int? {
        stones.indices.filter { stones[$0].pebble.isSafe && isPresent($0) }
            .max { stones[$0].pebble.bytes < stones[$1].pebble.bytes }
    }

    func previewHover() { hoverID = biggestSafe.map { stones[$0].id } }

    /// Screenshots: hovering the biggest stone of one kind (a folder, an app's data).
    func previewHover(_ kind: JarInfo.Kind) {
        hoverID = stones.filter { infoKind(of: $0.pebble) == kind }.max { $0.pebble.bytes < $1.pebble.bytes }?.id
    }

    /// Screenshots: a click on that stone.
    func previewInfo(_ kind: JarInfo.Kind, whole: Bool = false) -> JarInfo? {
        guard let i = stones.indices.filter({ infoKind(of: stones[$0].pebble) == kind })
            .max(by: { stones[$0].pebble.bytes < stones[$1].pebble.bytes }) else { return nil }
        return whole ? describe(kind, at: nil) : describe(i)
    }

    /// Screenshots: hovering the biggest of the "private" stones (one of several with the same name).
    func previewHoverPrivate() {
        hoverID = stones.filter(\.pebble.isPrivate).max { $0.pebble.bytes < $1.pebble.bytes }?.id
    }

    func previewDrag() {
        guard let i = biggestSafe else { return }
        held = Held(index: i, center: CGPoint(x: layout.trashFrame.midX - 34, y: layout.trashFrame.minY - 8), grab: .zero)
    }

    /// Filmstrips: run on the pretend clock from here on.
    func filmStart() {
        filming = true
        isVisible = true
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        simulatedNow = start
        lastTick = start
        lastActivity = start
    }

    /// Filmstrips: pour this report into an empty jar, as on the first scan.
    func filmPour(report: ScanReport, disk: DiskInfo?) {
        filmStart()
        stones = []
        world = JarWorld(bodies: [])
        revealed = []
        loadedReport = nil
        load(report: report, disk: disk, animated: true)
    }

    /// Filmstrips: move the pretend clock forward, stepping exactly as the display link would (60 fps).
    func filmAdvance(by seconds: Double) {
        guard var t = simulatedNow else { return }
        let end = t.addingTimeInterval(seconds)
        while t < end {
            t = t.addingTimeInterval(1.0 / 60)
            simulatedNow = t
            _ = tick(t)
        }
    }

    func previewDust() {
        let start = Date().addingTimeInterval(-0.25)
        let safe = stones.indices.filter { stones[$0].pebble.isSafe && isPresent($0) }
            .sorted { stones[$0].pebble.bytes > stones[$1].pebble.bytes }.prefix(3)
        for i in safe {
            spawnDust(from: i, share: 1, start: start)
            dissolved.insert(stones[i].id)
            world.remove(i)
        }
        world.runUntilSettled()
        lidOpen = true
    }
    #endif
}
