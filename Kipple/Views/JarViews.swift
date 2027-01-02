import SwiftUI
import AppKit
import KippleCore

// MARK: - The Storage section: header, the jar stage, and what happened

struct StorageJarSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.contentWidth) private var available

    var body: some View {
        @Bindable var jar = model.jar
        // Until the real width is known, assume none: a wide guess would push the page (and the window's
        // split view) wider than the window, and the measurement would then read that wider page back.
        let width = available ?? 0
        // Narrow windows get the compact stage (summary above, jar and Trash only), so text never gets tiny.
        let layout: StageLayout = width < 760 ? .compact : .wide
        let scale = min(1, max(0.5, width / layout.size.width))
        VStack(alignment: .leading, spacing: 14) {
            JarHeader()
            AINoticeCard()
            if !layout.hasPanel {
                JarSummary(compact: true)
            }
            JarStage()
                .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: layout.size.width * scale, height: layout.size.height * scale, alignment: .topLeading)
                .opacity(available == nil ? 0 : 1)   // hidden for the one frame before the width is known
                .popover(item: $jar.info, attachmentAnchor: .point(jar.info?.anchor ?? .center), arrowEdge: .top) { info in
                    JarInfoView(info: info).environment(model)
                }
                .frame(maxWidth: .infinity)
            if model.asksAboutAI {
                AIScanCard().transition(.opacity)
            }
            JarFooter()
        }
        .animation(.easeOut(duration: 0.2), value: model.asksAboutAI)
        .onChange(of: layout, initial: true) { _, new in jar.layout = new }
    }
}

struct JarHeader: View {
    @Environment(AppModel.self) private var model
    @Environment(\.contentWidth) private var available

    /// Narrow windows: the buttons stack instead of sitting side by side, so the title keeps its room.
    private var stacked: Bool { (available ?? 0) < 760 }

    /// The one big button. In an emergency the red banner above has the one button to press; two would compete. When
    /// that button empties the Trash, cleaning has no other button, so this one stays.
    private var showsCleanUp: Bool {
        model.safeCleanBytes > 0 && !(model.isEmergency && !model.emergencyPlans.isEmpty && !model.trashComesFirst)
    }

    /// Not while AI works as part of the scan: the card under the title says what it's doing, with its own Cancel.
    private var showsAI: Bool {
        AIServices.isOffered && !(model.aiIsRunning && model.aiRunKind == .firstLook)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                title.font(.serif(34))
                    .foregroundStyle(Paper.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.opacity)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 7) {
                    Circle().fill(dotColor).frame(width: 6, height: 6)
                    Text(status).foregroundStyle(Paper.muted).contentTransition(.numericText())
                }
                .font(.callout)
            }
            Spacer(minLength: 12)
            if model.phase == .scanning {
                VStack(alignment: .trailing, spacing: 10) {
                    Group {
                        if model.progress.totalJobs > 0 {
                            ProgressView(value: model.progress.fraction)
                        } else {
                            ProgressView().progressViewStyle(.linear)
                        }
                    }
                    .frame(width: 180)
                    // AI analysis looks first when there's nothing to go on: it says so, with Cancel.
                    if model.aiIsRunning { AIAnalysisControl() }
                }
                .padding(.top, 14)
            } else {
                VStack(alignment: .trailing, spacing: 5) {
                    if stacked {
                        VStack(alignment: .trailing, spacing: 8) {
                            if showsCleanUp { cleanUpButton }
                            if showsAI { AIAnalysisControl() }
                        }
                        if showsAI { AICaption() }
                    } else {
                        HStack(alignment: .top, spacing: 10) {
                            // The caption belongs to AI analysis: it sits under that button, not under Clean up.
                            if showsAI {
                                VStack(spacing: 5) {
                                    AIAnalysisControl()
                                    AICaption()
                                }
                            }
                            if showsCleanUp { cleanUpButton }
                        }
                    }
                    let more = model.safeOneByOne.filter { $0.totalBytes >= 100_000_000 }
                    if showsCleanUp, let first = more.first {
                        // Name it: "+ 2.8 GB: Wallpaper videos asks for your password. Click it in the list."
                        let total = more.reduce(Int64(0)) { $0 + $1.totalBytes }
                        let what = more.count == 1
                            ? "\(first.culprit.name) \(first.culprit.needsAdmin ? "asks for your password" : "has a step of its own"): click it in the list."
                            : "\(first.culprit.name) and \(more.count - 1) more each take their own click in the list."
                        Text("+ \(total.byteString) more is safe. \(what)")
                            .font(.caption).foregroundStyle(Paper.muted)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 300, alignment: .trailing)
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private var cleanUpButton: some View {
        Button { model.cleanAllSafe() } label: {
            Label("Clean up \(model.safeCleanBytes.byteString)", systemImage: model.isPro ? "sparkles" : "lock.fill")
        }
        .buttonStyle(InkButtonStyle())
        .disabled(!model.canClean)
        .help(model.isPro ? "Moves everything that's safe to clean to the Trash, after you confirm the list"
              : "Cleaning is part of Kipple Pro ($27 once). Free shows everything, and each item's steps to do it yourself.")
    }

    private var room: Int64 { (model.disk?.availableBytes ?? 0) + model.jar.trashBytes }

    /// Red "almost full" only when it really is: very little left in absolute terms. 38 GB free on a big disk is
    /// "getting full" in amber; red on every 90%-used Mac is how scare-cleaners talk, and Kipple doesn't.
    private var isTight: Bool { model.disk?.isTight ?? false }
    private var isGettingFull: Bool { model.disk?.isGettingFull ?? false }

    private var dotColor: Color {
        if model.phase == .scanning { return Paper.amber }
        if model.jar.cleanedBytes > 0 { return Paper.accent }
        return isTight ? Paper.red : isGettingFull ? Paper.amber : Paper.accent
    }

    private var title: Text {
        if model.phase == .scanning {
            return model.report == nil
                ? Text("Looking inside ") + Text("your Mac").foregroundStyle(Paper.accent)
                : Text("Looking ") + Text("again").foregroundStyle(Paper.accent)
        }
        guard let disk = model.disk else { return Text("Your Mac") }
        if model.jar.cleanedBytes > 0 {
            // Only a clean that mattered earns it: 126 MB on a 93% full disk is "a little more room".
            let stillTight = Double(disk.totalBytes - room) / Double(max(1, disk.totalBytes)) > 0.9
            let roomy = model.jar.cleanedBytes >= 5_000_000_000 && !stillTight
                && (room >= 20_000_000_000 || Double(room) >= Double(disk.totalBytes) * 0.1)
            return roomy
                ? Text("Room to ") + Text("breathe").foregroundStyle(Paper.accent) + Text(" again")
                : Text("A little more ") + Text("room").foregroundStyle(Paper.accent)
        }
        if isTight {
            return Text("Your Mac is ") + Text("almost full").foregroundStyle(Paper.red)
        }
        if isGettingFull {
            return Text("Your Mac is ") + Text("getting full").foregroundStyle(Paper.amber)
        }
        return Text("What's on ") + Text("your Mac").foregroundStyle(Paper.accent)
    }

    private var status: String {
        if model.phase == .scanning {
            if model.progress.filesVisited == 0 { return "Getting started…" }
            let now = model.progress.currentName.isEmpty ? "" : " · \(model.progress.currentName)"
            return "\(model.progress.filesVisited.formatted()) files looked at · \(model.progress.bytesMeasured.byteString)\(now)"
        }
        guard let disk = model.disk else { return "" }
        // After a clean, the Trash side of things is said once, under the big number and by the bin.
        if model.safeFoundBytes > 0 && model.jar.cleanedBytes == 0 {
            return "\(disk.availableBytes.byteString) free · \(model.safeFoundBytes.byteString) is safe to clean"
        }
        return "\(disk.availableBytes.byteString) free of \(disk.totalBytes.byteString)"
    }
}

/// Under the stage: Put Back after a clean, a note, or the one-time hint that pebbles can be dragged.
struct JarFooter: View {
    @Environment(AppModel.self) private var model
    @AppStorage("jarHintSeen") private var hintSeen = false

    var body: some View {
        Group {
            if let clean = model.lastClean, model.jar.cleanedBytes > 0 {
                HStack(spacing: 12) {
                    Image(systemName: "trash.fill").foregroundStyle(Paper.accent)
                    Text("Moved \(clean.bytes.byteString) to the Trash.").foregroundStyle(Paper.ink)
                    Text("Nothing is gone until you empty it.").foregroundStyle(Paper.muted)
                    Spacer(minLength: 8)
                    Button("Put Back") { Task { await model.putBackLastClean() } }
                        .buttonStyle(InkButtonStyle(compact: true))
                        .help("Moves everything from this clean back where it was")
                    Button("Empty Trash…") { model.emptyTrashTapped() }
                        .buttonStyle(LineButtonStyle(compact: true))
                    Button { model.lastClean = nil } label: { Image(systemName: "xmark") }
                        .buttonStyle(.borderless)
                        .help("Hide")
                        .accessibilityLabel("Hide")
                }
                .font(.callout)
                .card(padding: 12, radius: 12)
                .transition(.move(edge: .top).combined(with: .opacity))
            } else if let note = model.cleanNote {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Paper.amber)
                    Text(note).foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button { model.cleanNote = nil } label: { Image(systemName: "xmark") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Hide")
                }
                .font(.callout)
                .card(padding: 12, radius: 12)
            } else if model.report != nil && model.phase != .scanning && !hintSeen && !model.jar.isEmpty {
                JarGuide { withAnimation(.spring(duration: 0.4)) { hintSeen = true } }
                    .transition(.opacity)
            }
        }
        .animation(.spring(duration: 0.4), value: model.lastClean)
    }
}

