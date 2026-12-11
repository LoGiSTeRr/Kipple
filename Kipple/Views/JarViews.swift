import SwiftUI
import AppKit
import KippleCore

// MARK: - The Storage section: header + the jar stage

struct StorageJarSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 6) {
                    title.font(.serif(34))
                        .foregroundStyle(Paper.ink)
                        .contentTransition(.opacity)
                    HStack(spacing: 7) {
                        Circle().fill(model.phase == .scanning ? Paper.amber : Paper.accent).frame(width: 6, height: 6)
                        Text(status).foregroundStyle(Paper.muted).contentTransition(.numericText())
                    }
                    .font(.callout)
                }
                Spacer(minLength: 12)
                if model.phase == .scanning {
                    ProgressView(value: model.progress.fraction).frame(width: 180)
                } else if model.safeCleanBytes > 0 {
                    Button { model.cleanAllSafe() } label: {
                        Label("Free up \(model.safeCleanBytes.byteString)", systemImage: model.isPro ? "sparkles" : "lock.fill")
                            .foregroundStyle(Paper.background)
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Paper.ink)
                    .controlSize(.large)
                    .help("Moves everything that's safe to clean to the Trash, after you confirm")
                }
            }
            GeometryReader { geo in
                JarStage()
                    .frame(width: Stage.size.width, height: Stage.size.height, alignment: .topLeading)
                    .scaleEffect(geo.size.width / Stage.size.width, anchor: .topLeading)
            }
            .aspectRatio(Stage.size.width / Stage.size.height, contentMode: .fit)
            .frame(maxWidth: Stage.size.width)
            .frame(maxWidth: .infinity)
        }
    }

    private var title: Text {
        guard let disk = model.disk else { return Text("Your Mac") }
        if model.phase == .scanning && model.report == nil {
            return Text("Looking inside ") + Text("your Mac").foregroundStyle(Paper.accent)
        }
        if model.jar.cleanedBytes > 0 {
            return Text("Room to ") + Text("breathe").foregroundStyle(Paper.accent) + Text(" again")
        }
        let usedShare = Double(disk.usedBytes) / Double(max(1, disk.totalBytes))
        if disk.isCriticallyLow || usedShare > 0.9 {
            return Text("Your Mac is ") + Text("almost full").foregroundStyle(Paper.accent)
        }
        return Text("What's on ") + Text("your Mac").foregroundStyle(Paper.accent)
    }

    private var status: String {
        if model.phase == .scanning {
            return "\(model.progress.filesVisited.formatted()) files looked at · \(model.progress.bytesMeasured.byteString)"
        }
        guard let disk = model.disk else { return "" }
        if model.safeCleanBytes > 0 {
            return "\(disk.availableBytes.byteString) free · found \(model.safeCleanBytes.byteString) that's safe to clean"
        }
        return "\(disk.availableBytes.byteString) free of \(disk.totalBytes.byteString)"
    }
}

