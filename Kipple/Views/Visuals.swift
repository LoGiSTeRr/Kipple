import SwiftUI
import KippleCore

// MARK: - Welcome art

/// The two things Kipple does, as on the landing page: a jar of what's on the Mac, and papers flying into a folder,
/// both standing on the oak shelf. The papers loop.
struct WelcomeArt: View {
    @State private var step = Motion.isStatic ? 2 : 0

    var body: some View {
        let invoices = FolderPalette.colors(for: "Invoices")
        ZStack(alignment: .bottom) {
            DeskShelf().frame(width: 380, height: 23)
            HStack(alignment: .bottom, spacing: 64) {
                MiniJar().frame(width: 117, height: 154)
                ZStack(alignment: .topLeading) {
                    FolderBack().fill(Color(nsColor: invoices.dark))
                    ForEach(0..<2, id: \.self) { i in
                        PaperSketch(kind: .invoice, amount: i == 0 ? "$96" : nil, accent: 0x5A83BF)
                            .scaleEffect(0.5, anchor: .top)
                            .frame(width: 30, height: 30, alignment: .top)
                            .rotationEffect(.degrees(i == 0 ? -5 : 6), anchor: .bottom)
                            .offset(x: 26 + CGFloat(i) * 16, y: step >= 2 ? 6 : 30)
                            .opacity(step >= 2 ? 1 : 0)
                            .animation(.spring(duration: 0.45, bounce: 0.3).delay(0.9 + Double(i) * 0.12), value: step)
                    }
                    FolderFront().fill(LinearGradient(colors: [Color(nsColor: invoices.light.blended(withFraction: 0.18, of: .white) ?? invoices.light),
                                                               Color(nsColor: invoices.light)], startPoint: .top, endPoint: .bottom))
                }
                .frame(width: 96, height: 80)
                .shadow(color: .black.opacity(0.12), radius: 5, y: 4)
                .overlay(alignment: .top) {
                    // Messy downloads, flying in.
                    ZStack {
                        ForEach(0..<3, id: \.self) { i in
                            let kinds: [FileKind] = [.receipt, .invoice, .bankStatement]
                            let accents: [UInt32] = [0xBB924A, 0x5A83BF, 0x6C956D]
                            PaperSketch(kind: kinds[i], amount: i == 1 ? "€84" : nil, accent: accents[i])
                                .rotationEffect(.degrees(step >= 1 ? 0 : Double(i - 1) * 16))
                                .scaleEffect(step >= 1 ? 0.4 : 0.8)
                                .offset(x: step >= 1 ? 0 : CGFloat(i - 1) * 64, y: step >= 1 ? 30 : -78 + CGFloat(abs(i - 1)) * 10)
                                .opacity(step >= 1 ? 0 : 1)
                                .animation(.timingCurve(0.45, 0.05, 0.35, 1, duration: 0.8).delay(Double(i) * 0.12), value: step)
                        }
                    }
                }
            }
            .padding(.bottom, 21)
        }
        .frame(width: 400, height: 200, alignment: .bottom)
        .task {
            guard !Motion.reduced else { step = 2; return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.4)); step = 1
                try? await Task.sleep(for: .seconds(0.4)); step = 2
                try? await Task.sleep(for: .seconds(2.6)); step = 0
            }
        }
        .accessibilityHidden(true)
    }
}

/// A small jar of pebbles, settled with the app's own physics so it looks like the real thing.
struct MiniJar: View {
    private static let pebbles: [(x: Double, y: Double, r: Double, color: UInt32)] = {
        let radii: [Double] = [62, 56, 50, 46, 44, 40, 38, 36, 34, 32, 30, 28, 26, 24, 24, 22, 20, 18]
        let colors: [UInt32] = [0xE0A35A, 0x9AABC6, 0xA69BDA, 0x7FD3A0, 0xDCC08C, 0x78A9E6, 0xE097B4,
                                0xC9C3B8, 0xE8A387, 0x73B9E6, 0xDCC08C, 0x9C8FE0, 0xC4B098]
        var rng = SeededRandom(seed: 3)
        var world = JarWorld(bodies: radii.map { JarBody(radius: $0, dropOffset: rng.next() * 2 - 1, dropSpeed: (rng.next() * 2 - 1) * 60) })
        world.schedulePour()
        world.runUntilSettled()
        return world.bodies.enumerated().map { (x: $1.x, y: $1.y, r: $1.radius, color: colors[$0 % colors.count]) }
    }()