// MARK: - The stage

/// Everything on the stage, in design units (the jar model's layout). Scaled as a whole to fit the window.
struct JarStage: View {
    @Environment(AppModel.self) private var model
    @AppStorage("jarHintSeen") private var hintSeen = false
    @FocusState private var focused: Bool
    @State private var drag: DragMode = .idle

    private enum DragMode { case idle, holding, ignoring }

    var body: some View {
        let jar = model.jar
        let layout = jar.layout
        let m = StageLayout.jarMargin
        ZStack(alignment: .topLeading) {
            if layout.hasPanel {
                JarSummary(compact: false)
                    .frame(width: 216, alignment: .topLeading)
                    .offset(x: 0, y: 70)
            }
            Shelf()
                .frame(width: layout.shelf.width, height: layout.shelf.height)
                .offset(x: layout.shelf.minX, y: layout.shelf.minY)
            JarCanvas()
                .frame(width: JarGeometry.width + m.width, height: JarGeometry.height + m.height)
                .offset(x: layout.jarOrigin.x - m.width, y: layout.jarOrigin.y - m.height)
            LevelLabel()
            TrashLabels()
                .frame(width: 160, height: 150, alignment: .bottom)
                .offset(x: layout.trashFrame.midX - 80, y: layout.trashFrame.minY - 156)
            TrashBinView()
                .frame(width: layout.trashFrame.width, height: layout.trashFrame.height)
                .offset(x: layout.trashFrame.minX, y: layout.trashFrame.minY)
            OverlayCanvas()
                .frame(width: layout.size.width, height: layout.size.height)
                .allowsHitTesting(false)
            HoverTipLayer()
                .allowsHitTesting(false)
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .onContinuousHover(coordinateSpace: .local) { phase in
            guard jar.held == nil else { return }
            switch phase {
            case .active(let p):
                let i = jar.stoneIndex(at: p)
                let id = i.map { jar.stones[$0].id }
                if jar.hoverID != id { jar.hoverID = id }
                if let i, jar.canPickUp(i) { NSCursor.openHand.set() }
                else if let i, jar.isRevealed(i) { NSCursor.pointingHand.set() }
                else { NSCursor.arrow.set() }
            case .ended:
                if jar.hoverID != nil { jar.hoverID = nil }
                NSCursor.arrow.set()
            }
        }
        .gesture(
            DragGesture(minimumDistance: 3, coordinateSpace: .local)
                .onChanged { value in
                    switch drag {
                    case .idle:
                        if let i = jar.stoneIndex(at: value.startLocation), jar.canPickUp(i) {
                            jar.pickUp(i, at: value.startLocation)
                            jar.moveHeld(to: value.location)
                            focused = true
                            drag = .holding
                            NSCursor.closedHand.set()
                        } else {
                            drag = .ignoring
                        }
                    case .holding:
                        // A rescan or Esc can take the pebble away mid-drag; then this drag is over.
                        if jar.held == nil { drag = .ignoring } else { jar.moveHeld(to: value.location) }
                    case .ignoring:
                        break
                    }
                }
                .onEnded { _ in
                    if drag == .holding, let dropped = jar.release() {
                        hintSeen = true
                        if dropped.overTrash { model.droppedInTrash(dropped.pebble) }
                        NSCursor.openHand.set()
                    }
                    drag = .idle
                }
        )
        .simultaneousGesture(
            SpatialTapGesture(coordinateSpace: .local).onEnded { value in
                focused = true
                if let i = jar.stoneIndex(at: value.location) { open(i) }
            }
        )
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow, .return, .space, .delete, .deleteForward, .escape]) { press in
            handle(press.key)
        }
        .onAppear {
            jar.setVisible(true)
            if model.sheet == nil { jar.playQueued() }
            // So the arrow keys work straight away, as the hint says.
            focused = true
        }
        .onDisappear {
            jar.setVisible(false)
            NSCursor.arrow.set()
        }
        .onChange(of: model.sheet == nil) { _, noSheet in
            if noSheet { jar.playQueued() }
        }
        // The stage keeps its own children for VoiceOver (free space, legend, the Trash and its Empty Trash
        // button); the pebbles are one more group laid over it, rather than replacing everything.
        .accessibilityElement(children: .contain)
        .overlay {
            Color.clear
                .allowsHitTesting(false)
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Your Mac as a jar of pebbles")
                .accessibilityHint("Each pebble is something on the disk; bigger pebbles use more space. The Trash is beside the jar.")
                .accessibilityChildren { pebbleElements }
        }
    }

    @ViewBuilder private var pebbleElements: some View {
        let jar = model.jar
        ForEach(accessibleStones, id: \.self) { i in
                let stone = jar.stones[i]
                Rectangle()
                    .accessibilityLabel(stone.pebble.title)
                    .accessibilityValue("\(stone.pebble.bytes.byteString), \(Self.riskText(stone.pebble))")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { open(i) }
                    .accessibilityAction(named: "Move to Trash") {
                        if jar.canPickUp(i) { model.droppedInTrash(stone.pebble) }
                    }
            }
    }

    private var accessibleStones: [Int] {
        let jar = model.jar
        // Not the physics (that would redraw the whole stage every frame): revealed and not cleaned is enough.
        return jar.stones.indices.filter { jar.isRevealed($0) && !jar.dissolved.contains(jar.stones[$0].id) }
            .sorted { jar.stones[$0].pebble.bytes > jar.stones[$1].pebble.bytes }
    }

    static func riskText(_ p: Pebble) -> String {
        switch p.risk {
        case .safe?: "safe to clean"
        case .review?: "yours to decide"
        case .guideOnly?: p.category == .aiAnalysis ? "AI analysis says keep it"
            : p.hasOwnTool ? "clean it with its own tool" : "clean it with Apple's tools"
        case nil: kindText(p)
        }
    }

    private static func kindText(_ p: Pebble) -> String {
        switch p.kind {
        case .system: p.isPrivate ? "not visible to Kipple yet" : "macOS itself"
        case .place(let kind) where kind.group == .macOS: "part of macOS"
        case .place(let kind) where kind.group == .appData: "app data, Kipple doesn't touch it"
        default: "yours, Kipple doesn't touch it"
        }
    }

    /// Click, Return or the VoiceOver action: a found thing opens its details; Apps, files and macOS explain themselves.
    private func open(_ i: Int) {
        let jar = model.jar
        guard jar.isRevealed(i) else { return }
        if let id = jar.stones[i].pebble.culpritID {
            model.sheet = .detail(id)
        } else {
            jar.showInfo(for: i)
        }
    }

    private func handle(_ key: KeyEquivalent) -> KeyPress.Result {
        let jar = model.jar
        switch key {
        case .leftArrow: jar.moveKeyFocus(dx: -1, dy: 0)
        case .rightArrow: jar.moveKeyFocus(dx: 1, dy: 0)
        case .upArrow: jar.moveKeyFocus(dx: 0, dy: -1)
        case .downArrow: jar.moveKeyFocus(dx: 0, dy: 1)
        case .return, .space:
            guard let i = jar.focusedIndex else { return .ignored }
            open(i)
        case .delete, .deleteForward:
            guard let i = jar.focusedIndex, jar.canPickUp(i) else { return .ignored }
            model.droppedInTrash(jar.stones[i].pebble)
        case .escape:
            if jar.held != nil {
                jar.cancelHeld()
                drag = .ignoring
            } else if jar.hoverID != nil {
                jar.hoverID = nil
            } else {
                return .ignored
            }
        default:
            return .ignored
        }
        return .handled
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
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let jar = model.jar
        // Touch everything the painter reads, so any change redraws the jar (Canvas closures run outside body).
        let _ = (jar.world.bodies, jar.stones.count, jar.revealed, jar.dissolved, jar.hoverID, jar.focus,
                 jar.held?.index, jar.returning?.index, jar.lidOpen, jar.trashBytes, jar.cleanedBytes,
                 jar.revealStart, jar.isScanningBand, model.disk)
        let animating = (jar.isScanningBand || jar.revealStart != nil) && !Motion.reduced
        // The scan band can run for minutes: 30 fps is plenty for a slow sweep.
        TimelineView(.animation(minimumInterval: jar.isScanningBand ? 1.0 / 30 : nil, paused: !animating)) { timeline in
            Canvas { ctx, _ in
                ctx.translateBy(x: StageLayout.jarMargin.width, y: StageLayout.jarMargin.height)
                JarPainter(model: model, dark: scheme == .dark, highContrast: contrast == .increased,
                           date: jar.simulatedNow ?? timeline.date)
                    .paintJar(&ctx)
            }
        }
    }
}