/// Everything on the stage, in design units (Stage.size). Scaled as a whole to fit the window.
struct JarStage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let jar = model.jar
        ZStack(alignment: .topLeading) {
            JarSidePanel()
                .frame(width: 216, alignment: .topLeading)
                .offset(x: 0, y: 62)
            Shelf()
                .frame(width: 660, height: 34)
                .offset(x: 250, y: Stage.shelfY - 10)
            JarCanvas()
                .frame(width: JarGeometry.width, height: JarGeometry.height)
                .offset(x: Stage.jarOrigin.x, y: Stage.jarOrigin.y)
            if !jar.isEmpty {
                LevelLabel()
                    .offset(x: Stage.jarOrigin.x + 360, y: Stage.jarOrigin.y + jar.pileTop - 12)
                    .animation(.spring(duration: 0.9), value: jar.pileTop)
            }
            TrashLabels()
                .frame(width: 160, height: 120, alignment: .bottom)
                .offset(x: Stage.trashFrame.midX - 80, y: Stage.trashFrame.minY - 112)
            TrashBin(fill: min(1, Double(jar.trashBytes) / 64_000_000_000), open: jar.lidOpen || jar.held != nil)
                .frame(width: Stage.trashFrame.width, height: Stage.trashFrame.height)
                .offset(x: Stage.trashFrame.minX, y: Stage.trashFrame.minY)
                .animation(.spring(duration: 0.6), value: jar.trashBytes)
            OverlayCanvas()
                .frame(width: Stage.size.width, height: Stage.size.height)
                .allowsHitTesting(false)
            if let i = hoverIndex {
                PebbleTip(stone: jar.stones[i], revealed: jar.isRevealed(i))
                    .offset(tipOffset(for: i))
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .frame(width: Stage.size.width, height: Stage.size.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .onContinuousHover(coordinateSpace: .local) { phase in
            guard jar.held == nil else { return }
            let id: String? = switch phase {
            case .active(let p): jar.stoneIndex(at: p).map { jar.stones[$0].id }
            case .ended: nil
            }
            if jar.hoverID != id { jar.hoverID = id }
        }
        .gesture(
            DragGesture(minimumDistance: 4, coordinateSpace: .local)
                .onChanged { value in
                    if jar.held == nil {
                        if let i = jar.stoneIndex(at: value.startLocation) {
                            jar.hoverID = nil
                            jar.pickUp(i, at: value.location)
                        }
                    } else {
                        jar.moveHeld(to: value.location)
                    }
                }
                .onEnded { _ in
                    guard let dropped = jar.release(), dropped.overTrash else { return }
                    model.droppedInTrash(dropped.pebble)
                }
        )
        .simultaneousGesture(
            SpatialTapGesture(coordinateSpace: .local).onEnded { value in
                guard let i = jar.stoneIndex(at: value.location), jar.isRevealed(i),
                      let id = jar.stones[i].pebble.culpritID else { return }
                model.sheet = .detail(id)
            }
        )
        .animation(.easeOut(duration: 0.15), value: jar.hoverID)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Your Mac as a jar of pebbles. Each pebble is something on the disk; bigger pebbles use more space.")
    }

    private var hoverIndex: Int? {
        let jar = model.jar
        guard jar.held == nil, let id = jar.hoverID else { return nil }
        return jar.stones.firstIndex { $0.id == id }
    }

    private func tipOffset(for i: Int) -> CGSize {
        let b = model.jar.world.bodies[i]
        let p = Stage.stagePoint(jarX: b.x, jarY: b.y)
        let r = CGFloat(b.radius)
        let x = min(Stage.size.width - 280, max(0, p.x - 130))
        let above = p.y - r - 140
        return CGSize(width: x, height: above >= 0 ? above : p.y + r + 10)
    }
}

// MARK: - The jar itself

@MainActor
enum JarShape {
    static let outer: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 96, y: 40)); p.addLine(to: CGPoint(x: 96, y: 58))
        p.addCurve(to: CGPoint(x: 26, y: 112), control1: CGPoint(x: 96, y: 74), control2: CGPoint(x: 26, y: 78))
        p.addLine(to: CGPoint(x: 26, y: 448))
        p.addQuadCurve(to: CGPoint(x: 60, y: 482), control: CGPoint(x: 26, y: 482))
        p.addLine(to: CGPoint(x: 320, y: 482))
        p.addQuadCurve(to: CGPoint(x: 354, y: 448), control: CGPoint(x: 354, y: 482))
        p.addLine(to: CGPoint(x: 354, y: 112))
        p.addCurve(to: CGPoint(x: 284, y: 58), control1: CGPoint(x: 354, y: 78), control2: CGPoint(x: 284, y: 74))
        p.addLine(to: CGPoint(x: 284, y: 40)); p.closeSubpath()
        return p
    }()
    static let inner: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 102, y: 44)); p.addLine(to: CGPoint(x: 102, y: 60))
        p.addCurve(to: CGPoint(x: 32, y: 114), control1: CGPoint(x: 102, y: 80), control2: CGPoint(x: 32, y: 82))
        p.addLine(to: CGPoint(x: 32, y: 446))
        p.addQuadCurve(to: CGPoint(x: 62, y: 476), control: CGPoint(x: 32, y: 476))
        p.addLine(to: CGPoint(x: 318, y: 476))
        p.addQuadCurve(to: CGPoint(x: 348, y: 446), control: CGPoint(x: 348, y: 476))
        p.addLine(to: CGPoint(x: 348, y: 114))
        p.addCurve(to: CGPoint(x: 278, y: 60), control1: CGPoint(x: 348, y: 82), control2: CGPoint(x: 278, y: 80))
        p.addLine(to: CGPoint(x: 278, y: 44)); p.closeSubpath()
        return p
    }()
}

struct JarCanvas: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let jar = model.jar
        // Touch everything the painter reads, so any change redraws the jar.
        let _ = (jar.world.bodies, jar.stones.count, jar.revealed, jar.hoverID, jar.focus, jar.held?.index,
                 jar.lidOpen, jar.trashBytes, jar.cleanedBytes, model.disk)
        TimelineView(.animation(paused: !(jar.isScanningBand || jar.bandY != nil) || Motion.isStatic)) { timeline in
            Canvas { ctx, _ in
                JarPainter(model: model, dark: scheme == .dark, date: timeline.date).paintJar(&ctx)
            }
        }
    }
}

