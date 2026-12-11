import Foundation

/// The jar's inside, in the jar drawing's own units (380 × 500). Same numbers as the website's jar.
public enum JarGeometry {
    public static let width: Double = 380
    public static let height: Double = 500
    public static let left: Double = 33
    public static let right: Double = 347
    public static let floor: Double = 475
    /// Where the walls start curving in towards the neck. The pile is sized to stay below this.
    public static let shoulder: Double = 116
    public static let neckY: Double = 78
    public static let neckLeft: Double = 103
    public static let neckRight: Double = 277
    public static let middle: Double = 190

    /// The straight-sided part of the jar, where pebbles rest.
    public static var restingArea: Double { (right - left) * (floor - shoulder) }
}

/// One pebble in the physics world: a circle.
public struct JarBody: Sendable, Equatable {
    public var radius: Double
    public var x: Double = JarGeometry.middle
    public var y: Double = -100
    public var previousX: Double = JarGeometry.middle
    public var previousY: Double = -100
    public var alive = false
    /// Where it enters the neck, from -1 (left) to 1 (right).
    public var dropOffset: Double
    /// Sideways speed when dropped, in units per second.
    public var dropSpeed: Double

    public init(radius: Double, dropOffset: Double = 0, dropSpeed: Double = 0) {
        self.radius = radius
        self.dropOffset = dropOffset
        self.dropSpeed = dropSpeed
    }
}

public enum JarEvent: Sendable, Equatable {
    case drop(Int)
    case remove(Int)
}

/// A tiny, deterministic physics world: Verlet circles stepped at a fixed 240 Hz.
/// It is a value type with no closures, so the UI steps it, draws it, and reacts to the events it returns.
/// Ported from the landing page, so pebbles behave exactly like the demo.
public struct JarWorld: Sendable {
    public static let stepsPerSecond: Double = 240
    public private(set) var bodies: [JarBody]
    public private(set) var stepCount = 0
    public private(set) var maxSpeed: Double = 0
    private var calmSteps = 0
    /// Steps in a row where nothing moved visibly. A tightly packed pile can jitter by a fraction of a
    /// pixel forever; after a second of that it counts as settled, so the UI stops stepping.
    private var quietSteps = 0
    private var pending: [(at: Int, event: JarEvent)] = []

    public init(bodies: [JarBody]) {
        self.bodies = bodies
    }

    /// Nothing left to happen and everything has (nearly) stopped: good enough to show results.
    public var isQuiet: Bool { pending.isEmpty && maxSpeed < 0.25 }
    /// Fully at rest: the UI can stop stepping.
    public var isSettled: Bool { pending.isEmpty && (calmSteps > 48 || quietSteps > Int(Self.stepsPerSecond)) }
    public var hasPendingEvents: Bool { !pending.isEmpty }

    /// Schedule something to happen this many steps from now.
    public mutating func schedule(_ event: JarEvent, afterSteps steps: Int) {
        pending.append((stepCount + max(0, steps), event))
    }

    /// Pour every body in through the neck, one after another.
    public mutating func schedulePour(stepsBetweenDrops: Int = 8) {
        for i in bodies.indices { schedule(.drop(i), afterSteps: i * stepsBetweenDrops) }
    }

    public mutating func drop(_ i: Int) {
        guard bodies.indices.contains(i) else { return }
        var b = bodies[i]
        b.x = JarGeometry.middle + b.dropOffset * (84 - b.radius)
        b.y = -b.radius - 8
        b.previousX = b.x - b.dropSpeed / Self.stepsPerSecond
        b.previousY = b.y - 340 / Self.stepsPerSecond
        b.alive = true
        bodies[i] = b
        calmSteps = 0; quietSteps = 0
    }

    /// Place a body at rest (used to restore a saved layout).
    public mutating func place(_ i: Int, x: Double, y: Double) {
        guard bodies.indices.contains(i) else { return }
        bodies[i].x = x; bodies[i].previousX = x
        bodies[i].y = y; bodies[i].previousY = y
        bodies[i].alive = true
        calmSteps = 0; quietSteps = 0
    }

    /// Change a body's size (a pebble that lost some of its items). The solver sorts out any overlap.
    public mutating func resize(_ i: Int, radius: Double) {
        guard bodies.indices.contains(i), radius > 0 else { return }
        bodies[i].radius = radius
        calmSteps = 0; quietSteps = 0
    }