/// Draws the glass, the stones and the cork. Same recipe as the landing page's jar.
@MainActor
struct JarPainter {
    let model: AppModel
    let dark: Bool
    let highContrast: Bool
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
            let hot = jar.focusedIndex.map { sameKindKey(jar.stones[$0]) }
            let moving = jar.held?.index ?? jar.returning?.index
            for i in jar.stones.indices where jar.world.bodies[i].alive {
                let b = jar.world.bodies[i]
                let stone = jar.stones[i]
                let isHot = hot != nil && sameKindKey(stone) == hot
                // Hovering a pebble lights up its kind; only the legend dims the rest.
                let dim = jar.focus != nil && !jar.matchesFocus(stone)
                paintStone(&inside, stone: stone, at: CGPoint(x: b.x, y: b.y), revealed: jar.isRevealed(i),
                           dim: dim, hot: isHot, ghost: moving == i)
            }
            // Scan band: while scanning it sweeps up and down; after the pour it rises once.
            if let y = bandY {
                let glow = dark ? Paper.hex(0x4FB3A4) : Paper.hex(0x8FDCCD)
                inside.fill(Path(CGRect(x: 20, y: y - 36, width: 340, height: 72)),
                            with: .linearGradient(Gradient(colors: [Color(nsColor: glow).opacity(0), Color(nsColor: glow).opacity(dark ? 0.24 : 0.45),
                                                                    Color(nsColor: glow).opacity(0)]),
                                                  startPoint: CGPoint(x: 0, y: y - 36), endPoint: CGPoint(x: 0, y: y + 36)))
                inside.fill(Path(CGRect(x: 20, y: y - 0.75, width: 340, height: 1.5)), with: .color(Color(nsColor: glow)))
            }
            // What the user cleaned, written on the glass. Not the room it makes: that sat a hair away from the
            // free-space number beside the jar (33.9 GB next to 33.8 GB) and read as a mistake.
            if jar.cleanedBytes > 0 && !jar.isEmpty {
                let caption = "CLEANED"
                // Always above the level line (it runs at pileTop - 3), up into the neck when the pile is still high.
                let y = max(88, jar.pileTop - 40)
                inside.draw(Text(jar.cleanedBytes.byteString).font(.serif(30)).foregroundStyle(Paper.accent), at: CGPoint(x: 190, y: y), anchor: .bottom)
                inside.draw(Text(caption).font(.system(size: 11, weight: .semibold)).kerning(1.2).foregroundStyle(Paper.accent.opacity(0.85)),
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
        ctx.stroke(JarShape.outer, with: .color(Paper.ink.opacity(highContrast ? 0.7 : (dark ? 0.35 : 0.3))), lineWidth: 2)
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
            let tint = jar.cleanedBytes == 0 ? (model.disk?.fillColor ?? Paper.accent) : Paper.accent
            ctx.stroke(line, with: .color(tint.opacity(0.6)), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        }

        // Neck rim, then the cork: it lifts and tilts (about its own middle) while Kipple looks or something leaves.
        ctx.fill(Path(roundedRect: CGRect(x: 91, y: 40, width: 198, height: 13), cornerRadius: 6.5), with: .color(.white.opacity(dark ? 0.12 : 0.4)))
        ctx.stroke(Path(roundedRect: CGRect(x: 91, y: 40, width: 198, height: 13), cornerRadius: 6.5), with: .color(Paper.ink.opacity(0.25)), lineWidth: 1.5)
        var cork = ctx
        if jar.lidOpen || jar.isScanningBand {
            cork.translateBy(x: 190 + 16, y: 28 - 26)
            cork.rotate(by: .degrees(-8))
            cork.translateBy(x: -190, y: -28)
        }
        let corkRect = CGRect(x: 86, y: 10, width: 208, height: 36)
        cork.fill(Path(roundedRect: corkRect.offsetBy(dx: 0, dy: 3), cornerRadius: 10), with: .color(.black.opacity(dark ? 0.3 : 0.12)))
        cork.fill(Path(roundedRect: corkRect, cornerRadius: 10), with: .linearGradient(
            Gradient(colors: [Color(nsColor: Paper.hex(0xDCBB8C)), Color(nsColor: Paper.hex(0xC49A68)), Color(nsColor: Paper.hex(0x9C754A))]),
            startPoint: CGPoint(x: 0, y: 10), endPoint: CGPoint(x: 0, y: 46)))
        cork.fill(Path(roundedRect: CGRect(x: 90, y: 12, width: 200, height: 6), cornerRadius: 3), with: .color(.white.opacity(0.28)))

        // The kraft tag with the disk's name, on a bit of twine.
        var twine = Path(); twine.move(to: CGPoint(x: 98, y: 64)); twine.addCurve(to: CGPoint(x: 8, y: 146), control1: CGPoint(x: 62, y: 72), control2: CGPoint(x: 30, y: 96))
        ctx.stroke(twine, with: .color(Color(nsColor: Paper.hex(0xA8875A))), lineWidth: 1.6)
        var tag = ctx
        tag.translateBy(x: 7, y: 150); tag.rotate(by: .degrees(6)); tag.translateBy(x: -7, y: -150)
        let tagRect = CGRect(x: -44, y: 140, width: 102, height: 56)
        tag.fill(Path(roundedRect: tagRect.offsetBy(dx: 1, dy: 2), cornerRadius: 7), with: .color(.black.opacity(0.12)))
        tag.fill(Path(roundedRect: tagRect, cornerRadius: 7), with: .color(Paper.kraft))
        tag.stroke(Path(roundedRect: tagRect.insetBy(dx: 5, dy: 5), cornerRadius: 5), with: .color(Color(nsColor: Paper.hex(0xA88457)).opacity(0.7)),
                   style: StrokeStyle(lineWidth: 0.8, dash: [2.5, 2]))
        tag.fill(Path(ellipseIn: CGRect(x: 3.8, y: 146.8, width: 6.4, height: 6.4)), with: .color(Color(nsColor: Paper.hex(0xF3EDE2))))
        let full = model.disk?.name ?? "Macintosh HD"
        let name = full.count > 16 ? String(full.prefix(15)) + "…" : full
        tag.draw(Text(name).font(.serif(name.count > 13 ? 10.5 : 12.5)).foregroundStyle(Color(nsColor: Paper.hex(0x4A3A26))),
                 at: CGPoint(x: 7, y: 171), anchor: .center)
        tag.draw(Text(model.disk?.totalBytes.byteString ?? "").font(.system(size: 11)).foregroundStyle(Color(nsColor: Paper.hex(0x7A6446))),
                 at: CGPoint(x: 7, y: 186), anchor: .center)
    }

    private var bandY: Double? {
        if jar.isScanningBand {
            let t = Motion.reduced ? 0.3 : date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.2) / 3.2
            let ping = t < 0.5 ? t * 2 : (1 - t) * 2
            return JarGeometry.floor - (JarGeometry.floor - JarGeometry.shoulder) * ping
        }
        return jar.bandY
    }