/// Draws the glass, the stones and the cork. Same recipe as the landing page's jar.
@MainActor
struct JarPainter {
    let model: AppModel
    let dark: Bool
    let date: Date
    var jar: JarModel { model.jar }

    func paintJar(_ ctx: inout GraphicsContext) {
        // Ground shadow and a little light through the glass.
        ctx.fill(Path(ellipseIn: CGRect(x: 32, y: 476, width: 352, height: 22)), with: .color(.black.opacity(dark ? 0.35 : 0.12)))
        ctx.fill(Path(ellipseIn: CGRect(x: 160, y: 482, width: 140, height: 9)), with: .color(.white.opacity(dark ? 0.06 : 0.45)))
        // Back of the glass.
        ctx.fill(JarShape.outer, with: .color(.white.opacity(dark ? 0.05 : 0.34)))
        ctx.stroke(JarShape.inner, with: .color(.white.opacity(dark ? 0.08 : 0.5)), lineWidth: 1)

        ctx.drawLayer { inside in
            inside.clip(to: JarShape.inner)
            let focusOn = jar.focus != nil || jar.hoverID != nil
            let hotKind = jar.hoverID.flatMap { id in jar.stones.first { $0.id == id } }.map(sameKindKey)
            for i in jar.stones.indices {
                let b = jar.world.bodies[i]
                guard b.alive, jar.held?.index != i else { continue }
                let stone = jar.stones[i]
                let hot = hotKind != nil && sameKindKey(stone) == hotKind
                let dim = focusOn && !(hot || (jar.focus != nil && jar.matchesFocus(stone)))
                paintStone(&inside, stone: stone, at: CGPoint(x: b.x, y: b.y), revealed: jar.isRevealed(i), dim: dim, hot: hot)
            }
            // Scan band: while scanning it sweeps up and down; after the pour it rises once.
            if let y = bandY {
                inside.fill(Path(CGRect(x: 20, y: y - 44, width: 340, height: 88)),
                            with: .linearGradient(Gradient(colors: [.clear, Paper.accent.opacity(0.22), .clear]),
                                                  startPoint: CGPoint(x: 0, y: y - 44), endPoint: CGPoint(x: 0, y: y + 44)))
                inside.fill(Path(CGRect(x: 20, y: y - 0.8, width: 340, height: 1.6)), with: .color(Color(nsColor: Paper.hex(0x8FDCCD))))
            }
            // Room again, written on the glass.
            if jar.cleanedBytes > 0 && !jar.isEmpty {
                let room = (model.disk?.availableBytes ?? 0) + jar.trashBytes
                let caption = jar.trashBytes > 0 ? "OF ROOM ONCE THE TRASH IS EMPTIED" : "OF ROOM"
                let y = max(130, jar.pileTop - 36)
                inside.draw(Text(room.byteString).font(.serif(30)).foregroundStyle(Paper.accent), at: CGPoint(x: 190, y: y), anchor: .bottom)
                inside.draw(Text(caption).font(.system(size: 9.5, weight: .semibold)).kerning(1.2).foregroundStyle(Paper.accent.opacity(0.8)),
                            at: CGPoint(x: 190, y: y + 6), anchor: .top)
            }
        }

        // Front of the glass: a soft sheen, edges, highlights.
        ctx.fill(JarShape.outer, with: .linearGradient(
            Gradient(stops: [
                .init(color: .white.opacity(dark ? 0.16 : 0.62), location: 0), .init(color: .white.opacity(dark ? 0.05 : 0.2), location: 0.1),
                .init(color: .white.opacity(0.03), location: 0.45), .init(color: .white.opacity(dark ? 0.03 : 0.1), location: 0.82),
                .init(color: .black.opacity(dark ? 0.25 : 0.12), location: 1),
            ]), startPoint: CGPoint(x: 26, y: 0), endPoint: CGPoint(x: 354, y: 0)))
        ctx.stroke(JarShape.outer, with: .color(Paper.ink.opacity(dark ? 0.35 : 0.3)), lineWidth: 2)
        var sheen = Path(); sheen.move(to: CGPoint(x: 44, y: 134)); sheen.addQuadCurve(to: CGPoint(x: 45, y: 440), control: CGPoint(x: 39, y: 300))
        ctx.stroke(sheen, with: .color(.white.opacity(dark ? 0.18 : 0.42)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
        var shoulder = Path(); shoulder.move(to: CGPoint(x: 112, y: 66)); shoulder.addCurve(to: CGPoint(x: 39, y: 112), control1: CGPoint(x: 76, y: 74), control2: CGPoint(x: 46, y: 88))
        ctx.stroke(shoulder, with: .color(.white.opacity(dark ? 0.2 : 0.5)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        var base = Path(); base.move(to: CGPoint(x: 44, y: 470)); base.addQuadCurve(to: CGPoint(x: 336, y: 470), control: CGPoint(x: 190, y: 492))
        ctx.stroke(base, with: .color(.white.opacity(dark ? 0.15 : 0.55)), lineWidth: 3)

        // The level line.
        if !jar.isEmpty {
            let y = jar.pileTop - 3
            var line = Path(); line.move(to: CGPoint(x: 34, y: y)); line.addLine(to: CGPoint(x: 346, y: y))
            let low = (model.disk?.isCriticallyLow ?? false)
            ctx.stroke(line, with: .color((low ? Paper.red : Paper.accent).opacity(0.55)), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        }

        // Neck rim, cork (lifted while something is leaving), and the kraft tag.
        ctx.fill(Path(roundedRect: CGRect(x: 91, y: 40, width: 198, height: 13), cornerRadius: 6.5), with: .color(.white.opacity(dark ? 0.12 : 0.4)))
        ctx.stroke(Path(roundedRect: CGRect(x: 91, y: 40, width: 198, height: 13), cornerRadius: 6.5), with: .color(Paper.ink.opacity(0.25)), lineWidth: 1.5)
        var cork = ctx
        if jar.lidOpen || jar.isScanningBand {
            cork.translateBy(x: 12, y: -16)
            cork.rotate(by: .degrees(-6))
        }
        let corkRect = CGRect(x: 86, y: 10, width: 208, height: 36)
        cork.fill(Path(roundedRect: corkRect, cornerRadius: 10), with: .linearGradient(
            Gradient(colors: [Color(nsColor: Paper.hex(0xDCBB8C)), Color(nsColor: Paper.hex(0xC49A68)), Color(nsColor: Paper.hex(0x9C754A))]),
            startPoint: CGPoint(x: 0, y: 10), endPoint: CGPoint(x: 0, y: 46)))
        cork.fill(Path(roundedRect: CGRect(x: 90, y: 12, width: 200, height: 6), cornerRadius: 3), with: .color(.white.opacity(0.28)))

        var twine = Path(); twine.move(to: CGPoint(x: 98, y: 64)); twine.addCurve(to: CGPoint(x: 8, y: 146), control1: CGPoint(x: 62, y: 72), control2: CGPoint(x: 30, y: 96))
        ctx.stroke(twine, with: .color(Color(nsColor: Paper.hex(0xA8875A))), lineWidth: 1.6)
        var tag = ctx
        tag.translateBy(x: 7, y: 150); tag.rotate(by: .degrees(6)); tag.translateBy(x: -7, y: -150)
        let tagRect = CGRect(x: -40, y: 140, width: 94, height: 56)
        tag.fill(Path(roundedRect: tagRect, cornerRadius: 7), with: .color(Paper.kraft))
        tag.stroke(Path(roundedRect: tagRect.insetBy(dx: 5, dy: 5), cornerRadius: 5), with: .color(Color(nsColor: Paper.hex(0xA88457)).opacity(0.7)),
                   style: StrokeStyle(lineWidth: 0.8, dash: [2.5, 2]))
        tag.fill(Path(ellipseIn: CGRect(x: 3.8, y: 146.8, width: 6.4, height: 6.4)), with: .color(Color(nsColor: Paper.hex(0xF3EDE2))))
        tag.draw(Text("Macintosh HD").font(.serif(12.5)).foregroundStyle(Color(nsColor: Paper.hex(0x4A3A26))), at: CGPoint(x: 7, y: 172), anchor: .center)
        tag.draw(Text(model.disk?.totalBytes.byteString ?? "").font(.system(size: 10)).foregroundStyle(Color(nsColor: Paper.hex(0x7A6446))),
                 at: CGPoint(x: 7, y: 186), anchor: .center)
    }

    private var bandY: Double? {
        if jar.isScanningBand {
            let t = Motion.isStatic ? 0.3 : date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.2) / 3.2
            let ping = t < 0.5 ? t * 2 : (1 - t) * 2
            return JarGeometry.floor - (JarGeometry.floor - JarGeometry.shoulder) * ping
        }
        return jar.bandY
    }

    private func sameKindKey(_ stone: JarModel.Stone) -> String {
        switch stone.pebble.kind {
        case .found(let id): id
        case .context(let id): "ctx-\(id)"
        case .system: "system"
        }
    }

    private func icon(for pebble: Pebble) -> NSImage? {
        guard let id = pebble.bundleID else { return nil }
        return model.identity.identity(for: id)?.icon
    }

    func look(for pebble: Pebble) -> StoneColors.Look {
        let tint = icon(for: pebble).flatMap { IconTint.tint(for: $0, key: pebble.bundleID ?? "") }
        return StoneColors.look(for: pebble, iconTint: tint)
    }

    /// One pebble: contact shadow, stone, sheen, then its sticker and short name.
    func paintStone(_ ctx: inout GraphicsContext, stone: JarModel.Stone, at center: CGPoint, revealed: Bool,
                    dim: Bool, hot: Bool, lifted: Bool = false) {
        var g = ctx
        g.translateBy(x: center.x, y: center.y)
        if lifted || hot { g.scaleBy(x: 1.07, y: 1.07) }
        if dim { g.opacity = 0.32 }
        let r = stone.radius
        let l = revealed ? look(for: stone.pebble) : StoneColors.unknown
        g.fill(Path(ellipseIn: CGRect(x: -r * 1.02, y: r * 0.5 - r * 0.56, width: r * 2.04, height: r * 1.12)),
               with: .radialGradient(Gradient(colors: [.black.opacity(0.26), .clear]), center: CGPoint(x: 0, y: r * 0.5),
                                     startRadius: 0, endRadius: r * 1.02))
        var body = g
        if hot || lifted { body.addFilter(.shadow(color: Color(nsColor: l.base).opacity(0.95), radius: 9)) }
        body.fill(stone.outline, with: .radialGradient(
            Gradient(stops: [.init(color: Color(nsColor: l.light), location: 0), .init(color: Color(nsColor: l.base), location: 0.5),
                             .init(color: Color(nsColor: l.dark), location: 1)]),
            center: CGPoint(x: -r * 0.32, y: -r * 0.38), startRadius: 0, endRadius: r * 1.55))
        g.fill(stone.outline, with: .linearGradient(Gradient(stops: [.init(color: .clear, location: 0.42), .init(color: .black.opacity(0.2), location: 1)]),
                                                    startPoint: CGPoint(x: 0, y: -r), endPoint: CGPoint(x: 0, y: r)))
        g.fill(Path(ellipseIn: CGRect(x: -r * 0.68, y: -r * 0.56, width: r * 0.72, height: r * 0.36)), with: .color(.white.opacity(0.26)))

        guard revealed else {
            if r > 11 {
                g.draw(Text("?").font(.serif(r * 0.7)).foregroundStyle(.white.opacity(0.92)), at: CGPoint(x: 0, y: r * 0.02), anchor: .center)
            }
            return
        }
        let name = stone.pebble.shortName
        let fs = max(8.5, min(12.5, r * 0.25))
        let showName = r >= 20 && Double(name.count) * fs * 0.6 <= r * 1.78
        let side = showName ? max(14, min(30, r * 0.62)) : max(12, min(26, r * 1.0))
        let ty = showName ? -r * 0.18 : 0
        let tile = CGRect(x: -side / 2, y: ty - side / 2, width: side, height: side)
        g.fill(Path(roundedRect: tile.offsetBy(dx: 0, dy: 1.2), cornerRadius: side * 0.27), with: .color(.black.opacity(0.16)))
        g.fill(Path(roundedRect: tile, cornerRadius: side * 0.27), with: .color(.white.opacity(0.95)))
        if let appIcon = icon(for: stone.pebble) {
            g.draw(Image(nsImage: appIcon), in: tile.insetBy(dx: side * 0.08, dy: side * 0.08))
        } else {
            var symbol = g.resolve(Image(systemName: safeSymbol(stone.pebble.symbol)))
            symbol.shading = .color(Color(nsColor: l.dark))
            let size = symbol.size, box = side * 0.6
            let k = min(box / max(1, size.width), box / max(1, size.height))
            var s = g
            s.translateBy(x: 0, y: ty)
            s.scaleBy(x: k, y: k)
            s.draw(symbol, at: .zero, anchor: .center)
        }
        if showName {
            var t = g
            t.addFilter(.shadow(color: Color(nsColor: l.dark).opacity(0.9), radius: 1.4))
            t.draw(Text(name).font(.system(size: fs, weight: .bold)).foregroundStyle(.white), at: CGPoint(x: 0, y: ty + side / 2 + fs * 0.85), anchor: .center)
        }
        switch stone.pebble.risk {
        case .safe?:
            let c = CGPoint(x: r * 0.7, y: -r * 0.62)
            g.fill(Path(ellipseIn: CGRect(x: c.x - 6.5, y: c.y - 6.5, width: 13, height: 13)), with: .color(Paper.accent))
            g.stroke(Path(ellipseIn: CGRect(x: c.x - 6.5, y: c.y - 6.5, width: 13, height: 13)), with: .color(.white), lineWidth: 1.5)
            var tick = Path(); tick.move(to: CGPoint(x: c.x - 2.6, y: c.y + 0.2)); tick.addLine(to: CGPoint(x: c.x - 0.7, y: c.y + 2.1)); tick.addLine(to: CGPoint(x: c.x + 2.8, y: c.y - 1.8))
            g.stroke(tick, with: .color(.white), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        case .review?:
            g.stroke(Path(ellipseIn: CGRect(x: -r - 3, y: -r - 3, width: 2 * r + 6, height: 2 * r + 6)), with: .color(Paper.amber),
                     style: StrokeStyle(lineWidth: 1.6, dash: [3, 3.5]))
        default:
            break
        }
    }
}

/// Dust on its way to the Trash, and a pebble being dragged, drawn above everything on the stage.
struct OverlayCanvas: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let jar = model.jar
        let _ = (jar.dust.count, jar.held?.point)
        TimelineView(.animation(paused: !jar.hasDust)) { timeline in
            Canvas { ctx, _ in
                for speck in jar.dust {
                    guard let p = speck.position(at: timeline.date) else { continue }
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - speck.size / 2, y: p.y - speck.size / 2, width: speck.size, height: speck.size)),
                             with: .color(speck.color))
                }
                if let held = jar.held {
                    let painter = JarPainter(model: model, dark: scheme == .dark, date: timeline.date)
                    painter.paintStone(&ctx, stone: jar.stones[held.index], at: held.point, revealed: true, dim: false, hot: false, lifted: true)
                }
            }
        }
    }
}

