import SwiftUI
import KippleCore

/// Where things sit on the Storage stage, in design units (the stage is scaled to fit the window).
enum Stage {
    static let size = CGSize(width: 920, height: 560)
    /// Top-left of the jar drawing (380 × 500) on the stage.
    static let jarOrigin = CGPoint(x: 268, y: 8)
    static let shelfY: CGFloat = 498
    static let trashFrame = CGRect(x: 760, y: 346, width: 120, height: 150)
    static var trashMouth: CGPoint { CGPoint(x: trashFrame.midX, y: trashFrame.minY + 44) }

    static func stagePoint(jarX: Double, jarY: Double) -> CGPoint {
        CGPoint(x: jarOrigin.x + jarX, y: jarOrigin.y + jarY)
    }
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

/// The Storage jar: pebbles for what's on the Mac, real physics, and the clean-up choreography.
/// It never removes anything itself: it only shows what AppModel did, after the user confirmed.
@MainActor
@Observable
final class JarModel {
    struct Stone: Identifiable {
        let pebble: Pebble
        let radius: Double
        let outline: Path
        var id: String { pebble.id }
    }

    enum Focus: Equatable { case safe, review, guide, apps, files, system }

    private(set) var stones: [Stone] = []
    private(set) var world = JarWorld(bodies: [])
    private(set) var revealed: Set<String> = []
    private(set) var dissolved: Set<String> = []
    private(set) var dust: [Dust] = []
    /// Bytes Kipple moved to the Trash since the scan. Not free yet: the Mac frees them when the Trash is emptied.
    private(set) var trashBytes: Int64 = 0
    /// Bytes cleaned since the scan (in the Trash or already gone).
    private(set) var cleanedBytes: Int64 = 0
    private(set) var isScanningBand = false
    private(set) var lidOpen = false
    var hoverID: String?
    var focus: Focus?
    /// A pebble the user is dragging, in stage coordinates.
    var held: (index: Int, point: CGPoint)?

    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var lastTick: Date?
    /// When something last asked the jar to move (pour, drag, clean). Caps how long the loop runs.
    @ObservationIgnored private var lastActivity = Date()
    @ObservationIgnored private var stepDebt: Double = 0
    @ObservationIgnored private var speed: Double = 2.1
    private var revealStart: Date?
    @ObservationIgnored private var loadedReport: Date?

    var isEmpty: Bool { stones.isEmpty }
    var hasDust: Bool { !dust.isEmpty }

    // MARK: Loading

    /// The scan is running: an empty jar with the scan band going up and down.
    func beginScan() {
        stop()
        stones = []; world = JarWorld(bodies: []); revealed = []; dissolved = []; dust = []
        trashBytes = 0; cleanedBytes = 0; loadedReport = nil
        isScanningBand = true
    }

    /// Fill the jar from a finished scan. Animated: pour, then reveal. Static: settled and revealed at once.
    func load(report: ScanReport, disk: DiskInfo?, animated: Bool) {
        guard loadedReport != report.finishedAt else { return }
        loadedReport = report.finishedAt
        isScanningBand = false
        dissolved = []; dust = []; trashBytes = 0; cleanedBytes = 0; held = nil; hoverID = nil
        let pebbles = PebbleBuilder.pebbles(from: report)
        let used = disk.map { Double($0.usedBytes) / Double(max(1, $0.totalBytes)) } ?? 0.8
        let radii = PebbleBuilder.radii(for: pebbles, usedFraction: used)
        let (bodies, order) = PebbleBuilder.bodies(for: pebbles, radii: radii)
        var rng = SeededRandom(seed: 5)
        stones = order.map { i in
            Stone(pebble: pebbles[i], radius: radii[i], outline: Self.stonePath(radius: radii[i], rng: &rng))
        }
        world = JarWorld(bodies: bodies)
        world.schedulePour()
        if animated && !Motion.isStatic {
            revealed = Set(stones.filter { $0.pebble.culpritID == nil }.map(\.id))
            revealStart = nil
            speed = 2.1
            run()
        } else {
            world.runUntilSettled()
            revealed = Set(stones.map(\.id))
        }
    }

    // MARK: The clean-up, after AppModel moved items to the Trash