    private func sameKindKey(_ stone: JarModel.Stone) -> String {
        switch stone.pebble.kind {
        case .found(let id): id
        // One app or folder is its own thing; only slices of one number belong together.
        case .context(let id): stone.pebble.isSlice ? "ctx-\(id)" : stone.id
        case .system: stone.pebble.isPrivate ? "private" : "system"
        case .place: stone.id
        }
    }

    /// One pebble: contact shadow, stone, sheen, then its sticker, short name and badge.
    func paintStone(_ ctx: inout GraphicsContext, stone: JarModel.Stone, at center: CGPoint, revealed: Bool,
                    dim: Bool, hot: Bool, lifted: Bool = false, ghost: Bool = false) {
        var g = ctx
        g.translateBy(x: center.x, y: center.y)
        if lifted || hot { g.scaleBy(x: 1.07, y: 1.07) }
        if ghost { g.opacity = 0.28 } else if dim { g.opacity = highContrast ? 0.55 : 0.3 }
        let r = stone.radius
        let l = revealed ? jar.look(for: stone.pebble) : StoneColors.unknown
        g.fill(Path(ellipseIn: CGRect(x: -r * 1.02, y: r * 0.5 - r * 0.56, width: r * 2.04, height: r * 1.12)),
               with: .radialGradient(Gradient(colors: [.black.opacity(lifted ? 0.34 : 0.26), .clear]), center: CGPoint(x: 0, y: r * 0.5),
                                     startRadius: 0, endRadius: r * 1.02))
        var body = g
        if (hot || lifted) && !ghost { body.addFilter(.shadow(color: Color(nsColor: l.base).opacity(0.95), radius: 9)) }
        body.fill(stone.outline, with: .radialGradient(
            Gradient(stops: [.init(color: Color(nsColor: l.light), location: 0), .init(color: Color(nsColor: l.base), location: 0.5),
                             .init(color: Color(nsColor: l.dark), location: 1)]),
            center: CGPoint(x: -r * 0.32, y: -r * 0.38), startRadius: 0, endRadius: r * 1.55))
        g.fill(stone.outline, with: .linearGradient(Gradient(stops: [.init(color: .clear, location: 0.42), .init(color: .black.opacity(0.2), location: 1)]),
                                                    startPoint: CGPoint(x: 0, y: -r), endPoint: CGPoint(x: 0, y: r)))
        g.fill(Path(ellipseIn: CGRect(x: -r * 0.68, y: -r * 0.56, width: r * 0.72, height: r * 0.36)), with: .color(.white.opacity(0.26)))
        if highContrast {
            g.stroke(stone.outline, with: .color(Color(nsColor: l.dark).opacity(0.9)), lineWidth: 1.2)
        }

        guard revealed else {
            if r > 11 {
                g.draw(Text("?").font(.serif(r * 0.7)).foregroundStyle(.white.opacity(0.92)), at: CGPoint(x: 0, y: r * 0.02), anchor: .center)
            }
            return
        }
        // Light stones get dark names, so every name stays readable.
        let lightStone = l.base.prefersDarkText   // by real contrast: white on mid-tone stones measured about 2:1
        let name = stone.pebble.shortName
        let fs = max(10, min(13, r * 0.26)) // never below 10 pt: a name too small to read is left off (the icon and the click still say it)
        // The name shows only if it really fits: its measured width against the stone's width at the line it sits on
        // (a chord of the circle), so "Old macOS" never spills over the edge of a small pebble.
        let label = g.resolve(Text(name).font(.system(size: fs, weight: .bold)))
        let named: Bool = {
            guard !name.isEmpty, r >= 20 else { return false }
            let side = max(14, min(30, r * 0.62))
            let lineY = -r * 0.18 + side / 2 + fs * 0.85 + fs * 0.5   // the text's far edge from the centre
            let chord = 2 * (max(0, r * r - lineY * lineY)).squareRoot() - 6
            return label.measure(in: CGSize(width: 1000, height: 100)).width <= chord
        }()
        let showName = named
        let side = showName ? max(14, min(30, r * 0.62)) : max(12, min(26, r * 1.0))
        let ty = showName ? -r * 0.18 : 0
        let tile = CGRect(x: -side / 2, y: ty - side / 2, width: side, height: side)
        g.fill(Path(roundedRect: tile.offsetBy(dx: 0, dy: 1.2), cornerRadius: side * 0.27), with: .color(.black.opacity(0.16)))
        g.fill(Path(roundedRect: tile, cornerRadius: side * 0.27), with: .color(.white.opacity(0.95)))
        if let appIcon = jar.icon(for: stone.pebble) {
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
            t.addFilter(.shadow(color: lightStone ? .white.opacity(0.6) : Color(nsColor: l.dark).opacity(0.9), radius: 1.4))
            t.draw(Text(name).font(.system(size: fs, weight: .bold))
                    .foregroundStyle(lightStone ? Color(nsColor: Paper.hex(0x3A3128)) : .white),
                   at: CGPoint(x: 0, y: ty + side / 2 + fs * 0.85), anchor: .center)
        }
        // Badges scale with the pebble, so a small one isn't swallowed by its tick.
        let d = max(8, min(13, r * 0.5))
        let c = CGPoint(x: r * 0.7, y: -r * 0.62)
        let badge = CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d)
        switch stone.pebble.risk {
        case .safe?:
            g.fill(Path(ellipseIn: badge), with: .color(Paper.accent))
            g.stroke(Path(ellipseIn: badge), with: .color(.white), lineWidth: d > 10 ? 1.5 : 1)
            let u = d / 13
            var tick = Path()
            tick.move(to: CGPoint(x: c.x - 2.6 * u, y: c.y + 0.2 * u))
            tick.addLine(to: CGPoint(x: c.x - 0.7 * u, y: c.y + 2.1 * u))
            tick.addLine(to: CGPoint(x: c.x + 2.8 * u, y: c.y - 1.8 * u))
            g.stroke(tick, with: .color(.white), style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round, lineJoin: .round))
        case .review?:
            g.stroke(Path(ellipseIn: CGRect(x: -r - 3, y: -r - 3, width: 2 * r + 6, height: 2 * r + 6)), with: .color(Paper.amber),
                     style: StrokeStyle(lineWidth: 1.6, dash: [3, 3.5]))
        case .guideOnly?:
            g.fill(Path(ellipseIn: badge), with: .color(Paper.guide))
            g.stroke(Path(ellipseIn: badge), with: .color(.white), lineWidth: d > 10 ? 1.5 : 1)
            g.draw(Text("i").font(.system(size: d * 0.72, weight: .heavy, design: .serif)).foregroundStyle(.white), at: c, anchor: .center)
        case nil:
            break
        }
    }
}