// MARK: - Around the jar

struct LevelLabel: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let low = model.disk?.isCriticallyLow ?? false
        HStack(spacing: 6) {
            Rectangle().fill(.clear).frame(width: 14, height: 1).overlay(
                Rectangle().stroke(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
            Text("\((model.disk?.availableBytes ?? 0).byteString) free")
        }
        .font(.system(size: 12.5, weight: .semibold))
        .foregroundStyle(low ? Paper.red : Paper.accent)
        .opacity(model.jar.cleanedBytes > 0 ? 0 : 1)
    }
}

struct JarSidePanel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let disk = model.disk
        VStack(alignment: .leading, spacing: 0) {
            Text((disk?.availableBytes ?? 0).byteString)
                .font(.serif(54))
                .foregroundStyle((disk?.isCriticallyLow ?? false) ? Paper.red : Paper.accent)
                .contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.6)
            Text("free of \((disk?.totalBytes ?? 0).byteString)")
                .font(.callout).foregroundStyle(Paper.muted)
                .padding(.bottom, 22)
            if model.report != nil {
                ForEach(rows, id: \.title) { row in
                    LegendRow(row: row)
                }
            }
        }
    }

    struct Row {
        var title: String
        var bytes: Int64
        var color: Color
        var focus: JarModel.Focus
        var style: LegendRow.Style
    }

    private var rows: [Row] {
        guard let report = model.report else { return [] }
        let found = report.found.filter(\.sizeIsKnown)
        func sum(_ risk: RiskLevel) -> Int64 { found.filter { $0.culprit.risk == risk }.reduce(0) { $0 + $1.totalBytes } }
        let apps = report.context.first { $0.id == "apps" }?.bytes ?? 0
        let files = report.context.filter { $0.id != "apps" }.reduce(0) { $0 + $1.bytes }
        return [
            Row(title: "Safe to clean", bytes: sum(.safe), color: Paper.accent, focus: .safe, style: .safe),
            Row(title: "Yours to decide", bytes: sum(.review), color: Paper.amber, focus: .review, style: .review),
            Row(title: "Apple's own tools", bytes: sum(.guideOnly), color: Color(nsColor: Paper.hex(0xE8A387)), focus: .guide, style: .dot),
            Row(title: "Apps", bytes: apps, color: Color(nsColor: Paper.hex(0x9AABC6)), focus: .apps, style: .dot),
            Row(title: "Your files", bytes: files, color: Color(nsColor: Paper.hex(0xDCC08C)), focus: .files, style: .dot),
            Row(title: "macOS & other", bytes: report.unexplainedBytes, color: Color(nsColor: Paper.hex(0xC9C3B8)), focus: .system, style: .dot),
        ].filter { $0.bytes > 0 }
    }
}