    /// Most of the jar unknown: the big stones grey, as Kipple sees a Mac without Full Disk Access.
    var hidden = false
    @Environment(\.colorScheme) private var scheme

    init(hidden: Bool = false) { self.hidden = hidden }

    var body: some View {
        let dark = scheme == .dark
        Canvas { ctx, size in
            let k = size.width / JarGeometry.width
            ctx.scaleBy(x: k, y: k)
            ctx.fill(JarShape.outer, with: .color(.white.opacity(dark ? 0.05 : 0.34)))
            ctx.drawLayer { inside in
                inside.clip(to: JarShape.inner)
                for (i, p) in Self.pebbles.enumerated() {
                    let base = Paper.hex(hidden && i < 12 ? 0xB3AC9F : p.color)
                    let rect = CGRect(x: p.x - p.r, y: p.y - p.r, width: p.r * 2, height: p.r * 2)
                    inside.fill(Path(ellipseIn: rect), with: .radialGradient(
                        Gradient(colors: [Color(nsColor: base.blended(withFraction: 0.42, of: .white) ?? base), Color(nsColor: base),
                                          Color(nsColor: base.blended(withFraction: 0.25, of: .black) ?? base)]),
                        center: CGPoint(x: p.x - p.r * 0.32, y: p.y - p.r * 0.38), startRadius: 0, endRadius: p.r * 1.55))
                }
            }
            ctx.fill(JarShape.outer, with: .linearGradient(
                Gradient(colors: [.white.opacity(dark ? 0.16 : 0.6), .white.opacity(0.03), .black.opacity(dark ? 0.25 : 0.1)]),
                startPoint: CGPoint(x: 26, y: 0), endPoint: CGPoint(x: 354, y: 0)))
            ctx.stroke(JarShape.outer, with: .color(Paper.ink.opacity(0.3)), lineWidth: 3)
            ctx.fill(Path(roundedRect: CGRect(x: 86, y: 10, width: 208, height: 36), cornerRadius: 10), with: .linearGradient(
                Gradient(colors: [Color(nsColor: Paper.hex(0xDCBB8C)), Color(nsColor: Paper.hex(0x9C754A))]),
                startPoint: CGPoint(x: 0, y: 10), endPoint: CGPoint(x: 0, y: 46)))
        }
    }
}

// MARK: - Reading animation (Tidy)

/// A document with a scan line passing over it.
struct ReadingDoc: View {
    var body: some View {
        TimelineView(.animation(paused: Motion.isStatic)) { ctx in
            let t = Motion.isStatic ? 0.4 : (ctx.date.timeIntervalSinceReferenceDate / 1.4).truncatingRemainder(dividingBy: 1)
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Paper.card)
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Paper.ink.opacity(0.14)))
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(0..<6, id: \.self) { i in
                        Capsule().fill(Paper.ink.opacity(0.14)).frame(width: [44, 36, 40, 28, 38, 22][i], height: 4)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                Rectangle()
                    .fill(LinearGradient(colors: [Paper.accent.opacity(0), Paper.accent.opacity(0.55), Paper.accent.opacity(0)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(height: 16)
                    .offset(y: 64 * t)
                    .blendMode(.plusLighter)
            }
            .frame(width: 60, height: 76)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
        }
    }
}

// MARK: - Stacked copies (Duplicates)

struct CopiesStack: View {
    let url: URL
    let count: Int

    var body: some View {
        ZStack {
            ForEach(0..<min(count, 3), id: \.self) { i in
                Image(nsImage: TidyModel.icon(for: url))
                    .resizable()
                    .frame(width: 30, height: 30)
                    .rotationEffect(.degrees(Double(i) * 8 - 8))
                    .offset(x: CGFloat(i) * 6, y: CGFloat(-i) * 2)
                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
            }
        }
        .frame(width: 46, height: 38)
    }
}