/// Dust on its way to the Trash, and a pebble being dragged or gliding back, drawn above everything.
struct OverlayCanvas: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let jar = model.jar
        let _ = (jar.dust.count, jar.held?.center, jar.returning?.index)
        TimelineView(.animation(paused: !(jar.hasDust || jar.returning != nil) || Motion.isStatic)) { timeline in
            Canvas { ctx, _ in
                let date = jar.simulatedNow ?? timeline.date
                for speck in jar.dust {
                    guard let p = speck.position(at: date) else { continue }
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - speck.size / 2, y: p.y - speck.size / 2, width: speck.size, height: speck.size)),
                             with: .color(speck.color))
                }
                let painter = JarPainter(model: model, dark: scheme == .dark, highContrast: contrast == .increased, date: date)
                if let held = jar.held {
                    painter.paintStone(&ctx, stone: jar.stones[held.index], at: held.center, revealed: true,
                                       dim: false, hot: false, lifted: true)
                }
                if let r = jar.returning, let c = jar.returningCenter(at: date) {
                    painter.paintStone(&ctx, stone: jar.stones[r.index], at: c, revealed: true, dim: false, hot: false, lifted: true)
                }
            }
        }
    }
}

// MARK: - Around the jar

/// "38.2 GB free" beside the jar, at the level of the pile.
struct LevelLabel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let jar = model.jar
        if !jar.isEmpty && jar.cleanedBytes == 0, let disk = model.disk {
            HStack(alignment: .top, spacing: 5) {
                Rectangle().fill(.clear).frame(width: 12, height: 1)
                    .overlay(Rectangle().stroke(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                    .padding(.top, 8)
                VStack(alignment: .leading, spacing: 0) {
                    Text(disk.availableBytes.byteString).font(.system(size: 13, weight: .semibold)).monospacedDigit()
                    Text("free").font(.system(size: 11))
                }
            }
            .foregroundStyle(disk.fillColor)
            .fixedSize()
            .offset(x: jar.layout.jarOrigin.x + 358, y: jar.layout.jarOrigin.y + jar.pileTop - 11)
        }
    }
}

/// The pebble's card: under the mouse, or picked with the arrow keys.
struct HoverTipLayer: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let jar = model.jar
        if jar.held == nil, let i = jar.focusedIndex, jar.isPresent(i) {
            PebbleTip(stone: jar.stones[i], revealed: jar.isRevealed(i), canDrag: jar.canPickUp(i))
                .offset(offset(for: i))
                .transition(.opacity)
                .animation(.easeOut(duration: 0.12), value: jar.hoverID)
        }
    }

    /// Above the pebble when there's room, otherwise beside it; always inside the stage.
    private func offset(for i: Int) -> CGSize {
        let jar = model.jar
        let size = jar.layout.size
        let p = jar.center(of: i)
        let r = CGFloat(jar.stones[i].radius)
        let w = PebbleTip.width, h: CGFloat = 158
        if p.y - r - h - 8 >= 0 {
            return CGSize(width: min(size.width - w, max(0, p.x - w / 2)), height: p.y - r - h - 8)
        }
        let right = p.x + r + 12
        let x = right + w <= size.width ? right : max(0, p.x - r - 12 - w)
        return CGSize(width: x, height: min(size.height - h, max(0, p.y - h / 2)))
    }
}