struct LegendRow: View {
    enum Style { case safe, review, dot }
    let row: JarSidePanel.Row
    @Environment(AppModel.self) private var model
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 10) {
            marker
            Text(row.title)
                .fontWeight(row.style == .safe ? .semibold : .regular)
                .foregroundStyle(row.style == .safe ? Paper.accent : Paper.ink)
            Spacer(minLength: 8)
            Text(row.bytes.byteString).monospacedDigit()
                .foregroundStyle(row.style == .safe ? Paper.accent : Paper.muted)
        }
        .font(.system(size: 13))
        .padding(.vertical, 8).padding(.horizontal, 6)
        .background(hovering ? Paper.ink.opacity(0.05) : .clear, in: RoundedRectangle(cornerRadius: 6))
        .overlay(alignment: .top) { Rectangle().fill(Paper.line).frame(height: 1) }
        .contentShape(Rectangle())
        .onHover { on in
            hovering = on
            if on { model.jar.focus = row.focus } else if model.jar.focus == row.focus { model.jar.focus = nil }
        }
    }

    @ViewBuilder private var marker: some View {
        switch row.style {
        case .safe:
            Image(systemName: "checkmark").font(.system(size: 7, weight: .heavy)).foregroundStyle(.white)
                .frame(width: 14, height: 14).background(Paper.accent, in: Circle())
        case .review:
            Circle().strokeBorder(Paper.amber, style: StrokeStyle(lineWidth: 1.6, dash: [2.4, 2])).frame(width: 13, height: 13)
        case .dot:
            Circle().fill(row.color.gradient).frame(width: 12, height: 12)
        }
    }
}