    public mutating func remove(_ i: Int) {
        guard bodies.indices.contains(i) else { return }
        bodies[i].alive = false
        calmSteps = 0; quietSteps = 0
    }

    /// The top of the pile (smallest y), or the floor when the jar is empty.
    public var pileTop: Double {
        bodies.filter(\.alive).map { $0.y - $0.radius }.min() ?? JarGeometry.floor
    }

    /// Advance one fixed step. Returns the scheduled events that fired, after applying them.
    @discardableResult
    public mutating func step() -> [JarEvent] {
        var fired: [JarEvent] = []
        if !pending.isEmpty {
            let due = pending.filter { $0.at <= stepCount }
            if !due.isEmpty {
                pending.removeAll { $0.at <= stepCount }
                for (_, event) in due {
                    switch event {
                    case .drop(let i): drop(i)
                    case .remove(let i): remove(i)
                    }
                    fired.append(event)
                }
            }
        }

        let gravity = 2600 / (Self.stepsPerSecond * Self.stepsPerSecond)
        var fastest: Double = 0
        for i in bodies.indices where bodies[i].alive {
            var vx = (bodies[i].x - bodies[i].previousX) * 0.988
            var vy = (bodies[i].y - bodies[i].previousY) * 0.988
            if vx * vx + vy * vy < 0.0016 { vx = 0; vy = 0 }
            bodies[i].previousX = bodies[i].x
            bodies[i].previousY = bodies[i].y
            bodies[i].x += vx
            bodies[i].y += vy + gravity
            fastest = max(fastest, abs(vx) + abs(vy))
        }

        for _ in 0..<7 {
            for i in bodies.indices where bodies[i].alive {
                for j in (i + 1)..<bodies.count where bodies[j].alive {
                    let dx = bodies[j].x - bodies[i].x, dy = bodies[j].y - bodies[i].y
                    let reach = bodies[i].radius + bodies[j].radius
                    if dx > reach || dx < -reach || dy > reach || dy < -reach { continue }
                    let d2 = dx * dx + dy * dy
                    if d2 >= reach * reach || d2 < 1e-9 { continue }
                    let d = d2.squareRoot(), overlap = (reach - d) / d
                    let ma = bodies[i].radius * bodies[i].radius, mb = bodies[j].radius * bodies[j].radius
                    let wa = mb / (ma + mb), wb = ma / (ma + mb)
                    bodies[i].x -= dx * overlap * wa; bodies[i].y -= dy * overlap * wa
                    bodies[j].x += dx * overlap * wb; bodies[j].y += dy * overlap * wb
                }
            }
            for i in bodies.indices where bodies[i].alive {
                let r = bodies[i].radius
                if bodies[i].y > JarGeometry.floor - r {
                    bodies[i].y = JarGeometry.floor - r
                    bodies[i].previousX = bodies[i].x - (bodies[i].x - bodies[i].previousX) * 0.85
                }
                if bodies[i].y > -12 {
                    // Below the neck the jar is straight-sided: pebbles never rest up in the shoulders.
                    let inNeck = bodies[i].y <= JarGeometry.neckY
                    let lo = inNeck ? JarGeometry.neckLeft : JarGeometry.left
                    let hi = inNeck ? JarGeometry.neckRight : JarGeometry.right
                    if bodies[i].x < lo + r {
                        bodies[i].x = lo + r
                        bodies[i].previousY = bodies[i].y - (bodies[i].y - bodies[i].previousY) * 0.9
                    }
                    if bodies[i].x > hi - r {
                        bodies[i].x = hi - r
                        bodies[i].previousY = bodies[i].y - (bodies[i].y - bodies[i].previousY) * 0.9
                    }
                }
            }
        }
        maxSpeed = fastest
        calmSteps = fastest < 0.06 ? calmSteps + 1 : 0
        quietSteps = fastest < 0.25 ? quietSteps + 1 : 0
        stepCount += 1
        return fired
    }

    /// Run until settled (or a step limit). For tests, previews and reduced motion.
    public mutating func runUntilSettled(maxSteps: Int = 6000) {
        var n = 0
        while !isSettled && n < maxSteps { step(); n += 1 }
    }
}