struct JarSummary: View {
    let compact: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        let disk = model.disk
        let tint = model.jar.cleanedBytes == 0 ? (disk?.fillColor ?? Paper.accent) : Paper.accent
        let numbers = VStack(alignment: .leading, spacing: 2) {
            Text((disk?.availableBytes ?? 0).byteString)
                .font(.serif(compact ? 40 : 54))
                .foregroundStyle(tint)
                .contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.6)
            Text("free of \((disk?.totalBytes ?? 0).byteString)")
                .font(.callout).foregroundStyle(Paper.muted)
            if model.jar.trashBytes > 0 {
                Text("+ \(model.jar.trashBytes.byteString) once you empty the Trash")
                    .font(.caption).foregroundStyle(Paper.accent)
                    .padding(.top, 2)
            }
        }
        Group {
            if compact {
                // Narrow windows: the numbers, then the legend across the full width (every row on one line).
                VStack(alignment: .leading, spacing: 12) {
                    numbers
                    if model.report != nil {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 18)], spacing: 0) {
                            ForEach(rows, id: \.title) { LegendRow(row: $0) }
                        }
                        overlapNote
                        explainedNote
                    }
                    scanningNote
                }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    numbers.padding(.bottom, 20)
                    if model.report != nil {
                        ForEach(rows, id: \.title) { LegendRow(row: $0) }
                        overlapNote
                        explainedNote
                    }
                    if model.phase == .scanning {
                        scanningNote.padding(.top, model.report == nil ? 0 : 14)
                    }
                }
            }
        }
    }

    @ViewBuilder private var scanningNote: some View {
        if model.phase == .scanning {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(model.progress.currentName.isEmpty ? "Getting started…" : "Looking at \(model.progress.currentName)")
                        .lineLimit(1)
                }
                Text("\(model.progress.filesVisited.formatted()) files so far. \(model.privacyLine)")
                    .font(.caption).foregroundStyle(Paper.muted)
                if model.aiComesAfterScan {
                    Label("Next, AI explains the big folders", systemImage: "sparkles")
                        .font(.caption.weight(.medium)).foregroundStyle(Paper.accent)
                }
            }
            .font(.callout)
            .foregroundStyle(Paper.ink)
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
        let found = report.found.filter { $0.sizeIsKnown && $0.culprit.id != PebbleBuilder.trashCulpritID }
        // AI analysis has a row of its own, like its section in the list: the other rows match their sections.
        let catalog = found.filter { !AppModel.isAI($0.culprit) }
        func sum(_ risk: RiskLevel) -> Int64 { catalog.filter { $0.culprit.risk == risk }.reduce(0) { $0 + $1.totalBytes } }
        let aiBytes = found.filter { AppModel.isAI($0.culprit) }.reduce(Int64(0)) { $0 + $1.totalBytes }
        let context = report.netContext
        let apps = context.first { $0.id == "apps" }?.bytes ?? 0
        let files = context.filter { $0.id != "apps" }.reduce(0) { $0 + $1.bytes }
        let places = report.places
        func rest(_ group: RestPlace.Group) -> Int64 { places.filter { $0.kind.group == group }.reduce(0) { $0 + $1.bytes } }
        let working = rest(.macOS)
        let macOSTotal: Int64 = max(report.macOSBytes, report.systemBytes ?? 0) + working
        return [
            Row(title: "Safe to clean", bytes: model.safeFoundBytes, color: Paper.accent, focus: .safe, style: .safe),
            Row(title: "Yours to decide", bytes: sum(.review), color: Paper.amber, focus: .review, style: .review),
            Row(title: "Apple's own tools", bytes: sum(.guideOnly), color: Paper.guide, focus: .guide, style: .guide),
            Row(title: "AI analysis", bytes: aiBytes, color: CulpritCategory.aiAnalysis.color, focus: .ai, style: .ai),
            Row(title: "Apps", bytes: apps, color: Color(nsColor: StoneColors.apps.base), focus: .apps, style: .dot),
            Row(title: "Your files", bytes: files, color: Color(nsColor: StoneColors.files.base), focus: .files, style: .dot),
            Row(title: "Other folders", bytes: rest(.folders), color: Color(nsColor: StoneColors.group(.folders).base), focus: .folders, style: .dot),
            Row(title: "App data", bytes: rest(.appData), color: Color(nsColor: StoneColors.group(.appData).base), focus: .appData, style: .dot),
            Row(title: report.privateTitle, bytes: report.hiddenBytes, color: Color(nsColor: StoneColors.hidden.base), focus: .hidden, style: .dot),
            // macOS is always there: its measured size, even when other numbers overlap and leave no gap for it.
            Row(title: working > 0 ? "macOS" : "macOS itself", bytes: macOSTotal,
                color: Color(nsColor: StoneColors.group(.macOS).base), focus: .system, style: .dot),
        ].filter { $0.bytes > 0 }
    }

    /// Shared and cloned files are measured in each place they show up, so the rows can add up to more than the
    /// disk holds. Said once, instead of leaving numbers that don't add up unexplained.
    private var rowsOverlap: Bool {
        guard let used = model.disk?.usedBytes else { return false }
        return rows.reduce(Int64(0), { $0 + $1.bytes }) > used + used / 50
    }

    @ViewBuilder private var overlapNote: some View {
        if rowsOverlap {
            Text("Some files are shared between apps or cloned, and count in each place, so these add up to a bit more than what's used.")
                .font(.caption).foregroundStyle(Paper.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
    }

    /// One calm line under the legend: how much of the disk Kipple can put a name to. Not while it looks, not
    /// without a disk measurement, and not when the rows overlap (then it names everything, and the note says why).
    @ViewBuilder private var explainedNote: some View {
        if let fraction = model.explainedFraction, !rowsOverlap {
            let line = AppModel.explainedLine(fraction)
            Text(line)
                .font(.caption).foregroundStyle(Paper.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
                .help(model.fullDiskAccess
                      ? "Everything Kipple measured and can name. What's missing, macOS keeps to itself: snapshots, or other people's accounts on this Mac."
                      : "Everything Kipple measured and can name. What's missing are private folders: allow Full Disk Access and Kipple looks there too.")
                .accessibilityLabel(line)
        }
    }
}

struct LegendRow: View {
    enum Style { case safe, review, guide, ai, dot }
    let row: JarSummary.Row
    @Environment(AppModel.self) private var model
    @State private var hovering = false

    var body: some View {
        Button(action: activate) {
            HStack(spacing: 10) {
                marker
                Text(row.title)
                    .fontWeight(row.style == .safe ? .semibold : .regular)
                    .foregroundStyle(row.style == .safe ? Paper.accent : Paper.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .layoutPriority(1)
                Spacer(minLength: 6)
                Text(row.bytes.byteString).monospacedDigit()
                    .foregroundStyle(row.style == .safe ? Paper.accent : Paper.muted)
                    .lineLimit(1)
                    .fixedSize()
            }
            .font(.system(size: 13))
            .padding(.vertical, 8).padding(.horizontal, 6)
            .background(hovering ? Paper.ink.opacity(0.05) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .overlay(alignment: .top) { Rectangle().fill(Paper.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { on in
            hovering = on
            if on {
                if model.jar.focus != row.focus { model.jar.focus = row.focus }
            } else if model.jar.focus == row.focus {
                model.jar.focus = nil
            }
        }
        .help(helpText)
        .accessibilityLabel("\(row.title), \(row.bytes.byteString)")
    }

    private var helpText: String {
        switch row.focus {
        case .safe, .review, .guide, .ai: "Show these in the list below"
        case .apps, .files, .folders, .appData, .system, .hidden: "What is this?"
        }
    }

    private func activate() {
        let jar = model.jar
        switch row.focus {
        case .safe: jar.scrollRequest = "section-safe"
        case .review: jar.scrollRequest = "section-review"
        case .guide: jar.scrollRequest = "section-guide"
        // AI's answers sit on the rows of the folders Kipple doesn't recognize.
        case .ai: jar.scrollRequest = "section-unknown"
        case .apps: jar.showInfo(kind: .apps)
        case .files: jar.showInfo(kind: .files)
        case .folders: jar.showInfo(kind: .folders)
        case .appData: jar.showInfo(kind: .appData)
        case .system: jar.showInfo(kind: .system)
        case .hidden: jar.showInfo(kind: .hidden)
        }
    }

    @ViewBuilder private var marker: some View {
        switch row.style {
        case .safe:
            Image(systemName: "checkmark").font(.system(size: 7, weight: .heavy)).foregroundStyle(.white)
                .frame(width: 14, height: 14).background(Paper.accent, in: Circle())
        case .review:
            Circle().strokeBorder(Paper.amber, style: StrokeStyle(lineWidth: 1.6, dash: [2.4, 2])).frame(width: 13, height: 13)
        case .guide:
            Text("i").font(.system(size: 9, weight: .heavy, design: .serif)).foregroundStyle(.white)
                .frame(width: 14, height: 14).background(Paper.guide, in: Circle())
        case .ai:
            Image(systemName: "sparkles").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                .frame(width: 14, height: 14).background(row.color, in: Circle())
                .accessibilityHidden(true)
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
            Group {
                if jar.trashBytes > 0 {
                    Text(jar.trashBytes.byteString)
                } else if jar.trashKnown {
                    Text("Empty")
                } else {
                    Text("Not measured").font(.serif(20))
                }
            }
            .font(.serif(28)).foregroundStyle(Paper.ink)
            .contentTransition(.numericText())
            // The dust flies past here on its way into the bin: the small print and the button step back while it
            // does, and the number stays, rising as the dust lands.
            Group {
                Text(jar.trashBytes > 0 ? "The space comes back when you empty it."
                     : jar.trashKnown ? "Nothing is gone until you empty it."
                     : "Kipple can't see inside the Trash without Full Disk Access.")
                    .font(.caption).foregroundStyle(Paper.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if jar.trashBytes > 0 {
                    Button("Empty Trash…") { model.emptyTrashTapped() }
                        .buttonStyle(LineButtonStyle(compact: true))
                        .padding(.top, 4)
                }
            }
            .opacity(jar.hasDust ? 0.25 : 1)
            .animation(.easeInOut(duration: 0.25), value: jar.hasDust)
        }
        .animation(.spring(duration: 0.6), value: jar.trashBytes)
    }
}

struct TrashBinView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let jar = model.jar
        TrashBin(fill: min(1, Double(jar.trashBytes) / 64_000_000_000),
                 open: jar.heldOverTrash || jar.lidOpen,
                 glow: jar.heldOverTrash)
            .animation(.spring(duration: 0.6), value: jar.trashBytes)
    }
}

struct TrashBin: View {
    var fill: Double
    var open: Bool
    var glow: Bool = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        return Canvas { ctx, _ in
            var body = Path()
            body.move(to: CGPoint(x: 25, y: 46)); body.addLine(to: CGPoint(x: 33, y: 134))
            body.addQuadCurve(to: CGPoint(x: 40, y: 140), control: CGPoint(x: 34, y: 140))
            body.addLine(to: CGPoint(x: 80, y: 140))
            body.addQuadCurve(to: CGPoint(x: 87, y: 134), control: CGPoint(x: 86, y: 140))
            body.addLine(to: CGPoint(x: 95, y: 46)); body.closeSubpath()
            // At night the bin is a quiet outline, not a bright white tub.
            let stroke = glow ? Color(nsColor: Paper.hex(dark ? 0x4FB3A4 : 0x0E7468))
                              : Color(nsColor: Paper.hex(dark ? 0xA39A8C : 0x8B8377))
            ctx.fill(Path(ellipseIn: CGRect(x: 22, y: 140, width: 80, height: 9)), with: .color(.black.opacity(dark ? 0.3 : 0.16)))
            ctx.fill(body, with: .color(.white.opacity(dark ? 0.08 : 0.55)))
            if fill > 0.005 {
                let top = 140 - max(0.06, fill) * 82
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
            ctx.fill(Path(ellipseIn: CGRect(x: 25, y: 41, width: 70, height: 10)), with: .color(.white.opacity(dark ? 0.1 : 0.55)))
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
    }
}

/// What a pebble is, shown on hover or with the arrow keys.
struct PebbleTip: View {
    @Environment(\.colorScheme) private var scheme
    static let width: CGFloat = 270
    let stone: JarModel.Stone
    let revealed: Bool
    let canDrag: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        let p = stone.pebble
        let culprit = p.culpritID.flatMap { model.result(id: $0)?.culprit }
        HStack(alignment: .top, spacing: 11) {
            Group {
                if revealed, let icon = model.jar.icon(for: p) {
                    Image(nsImage: icon).resizable().interpolation(.high)
                } else {
                    Image(systemName: revealed ? safeSymbol(p.symbol) : "questionmark")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Paper.hex(0x2B2721).swiftUI)
                }
            }
            .frame(width: 38, height: 38)
            .background(.white, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                // The list's name for it first ("App caches"), then this pebble's own ("Spotify"): the same words
                // as the row and the confirmation, so the three read as one thing.
                if revealed, let culprit, culprit.name != p.title {
                    Text(culprit.name).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                }
                Text(revealed ? p.title : "Something Kipple hasn't named yet").font(.system(size: 13, weight: .semibold))
                    .lineLimit(2)
                // Never the size of a drawn slice: that isn't the size of anything.
                Text(model.jar.wholeBytes(of: p).map { "\($0.byteString) in all" } ?? p.bytes.byteString)
                    .font(.system(size: 12)).foregroundStyle(.white.opacity(0.75)).monospacedDigit()
                if revealed { riskChip }
                if revealed, let place {
                    Text(verbatim: place).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1).truncationMode(.middle)
                }
                if revealed, let inside = SpacePart.line(p.contents) {
                    Text(verbatim: inside).font(.system(size: 12)).foregroundStyle(.white.opacity(0.88))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if revealed, let culprit, !culprit.summary.isEmpty {
                    Text(culprit.summary).font(.system(size: 12)).foregroundStyle(.white.opacity(0.88))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if revealed, let hint = hint(culprit) {
                    Text(hint).font(.system(size: 11.5)).foregroundStyle(Color(nsColor: Paper.hex(0x9FD8CC)))
                        .lineLimit(2)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(width: Self.width, alignment: .leading)
        .background(Color(nsColor: Paper.hex(scheme == .dark ? 0x34302A : 0x221F1B, 0.97)),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        // On the dark paper the card needs an edge to stand apart.
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(.white.opacity(scheme == .dark ? 0.14 : 0), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 18, y: 12)
    }

    @ViewBuilder private var riskChip: some View {
        switch stone.pebble.risk {
        case .safe?: chip("Safe to clean", 0x8FE0D2, Color(nsColor: Paper.hex(0x2FA08F, 0.25)))
        case .review?: chip("Yours to decide", 0xF2C58C, Color(nsColor: Paper.hex(0xC8802A, 0.25)))
        case .guideOnly?: chip(stone.pebble.category == .aiAnalysis ? "AI says keep"
                                    : stone.pebble.hasOwnTool ? "Use its own tool" : "Use Apple's tools", 0xD8CFC0, .white.opacity(0.12))
        case nil: chip(kindName, 0xD8CFC0, .white.opacity(0.12))
        }
    }

    private var kindName: String {
        switch stone.pebble.kind {
        case .system: stone.pebble.isPrivate ? "Private" : "macOS"
        case .context(let id): id == "apps" ? "App" : "Yours"
        case .place(let kind):
            switch kind.group {
            case .folders: kind == .accounts ? "Private" : "Folder"
            case .appData: "App data"
            case .macOS: "macOS"
            }
        case .found: "Yours"
        }
    }

    /// Where it is: "~/Projects/film".
    private var place: String? {
        stone.pebble.url.map { ($0.path as NSString).abbreviatingWithTildeInPath }
    }

    private func chip(_ text: String, _ fg: UInt32, _ bg: Color) -> some View {
        Text(text).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color(nsColor: Paper.hex(fg)))
            .padding(.horizontal, 8).padding(.vertical, 2).background(bg, in: Capsule()).padding(.top, 3)
    }

    private func hint(_ culprit: Culprit?) -> String? {
        switch stone.pebble.risk {
        case .safe?:
            return canDrag && culprit?.fix == .trash
                ? "Drag it to the Trash, or click to see what's inside."
                : "Click to see how to clean it."
        case .review?:
            return stone.pebble.category == .aiAnalysis
                ? "Click to read what AI analysis found, and choose what goes."
                : "Click to choose what goes. Kipple never guesses."
        case .guideOnly?:
            return stone.pebble.category == .aiAnalysis
                ? "Click to read why AI analysis says to keep it."
                : stone.pebble.hasOwnTool ? "Click to see how to clean it with its own tool."
                : "Click to see how to clean it with Apple's tools."
        case nil:
            return stone.pebble.contents.isEmpty ? "Click to learn more." : "Click to see what's in it."
        }
    }
}

/// Apps, your files, folders and macOS aren't Kipple's to clean. A click says what it is, where it is and what's in it.
struct JarInfoView: View {
    let info: JarInfo
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    /// More than this doesn't fit a popover; the first ones are what matters.
    private static let maxRows = 7

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.serif(20)).foregroundStyle(Paper.ink)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Text(info.bytes.byteString).font(.headline.monospacedDigit()).foregroundStyle(Paper.muted)
                        .lineLimit(1).fixedSize()
                }
                if let url {
                    Text(verbatim: (url.path as NSString).abbreviatingWithTildeInPath)
                        .font(.caption).foregroundStyle(Paper.muted)
                        .lineLimit(1).truncationMode(.middle)
                        .help(url.path)
                }
            }
            Text(message).foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
            if !info.contents.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(info.contents.prefix(Self.maxRows).enumerated()), id: \.offset) { _, part in SpacePartRow(part: part) }
                    if small > 0 {
                        HStack {
                            Text("Everything smaller")
                            Spacer(minLength: 8)
                            Text(small.byteString).monospacedDigit()
                        }
                        .foregroundStyle(Paper.muted)
                        .padding(.vertical, 6)
                        .overlay(alignment: .top) { Rectangle().fill(Paper.line).frame(height: 1) }
                    }
                }
            }
            HStack {
                Spacer()
                if let actionTitle {
                    Button(actionTitle) {
                        act()
                        dismiss()
                    }
                    .buttonStyle(InkButtonStyle(fill: Paper.accent))
                } else {
                    // Nothing useful to send you to: just close it.
                    Button("OK") { dismiss() }
                        .buttonStyle(LineButtonStyle())
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .font(.callout)
        .padding(18)
        .frame(width: 340)
    }

    /// What the rows above don't show.
    private var small: Int64 {
        let left = info.bytes - info.contents.prefix(Self.maxRows).reduce(Int64(0)) { $0 + $1.bytes }
        return left >= 100_000_000 ? left : 0
    }

    private var url: URL? { info.stone?.url }

    private var place: RestPlace.Kind? {
        if case .place(let kind)? = info.stone?.kind { return kind }
        return nil
    }

    private var title: String {
        if let stone = info.stone { return stone.title }
        switch info.kind {
        case .apps: return "Apps"
        case .files: return "Your files"
        case .folders: return "Other folders"
        case .appData: return "App data"
        case .system: return "macOS"
        case .hidden: return model.report?.privateTitle ?? "Private folders"
        }
    }

    private var message: String {
        switch info.kind {
        case .apps:
            return info.stone?.url == nil
                ? "The apps you've installed. Kipple doesn't remove apps. To remove one you no longer use, drag it from Applications to the Trash; Kipple will find what it leaves behind next time."
                : "An app you've installed. If you no longer use it, drag it from Applications to the Trash; Kipple will find what it leaves behind next time."
        case .files:
            return "Your documents, desktop, downloads and pictures. Kipple never touches them. Tidy can sort your Downloads and Desktop into folders."
        case .folders:
            if let place { return RestPlace(kind: place, parts: []).summary }
            return "Folders on this Mac outside Documents and the other usual places: projects, tools, games, other accounts."
        case .appData:
            // A few small folders of different kinds on one stone: what they all are.
            if let place, url != nil { return RestPlace(kind: place, parts: []).summary }
            return "What your apps keep outside their own folder: projects, downloads, settings. Remove things in the app itself."
        case .system:
            if let place, url != nil || place == .unseen { return RestPlace(kind: place, parts: []).summary }
            if info.stone?.kind == .system || info.contents.isEmpty {
                return model.report?.macOSMessage ?? "The system itself. It lives on its own locked volume, so there's nothing here to clean."
            }
            return "macOS itself and the files it works with. It looks after them, so there's nothing here to clean."
        case .hidden:
            return model.privateMessage
        }
    }

    /// Nil when there's nowhere useful to go (macOS itself can't be cleaned; app data isn't for removing by hand).
    private var actionTitle: String? {
        if url != nil { return "Show in Finder" }
        switch info.kind {
        case .apps: return "Open Applications"
        case .files: return "Tidy Downloads"
        case .folders, .appData, .system: return nil
        case .hidden:
            // Without access, letting Kipple look matters most; with it, the list of big folders is the next step.
            return !model.fullDiskAccess ? "Let Kipple Look…" : model.unexplainedUnknownRows.isEmpty ? nil : "Show the Biggest"
        }
    }

    private func act() {
        if let url {
            NSWorkspace.shared.activateFileViewerSelecting([url])
            return
        }
        switch info.kind {
        case .apps:
            NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
        case .files:
            model.sidebarSelection = .tidy(TidyFolder.home("Downloads").path)
        case .folders, .appData, .system:
            break
        case .hidden:
            if model.fullDiskAccess {
                // "Kipple doesn't recognize these", in the list below the jar.
                model.jar.scrollRequest = "section-unknown"
            } else {
                // The same as the card under the list: first the explanation (and Look Again), then System Settings.
                model.sheet = .fullDiskAccess
            }
        }
    }
}

/// One app or folder in a list of what takes space: its name, its size, and a click shows it in Finder.
struct SpacePartRow: View {
    let part: SpacePart
    /// Where it is, next to the name (in wide lists).
    var showsPath = false
    @Environment(AppModel.self) private var model

    var body: some View {
        Button {
            if canShow { NSWorkspace.shared.activateFileViewerSelecting([part.url]) }
        } label: {
            HStack(spacing: 8) {
                Text(verbatim: name).foregroundStyle(Paper.ink).lineLimit(1).truncationMode(.middle).layoutPriority(1)
                if showsPath && canShow {
                    Text(verbatim: (part.url.path as NSString).abbreviatingWithTildeInPath)
                        .font(.caption).foregroundStyle(Paper.muted).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 8)
                if canShow {
                    Image(systemName: "magnifyingglass").font(.system(size: 10, weight: .semibold)).foregroundStyle(Paper.accent)
                }
                Text(part.bytes.byteString).monospacedDigit().foregroundStyle(Paper.muted).lineLimit(1).fixedSize()
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .overlay(alignment: .top) { Rectangle().fill(Paper.line).frame(height: 1) }
        }
        .buttonStyle(.plain)
        .help(canShow ? "Show in Finder: \(part.url.path)" : name)
        .accessibilityLabel("\(name), \(part.bytes.byteString)")
    }

    private var name: String { part.bundleID.flatMap { model.jar.nameFor?($0) } ?? part.name }
    private var canShow: Bool { part.url.path != "/" }
}

private extension NSColor {
    var luminance: Double {
        guard let c = usingColorSpace(.sRGB) else { return 0.5 }
        return 0.2126 * Double(c.redComponent) + 0.7152 * Double(c.greenComponent) + 0.0722 * Double(c.blueComponent)
    }

    /// WCAG relative luminance (linear light), for contrast ratios.
    var relativeLuminance: Double {
        guard let c = usingColorSpace(.sRGB) else { return 0.5 }
        func lin(_ v: CGFloat) -> Double {
            let v = Double(v)
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lin(c.redComponent) + 0.7152 * lin(c.greenComponent) + 0.0722 * lin(c.blueComponent)
    }

    /// Whether dark ink (#3A3128) reads better on this color than white does.
    var prefersDarkText: Bool {
        let l = relativeLuminance
        let dark = Paper.hex(0x3A3128).relativeLuminance
        return (l + 0.05) / (dark + 0.05) >= 1.05 / (l + 0.05)
    }

    var swiftUI: Color { Color(nsColor: self) }
}

// MARK: - First look

/// Shown once, under the jar after the first scan: how to read it, in four pictures anyone gets at a glance.
/// Each picture is drawn like the pebbles in the jar, so the guide and the jar speak the same language.
struct JarGuide: View {
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("How to read your jar").font(.headline).foregroundStyle(Paper.ink)
                Spacer()
                Button("Got It", action: done).buttonStyle(InkButtonStyle(compact: true))
            }
            // Four across in a wide window, two by two in a usual one, one column when narrow.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 18, alignment: .topLeading)],
                      alignment: .leading, spacing: 14) { steps }
        }
        .card(padding: 16, radius: 16)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var steps: some View {
        GuideStep(picture: AnyView(GuidePebble(style: .plain)),
                  title: "Each pebble is something on your Mac",
                  line: "The bigger the pebble, the more space it takes. Click one to see what it is.")
        GuideStep(picture: AnyView(GuidePebble(style: .safe)),
                  title: "Green tick: safe to clean",
                  line: "Caches and leftovers your Mac rebuilds by itself when needed.")
        GuideStep(picture: AnyView(GuidePebble(style: .decide)),
                  title: "Dashed ring: you decide",
                  line: "Old backups and downloads. Kipple shows you what's inside first.")
        GuideStep(picture: AnyView(GuideTrash()),
                  title: "Nothing is lost by mistake",
                  line: "Most things go to the Trash, and Put Back brings them back. The few that can't are marked in amber and ask first.")
    }
}

private struct GuideStep: View {
    let picture: AnyView
    let title: String
    let line: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            picture.frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.callout.weight(.semibold)).foregroundStyle(Paper.ink)
                Text(line).font(.caption).foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A pebble as the jar draws them: plain, safe (green tick), or yours to decide (dashed amber ring).
private struct GuidePebble: View {
    enum Style { case plain, safe, decide }
    let style: Style

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [fill.opacity(0.75), fill], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 32, height: 32)
                .overlay(alignment: .topLeading) {
                    Ellipse().fill(.white.opacity(0.7)).frame(width: 9, height: 5).offset(x: 8, y: 7)
                }
            if style == .decide {
                Circle().strokeBorder(Paper.amber, style: StrokeStyle(lineWidth: 1.6, dash: [3, 3])).frame(width: 40, height: 40)
            }
            if style == .safe {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white, Paper.accent)
                    .offset(x: 13, y: -13)
            }
        }
        .accessibilityHidden(true)
    }

    private var fill: Color {
        switch style {
        case .plain: Color(nsColor: StoneColors.files.base)
        case .safe: Color(nsColor: Paper.hex(0xE0A86A)) // a pebble's own colour: in the jar, the tick is what says "safe"
        case .decide: Color(nsColor: Paper.hex(0x8EA9DA))
        }
    }
}

/// The Trash with a curved arrow back out: removals can be put back.
private struct GuideTrash: View {
    var body: some View {
        ZStack {
            Image(systemName: "trash").font(.system(size: 24, weight: .regular)).foregroundStyle(Paper.muted)
            Image(systemName: "arrow.uturn.backward.circle.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white, Paper.accent)
                .offset(x: 13, y: -13)
        }
        .accessibilityHidden(true)
    }
}