struct Shelf: View {
    var body: some View {
        VStack(spacing: 0) {
            UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 2)
                .fill(Paper.oakTop).frame(height: 9)
            RoundedRectangle(cornerRadius: 3).fill(Paper.oakEdge.gradient).frame(height: 15)
                .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.5)).frame(height: 1) }
        }
        .shadow(color: .black.opacity(0.18), radius: 10, y: 10)
    }
}

struct TrashLabels: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let jar = model.jar
        VStack(spacing: 3) {
            Text("In the Trash").font(.caption).foregroundStyle(Paper.muted)
            Text(jar.trashBytes.byteString).font(.serif(28)).foregroundStyle(Paper.ink)
                .contentTransition(.numericText())
            Text("Nothing is gone until you empty it.").font(.caption2).foregroundStyle(Paper.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .animation(.spring(duration: 0.6), value: jar.trashBytes)
    }
}

struct TrashBin: View {
    var fill: Double
    var open: Bool

    var body: some View {
        Canvas { ctx, _ in
            var body = Path()
            body.move(to: CGPoint(x: 25, y: 46)); body.addLine(to: CGPoint(x: 33, y: 134))
            body.addQuadCurve(to: CGPoint(x: 40, y: 140), control: CGPoint(x: 34, y: 140))
            body.addLine(to: CGPoint(x: 80, y: 140))
            body.addQuadCurve(to: CGPoint(x: 87, y: 134), control: CGPoint(x: 86, y: 140))
            body.addLine(to: CGPoint(x: 95, y: 46)); body.closeSubpath()
            let stroke = Color(nsColor: Paper.hex(0x8B8377))
            ctx.fill(Path(ellipseIn: CGRect(x: 22, y: 141, width: 80, height: 9)), with: .color(.black.opacity(0.16)))
            ctx.fill(body, with: .color(.white.opacity(0.55)))
            if fill > 0.005 {
                let top = 140 - fill * 82
                var sand = Path()
                sand.move(to: CGPoint(x: 18, y: top + 9)); sand.addQuadCurve(to: CGPoint(x: 102, y: top + 9), control: CGPoint(x: 60, y: top - 9))
                sand.addLine(to: CGPoint(x: 102, y: 150)); sand.addLine(to: CGPoint(x: 18, y: 150)); sand.closeSubpath()
                var clipped = ctx
                clipped.clip(to: body)
                clipped.fill(sand, with: .linearGradient(Gradient(colors: [Color(nsColor: Paper.hex(0xE8D8B8)), Color(nsColor: Paper.hex(0xC9B287))]),
                                                         startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: 150)))
            }
            var ribs = Path()
            ribs.move(to: CGPoint(x: 47, y: 60)); ribs.addLine(to: CGPoint(x: 49, y: 126))
            ribs.move(to: CGPoint(x: 60, y: 60)); ribs.addLine(to: CGPoint(x: 60, y: 126))
            ribs.move(to: CGPoint(x: 73, y: 60)); ribs.addLine(to: CGPoint(x: 71, y: 126))
            ctx.stroke(ribs, with: .color(stroke.opacity(0.22)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            ctx.stroke(body, with: .color(stroke), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: 25, y: 41, width: 70, height: 10)), with: .color(.white.opacity(0.55)))
            ctx.stroke(Path(ellipseIn: CGRect(x: 25, y: 41, width: 70, height: 10)), with: .color(stroke), lineWidth: 2.4)
            var lid = ctx
            if open {
                lid.translateBy(x: 18, y: 36); lid.rotate(by: .degrees(-24)); lid.translateBy(x: -18, y: -36)
            }
            var bar = Path(); bar.move(to: CGPoint(x: 18, y: 36)); bar.addLine(to: CGPoint(x: 102, y: 36))
            lid.stroke(bar, with: .color(stroke), style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
            var handle = Path()
            handle.move(to: CGPoint(x: 47, y: 36)); handle.addLine(to: CGPoint(x: 47, y: 28))
            handle.addQuadCurve(to: CGPoint(x: 50, y: 25), control: CGPoint(x: 47, y: 25))
            handle.addLine(to: CGPoint(x: 70, y: 25))
            handle.addQuadCurve(to: CGPoint(x: 73, y: 28), control: CGPoint(x: 73, y: 25))
            handle.addLine(to: CGPoint(x: 73, y: 36))
            lid.stroke(handle, with: .color(stroke), style: StrokeStyle(lineWidth: 3, lineJoin: .round))
        }
        .animation(.spring(duration: 0.45), value: open)
    }
}