    /// Items that are now gone. Their pebbles crumble into dust that pours into the Trash.
    /// `inTrash` is the part that was moved to the Trash (the rest was deleted for good, e.g. emptying the Trash).
    func remove(itemIDs: Set<String>, inTrash: Set<String>) {
        guard !itemIDs.isEmpty else { return }
        let targets = stones.indices.filter { i in
            let ids = stones[i].pebble.itemIDs
            return !ids.isEmpty && !dissolved.contains(stones[i].id) && Set(ids).isSubset(of: itemIDs)
        }
        guard !targets.isEmpty else { return }
        if Motion.isStatic {
            for i in targets {
                dissolved.insert(stones[i].id)
                count(stones[i].pebble, inTrash: inTrash)
                world.remove(i)
            }
            world.runUntilSettled()
            return
        }
        lidOpen = true
        let now = Date()
        // Top of the pile first, a beat apart.
        for (n, i) in targets.sorted(by: { world.bodies[$0].y < world.bodies[$1].y }).enumerated() {
            dissolved.insert(stones[i].id)
            count(stones[i].pebble, inTrash: inTrash)
            if held?.index == i { held = nil }
            let b = world.bodies[i]
            let from = Stage.stagePoint(jarX: b.x, jarY: b.y)
            spawnDust(from: from, radius: b.radius, stone: stones[i], start: now.addingTimeInterval(Double(n) * 0.12))
            world.schedule(.remove(i), afterSteps: Int(Double(n) * 0.12 * JarWorld.stepsPerSecond * 1.45) + 1)
        }
        speed = 1.45
        run()
    }

    private func count(_ pebble: Pebble, inTrash: Set<String>) {
        cleanedBytes += pebble.bytes
        if Set(pebble.itemIDs).isSubset(of: inTrash) { trashBytes += pebble.bytes }
    }

    /// The Trash was emptied: what Kipple put there is really free now.
    func trashEmptied() {
        trashBytes = 0
    }

    // MARK: Hit testing and dragging (stage coordinates)

    func stoneIndex(at point: CGPoint) -> Int? {
        let p = CGPoint(x: point.x - Stage.jarOrigin.x, y: point.y - Stage.jarOrigin.y)
        // Last drawn is on top.
        for i in stones.indices.reversed() where world.bodies[i].alive && !dissolved.contains(stones[i].id) {
            let b = world.bodies[i]
            let dx = p.x - b.x, dy = p.y - b.y
            if dx * dx + dy * dy <= b.radius * b.radius { return i }
        }
        return nil
    }

    func pickUp(_ i: Int, at point: CGPoint) {
        guard stones[i].pebble.isMovable, revealed.contains(stones[i].id) else { return }
        held = (i, point)
        lidOpen = true
        world.remove(i)
        run()
    }

    func moveHeld(to point: CGPoint) {
        guard let h = held else { return }
        held = (h.index, point)
    }

    /// Let go: the pebble drops back into the jar through the neck. If it was over the Trash, the
    /// caller asks the user to confirm first; it only crumbles once the items are really gone.
    func release() -> (pebble: Pebble, overTrash: Bool)? {
        guard let h = held else { return nil }
        held = nil
        let over = Stage.trashFrame.insetBy(dx: -24, dy: -40).contains(h.point)
        let r = world.bodies[h.index].radius
        let x = min(JarGeometry.neckRight - r, max(JarGeometry.neckLeft + r, Double(h.point.x - Stage.jarOrigin.x)))
        world.place(h.index, x: x, y: 10)
        lidOpen = false
        run()
        return (stones[h.index].pebble, over)
    }

    // MARK: Derived

    var pileTop: Double { world.pileTop }

    func isRevealed(_ i: Int) -> Bool { revealed.contains(stones[i].id) }

    func matchesFocus(_ stone: Stone) -> Bool {
        guard let focus else { return true }
        switch (focus, stone.pebble.kind) {
        case (.safe, .found): return stone.pebble.risk == .safe
        case (.review, .found): return stone.pebble.risk == .review
        case (.guide, .found): return stone.pebble.risk == .guideOnly
        case (.apps, .context(let id)): return id == "apps"
        case (.files, .context(let id)): return id != "apps"
        case (.system, .system): return true
        default: return false
        }
    }

    // MARK: Loop