/// What a pebble is, shown on hover.
struct PebbleTip: View {
    let stone: JarModel.Stone
    let revealed: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        let p = stone.pebble
        let culprit = p.culpritID.flatMap { model.result(id: $0)?.culprit }
        HStack(alignment: .top, spacing: 11) {
            Group {
                if revealed, let id = p.bundleID, let icon = model.identity.identity(for: id)?.icon {
                    Image(nsImage: icon).resizable().interpolation(.high)
                } else {
                    Image(systemName: revealed ? safeSymbol(p.symbol) : "questionmark")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Paper.ink)
                }
            }
            .frame(width: 38, height: 38)
            .background(.white, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(revealed ? p.title : "Something Kipple hasn't named yet").font(.system(size: 13, weight: .semibold))
                Text(p.bytes.byteString).font(.system(size: 12)).foregroundStyle(.white.opacity(0.75)).monospacedDigit()
                if revealed, let riskChip { riskChip }
                if revealed, let culprit, !culprit.summary.isEmpty {
                    Text(culprit.summary).font(.system(size: 12)).foregroundStyle(.white.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if revealed, let hint {
                    Text(hint).font(.system(size: 11.5)).foregroundStyle(Color(nsColor: Paper.hex(0x9FD8CC)))
                }
            }
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(width: 270, alignment: .leading)
        .background(Color(nsColor: Paper.hex(0x221F1B, 0.95)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 18, y: 12)
    }

    private var riskChip: AnyView? {
        func chip(_ text: String, _ fg: UInt32, _ bg: Color) -> AnyView {
            AnyView(Text(text).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Color(nsColor: Paper.hex(fg)))
                .padding(.horizontal, 8).padding(.vertical, 2).background(bg, in: Capsule()).padding(.top, 3))
        }
        switch stone.pebble.risk {
        case .safe?: return chip("Safe to clean", 0x8FE0D2, Color(nsColor: Paper.hex(0x2FA08F, 0.25)))
        case .review?: return chip("Yours to decide", 0xF2C58C, Color(nsColor: Paper.hex(0xC8802A, 0.25)))
        case .guideOnly?: return chip("Use Apple's tools", 0xD8CFC0, .white.opacity(0.12))
        case nil: return stone.pebble.kind == .system ? chip("macOS", 0xD8CFC0, .white.opacity(0.12)) : chip("Yours", 0xD8CFC0, .white.opacity(0.12))
        }
    }

    private var hint: String? {
        switch stone.pebble.risk {
        case .safe?: "Drag it to the Trash, or click to see what's inside."
        case .review?: "Click to choose what goes. Kipple never guesses."
        case .guideOnly?: "Click to see how to clean it with Apple's tools."
        case nil: nil
        }
    }
}