    private func run() {
        lastActivity = Date()
        guard loop == nil else { return }
        lastTick = nil
        loop = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if !self.tick(Date()) { break }
                try? await Task.sleep(for: .milliseconds(16))
            }
            // stop() already cleared it, and may have started a new loop since.
            if !Task.isCancelled { self?.loop = nil }
        }
    }

    private func stop() {
        loop?.cancel()
        loop = nil
    }

    /// Advance the world by real time (a slow frame rate never slows the story). Returns false when there's nothing left to animate.
    private func tick(_ now: Date) -> Bool {
        let elapsed = min(1.0, now.timeIntervalSince(lastTick ?? now))
        lastTick = now
        stepDebt += elapsed * JarWorld.stepsPerSecond * speed
        var w = world
        var steps = 0
        while stepDebt >= 1 && steps < 600 {
            w.step()
            stepDebt -= 1
            steps += 1
        }
        world = w
        let idle = now.timeIntervalSince(lastActivity)
        // Reveal once the pour is quiet, or after a few seconds whatever the pile is doing.
        if (world.isQuiet || (idle > 3 && !world.hasPendingEvents)) && revealStart == nil && revealed.count < stones.count {
            revealStart = now
        }
        if let revealStart {
            revealBand(progress: now.timeIntervalSince(revealStart) / 1.6)
        }
        if !dust.isEmpty { dust.removeAll { $0.end < now } }
        if dust.isEmpty && lidOpen && held == nil && !world.hasPendingEvents { lidOpen = false }
        let moving = !world.isSettled && (idle < 8 || world.hasPendingEvents)
        let busy = moving || !dust.isEmpty || held != nil || (revealStart != nil && revealed.count < stones.count)
        return busy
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

    /// Where the scan band is (jar units), while it runs.
    var bandY: Double? {
        guard let revealStart else { return nil }
        let p = Date().timeIntervalSince(revealStart) / 1.6
        return p < 1 ? JarGeometry.floor - (JarGeometry.floor - JarGeometry.shoulder + 30) * p : nil
    }

    private func spawnDust(from: CGPoint, radius: Double, stone: Stone, start: Date) {
        let look = StoneColors.look(for: stone.pebble, iconTint: nil)
        let colors = [Color(nsColor: look.base), Color(nsColor: look.dark)]
        let mouth = Stage.trashMouth
        let count = min(44, Int(12 + radius * 1.15))
        for _ in 0..<count {
            let a = Double.random(in: 0..<(2 * .pi)), rr = sqrt(Double.random(in: 0...1)) * radius * 0.85
            let s0 = CGPoint(x: Double(from.x) + cos(a) * rr, y: Double(from.y) + sin(a) * rr)
            let neck = CGPoint(x: Stage.jarOrigin.x + 190 + .random(in: -44...44), y: Stage.jarOrigin.y + .random(in: 16...36))
            let end = CGPoint(x: mouth.x + .random(in: -22...22), y: mouth.y + .random(in: -2...8))
            let c1 = CGPoint(x: s0.x + (neck.x - s0.x) * 0.3, y: neck.y + 40)
            let c2 = CGPoint(x: (neck.x + end.x) / 2 + .random(in: -24...24), y: min(neck.y, end.y) - .random(in: 10...44))
            var pts: [CGPoint] = []
            for j in 0...5 { pts.append(quad(s0, c1, neck, Double(j) / 5)) }
            for j in 1...6 { pts.append(quad(neck, c2, end, Double(j) / 6)) }
            dust.append(Dust(start: start.addingTimeInterval(.random(in: 0...0.3)), duration: .random(in: 1.45...1.85),
                             points: pts, color: colors.randomElement()!, size: .random(in: 2...4.6)))
        }
    }

    private func quad(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
        let u = 1 - t
        let w0 = u * u, w1 = 2 * u * t, w2 = t * t
        let x: Double = w0 * Double(a.x) + w1 * Double(c.x) + w2 * Double(b.x)
        let y: Double = w0 * Double(a.y) + w1 * Double(c.y) + w2 * Double(b.y)
        return CGPoint(x: x, y: y)
    }

    /// A smooth, slightly irregular pebble outline centred on 0,0 (same recipe as the website).
    static func stonePath(radius r: Double, rng: inout SeededRandom, amount: Double = 0.13, points n: Int = 9) -> Path {
        let rot = rng.next() * 2 * .pi, squash = 0.86 + rng.next() * 0.12
        let pts: [CGPoint] = (0..<n).map { i in
            let a = rot + Double(i) / Double(n) * 2 * .pi, rr = r * (1 - amount / 2 + rng.next() * amount)
            return CGPoint(x: cos(a) * rr, y: sin(a) * rr * squash)
        }
        func mid(_ p: CGPoint, _ q: CGPoint) -> CGPoint { CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2) }
        var path = Path()
        path.move(to: mid(pts[n - 1], pts[0]))
        for i in 0..<n { path.addQuadCurve(to: mid(pts[i], pts[(i + 1) % n]), control: pts[i]) }
        path.closeSubpath()
        return path
    }
}
